#!/usr/bin/env bash
# E5 量測（在 VM1／client 執行）：設定本機拓撲，跑 TCP_RR 與 TCP_STREAM 各 10 次
#
# 用法：sudo bash scripts/e5/run_e5.sh OUT_DIR MODE [SECONDS]
#   MODE = host｜veth｜netkit｜veth-bpf｜netkit-bpf
#   例：sudo bash scripts/e5/run_e5.sh results/e5/dev-vmxnet3-v2 veth
#
# 執行前 VM2 須先切到同一個 MODE：
#   sudo bash scripts/e5/setup_e5.sh 2 MODE
#   host 以外的模式另外執行：sudo ip netns exec e5-srv netserver
#   （host 使用 VM2 開機時自動啟動的 netserver）
#
# 量測條件：
#   TCP_RR 64 B 與 TCP_STREAM 16384 B，1 條連線。scenario 依網卡寫成 cross-vm-<driver>。
#   netperf 與遠端 netserver 皆以 -T 1,1 綁在 CPU 1：vmxnet3 實測不綁時 STREAM 會因
#   CPU 分配不同而分成兩群（見 setup_e5.sh 檔頭與 docs/e5-log.md）。
#   已存在的 CSV 會略過，可用相同 OUT_DIR 補跑。
set -euo pipefail

out=${1:?用法：sudo bash run_e5.sh OUT_DIR MODE [SECONDS]}
mode=${2:?用法：sudo bash run_e5.sh OUT_DIR MODE [SECONDS]}
secs=${3:-5}
CPUS=1,1

(( EUID == 0 )) || { echo "請用 sudo 執行" >&2; exit 1; }
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
root=$(cd -- "$here/../.." && pwd)

case $mode in
    host)        ns=-;      target=192.168.50.2 ;;
    veth|netkit|veth-bpf|netkit-bpf) ns=e5-cli; target=10.202.2.2 ;;
    *) echo "MODE 須為 host、veth、netkit、veth-bpf 或 netkit-bpf" >&2; exit 2 ;;
esac

bash "$here/setup_e5.sh" 1 "$mode"
driver=$(bash "$here/setup_e5.sh" 1 status | sed -n 's/.*driver：\(.*\)$/\1/p')
[[ -n $driver ]] || { echo "無法判斷實驗網卡的 driver" >&2; exit 1; }
scenario="cross-vm-$driver"

if [[ $ns == - ]]; then run_in=(); else run_in=(ip netns exec "$ns"); fi
if ! "${run_in[@]}" ping -c 2 -W 1 "$target" > /dev/null; then
    echo "連不到 $target：請確認 VM2 已執行 setup_e5.sh 2 $mode（host 以外的模式也要在 e5-srv 啟動 netserver）" >&2
    exit 1
fi
echo "網卡 $driver，模式 $mode，輸出到 $out"

mkdir -p "$out"
bench() {  # bench TEST SIZE
    local f="$out/${mode}_$1_$2B_1c.csv"
    if [[ -e $f ]]; then echo "略過已存在：$f"; return; fi
    bash "$root/run_bench.sh" "$f" e5 "$mode" "$1" "$scenario" "$2" 1 -- \
        bash "$root/scripts/e2/netperf_adapter.sh" "$ns" "$target" "$1" "$2" 1 "$secs" "$CPUS"
}
bench TCP_RR 64
bench TCP_STREAM 16384

if [[ -n ${SUDO_USER:-} ]]; then
    chown -R "$SUDO_USER:" "$out"
    chmod -R u+rwX,go+rX "$out"
fi
echo "完成：$mode（$driver）"
