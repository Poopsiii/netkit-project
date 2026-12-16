#!/usr/bin/env bash
# F6：追查 E5 e1000 上 host 模式 TCP_STREAM 反而比 veth／netkit 慢（正式中位數 host 2476、
# netkit 3456 Mbit/s）。同一模式在兩台 VM 各跑一次本腳本：VM1 送 netperf 並錄 perf，
# VM2 偵測到實驗網卡有流量後錄 perf。每次另外記錄 TCP 計數（重傳、SACK 等）、softirq、
# 網卡中斷與 ethtool 統計的前後差值，用來判斷差異來自重傳、中斷合併還是 CPU 路徑。
#
# 用法（repo 根目錄；兩台用同一個 OUT，VM1 寫入 OUT/vm1、VM2 寫入 OUT/vm2）：
#   每種模式先在 VM2、再在 VM1 執行：
#   VM2：sudo bash scripts/followup/f6_e1000_stream.sh 2 OUT MODE
#        （會自動設定拓撲、啟動 netserver，然後等待流量，不用另外執行 setup_e5.sh）
#   VM1：sudo bash scripts/followup/f6_e1000_stream.sh 1 OUT MODE
#   MODE = host｜veth｜netkit。外層建議用 script 錄下過程（見 README 的步驟）。
#
# 每種模式跑 REPS 次（預設 3）。VM1 每次跑 SECONDS_PER_RUN 秒（預設 20）的
# TCP_STREAM 16384 B、-T 1,1（與 E5 正式量測相同），從第 5 秒開始錄 10 秒 perf；
# VM2 在偵測到流量後等 3 秒再錄 10 秒。兩次之間休息 10 秒，讓 VM2 判斷流量結束。
# 需要：perf（linux-tools-$(uname -r)）、FlameGraph（預設在使用者家目錄 ~/FlameGraph）。
# 不提交 perf.data（太大），保留 folded stacks 與 SVG。
set -euxo pipefail

node=${1:?用法：sudo bash f6_e1000_stream.sh NODE OUT MODE}
out=${2:?用法：sudo bash f6_e1000_stream.sh NODE OUT MODE}
mode=${3:?用法：sudo bash f6_e1000_stream.sh NODE OUT MODE}
reps=${REPS:-3}
secs=${SECONDS_PER_RUN:-20}
(( EUID == 0 )) || { echo "請用 sudo 執行" >&2; exit 1; }
case $node in 1|2) ;; *) echo "NODE 須為 1 或 2" >&2; exit 2 ;; esac
case $mode in
    host)        ns=-;      target=192.168.50.2 ;;
    veth|netkit) ns=e5-$([[ $node == 1 ]] && echo cli || echo srv); target=10.202.2.2 ;;
    *) echo "MODE 須為 host、veth 或 netkit" >&2; exit 2 ;;
esac
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
user_home=$(getent passwd "${SUDO_USER:-root}" | cut -d: -f6)
fg=${FLAMEGRAPH_DIR:-$user_home/FlameGraph}
[[ -x $fg/flamegraph.pl && -x $fg/stackcollapse-perf.pl ]] || { echo "找不到 FlameGraph：$fg" >&2; exit 1; }
command -v perf > /dev/null && perf --version || { echo "找不到 perf（apt install linux-tools-\$(uname -r)）" >&2; exit 1; }

dir="$out/vm$node"
mkdir -p "$dir"
bash "$root/scripts/e5/setup_e5.sh" "$node" "$mode"
nic=$(bash "$root/scripts/e5/setup_e5.sh" "$node" status | sed -n 's/^實驗網卡：\([^，]*\)，.*/\1/p')
[[ -n $nic ]] || { echo "無法判斷實驗網卡" >&2; exit 1; }
if [[ $ns == - ]]; then run_in=(); else run_in=(ip netns exec "$ns"); fi

env_file="$dir/environment.txt"
if [[ ! -e $env_file ]]; then
    {
        echo "started_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
        echo "git_commit=$(git -C "$root" rev-parse --short HEAD 2> /dev/null || echo unknown)"
        echo "hostname=$(hostname)"
        echo "kernel=$(uname -r)"
        echo "nproc=$(nproc)"
        free -m
        perf --version
        echo "flamegraph_commit=$(git -C "$fg" rev-parse HEAD 2> /dev/null || echo unknown)"
        echo "experiment_nic=$nic driver=$(ethtool -i "$nic" | awk '/^driver:/{print $2}')"
        ethtool -k "$nic" | grep -E '^(tcp-segmentation-offload|generic-segmentation-offload|generic-receive-offload|large-receive-offload):'
        ethtool -c "$nic" 2> /dev/null || true
        echo "workload=TCP_STREAM 16384 B, 1 connection, ${secs} s, -T 1,1, perf 10 s (cpu-clock, 99 Hz, -g)"
    } > "$env_file"
fi

snapshot() {  # snapshot FILE：記錄計數器，之後用 diff 比較前後
    {
        echo "## nstat root ns"; nstat -az 2> /dev/null | grep -E 'Tcp|IpExtIn|IpForw' || true
        if [[ $ns != - ]]; then echo "## nstat $ns"; ip netns exec "$ns" nstat -az 2> /dev/null | grep -E 'Tcp' || true; fi
        echo "## softirqs"; grep -E 'CPU|NET_RX|NET_TX' /proc/softirqs
        echo "## interrupts"; grep -E "CPU|$nic" /proc/interrupts
        echo "## softnet_stat"; cat /proc/net/softnet_stat
        echo "## ethtool -S"; ethtool -S "$nic"
    } > "$1"
}

record() {  # record PREFIX：錄 10 秒 perf，輸出 folded stacks 與 SVG
    perf record -e cpu-clock -F 99 -a -g -o "$1.perf.data" -- sleep 10 2> "$1.perf.log"
    perf script -i "$1.perf.data" 2> /dev/null | "$fg/stackcollapse-perf.pl" > "$1.folded"
    "$fg/flamegraph.pl" --title "F6 $mode vm$node $(basename "$1")" "$1.folded" > "$1.svg"
    rm -f "$1.perf.data"
}

rx_bytes() { cat "/sys/class/net/$nic/statistics/rx_bytes"; }
wait_rate() {  # wait_rate above|below MB/s 逾時秒數
    set +x
    local a b i
    for (( i = 0; i < $3 * 2; i++ )); do
        a=$(rx_bytes); sleep 0.5; b=$(rx_bytes)
        if [[ $1 == above ]] && (( (b - a) * 2 > $2 * 1000000 )); then set -x; return 0; fi
        if [[ $1 == below ]] && (( (b - a) * 2 < $2 * 1000000 )); then set -x; return 0; fi
    done
    set -x
    echo "等待流量 $1 $2 MB/s 逾時" >&2
    return 1
}

if [[ $node == 2 ]]; then
    if [[ $ns != - ]]; then ip netns exec "$ns" netserver; fi
    echo "VM2 已就緒（$mode）。現在到 VM1 執行同一模式的指令。"
    for r in $(seq "$reps"); do
        p="$dir/$mode-run$r"
        wait_rate above 20 600
        sleep 3
        snapshot "$p.before"
        record "$p"
        snapshot "$p.after"
        wait_rate below 1 120
        echo "vm2 $mode run$r 完成 $(date -u +%H:%M:%SZ)"
    done
else
    "${run_in[@]}" ping -c 2 -W 1 "$target" > /dev/null || {
        echo "連不到 $target：請先在 VM2 執行同一模式的 f6 指令" >&2; exit 1; }
    for r in $(seq "$reps"); do
        p="$dir/$mode-run$r"
        snapshot "$p.before"
        "${run_in[@]}" netperf -H "$target" -t TCP_STREAM -l "$secs" -f m -T 1,1 -- -m 16384 > "$p.netperf.txt" 2>&1 &
        np=$!
        sleep 5
        record "$p"
        wait "$np"
        snapshot "$p.after"
        echo "run=$r mode=$mode $(tail -n 1 "$p.netperf.txt")" | tee -a "$dir/netperf-summary.txt"
        sleep 10
    done
fi

if [[ -n ${SUDO_USER:-} ]]; then
    chown -R "$SUDO_USER:" "$out"
    chmod -R u+rwX,go+rX "$out"
fi
echo "完成：vm$node $mode → $dir"
