#!/usr/bin/env bash
# F4：E2 共同降速追查。在單一 VM 以「逐次交錯」的順序重跑 loopback／veth／netkit 的
# TCP_STREAM 4096 B 單連線（與 A 的 12/10 三模式對照相同條件），每種模式 REPS 次。
#
# 用法（在 VM1，repo 根目錄；外層用 script 錄下整個過程）：
#   out=results/followup/F4-e2-stream4096-LABEL-$(date -u +%Y%m%dT%H%M%SZ)
#   mkdir -p "$out/logs" && sudo -v
#   script -q -f -T "$out/logs/run.timing" -c "sudo bash scripts/followup/f4_e2_interleave.sh $out" "$out/logs/run.log"
#
# 選用環境變數：SECONDS_PER_RUN（預設 10）、REPS（預設 10）、CPUS（預設空白＝不綁 CPU，
# 與 A 的原始批相同；要綁可設成例如 1,2，client 綁 CPU 1、server 綁 CPU 2）。
#
# 交錯順序：第奇數輪 loopback→veth→netkit，第偶數輪 netkit→veth→loopback，
# 避免某個模式固定排在同一個時間點。每次量測都重建該模式的拓撲並重啟 netserver。
# 輸出（格式同 run_bench.sh，可直接用 scripts/e2/report.py summary）：
#   OUT/MODE_TCP_STREAM_4096B_1c.csv、OUT/environment.txt、OUT/runs.log（每次的時間與 loadavg）、
#   OUT/COMPLETE（全部完成才建立）。Windows 端資訊另外記錄在 OUT/environment-host.txt。
set -euxo pipefail

out=${1:?用法：sudo bash f4_e2_interleave.sh OUT_DIR}
secs=${SECONDS_PER_RUN:-10}
reps=${REPS:-10}
cpus=${CPUS:-}
(( EUID == 0 )) || { echo "請用 sudo 執行" >&2; exit 1; }
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
e2="$root/scripts/e2"
[[ ! -e $out/COMPLETE ]] || { echo "$out 已完成，請換新的資料夾" >&2; exit 1; }
mkdir -p "$out/logs"

{
    echo "started_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "git_commit=$(git -C "$root" rev-parse --short HEAD)"
    echo "hostname=$(hostname)"
    echo "kernel=$(uname -r)"
    echo "nproc=$(nproc)"
    free -m
    echo "loadavg=$(cat /proc/loadavg)"
    netperf -V 2>&1 | head -1
    echo "workload=TCP_STREAM 4096 B, 1 connection, ${secs} s, ${reps} reps per mode, interleaved"
    echo "cpu_pinning=${cpus:-none}"
} > "$out/environment.txt"

header=experiment,mode,workload,scenario,payload_bytes,connections,run,started_utc,hostname,kernel,metric,unit,value
for m in loopback veth netkit; do
    f="$out/${m}_TCP_STREAM_4096B_1c.csv"
    [[ -e $f ]] || echo "$header" > "$f"
done

cleanup() {
    pkill -f "^netserver" 2> /dev/null || true
    bash "$e2/setup_netns.sh" down || true
    if [[ -n ${SUDO_USER:-} ]]; then chown -R "$SUDO_USER:" "$out"; fi
}
trap cleanup EXIT

one() {  # one MODE RUN
    local mode=$1 run=$2 ns target started result
    bash "$e2/setup_netns.sh" "$mode"
    if [[ $mode == loopback ]]; then ns=e2-srv target=127.0.0.1
    else                             ns=e2-cli target=10.201.2.2; fi
    pkill -f "^netserver" 2> /dev/null || true
    ip netns exec e2-srv netserver
    sleep 1
    started=$(date -u +%Y-%m-%dT%H:%M:%S.%3N+00:00)
    echo "run=$run mode=$mode started=$started loadavg_before=$(cut -d' ' -f1-3 /proc/loadavg)" >> "$out/runs.log"
    result=$(bash "$e2/netperf_adapter.sh" "$ns" "$target" TCP_STREAM 4096 1 "$secs" "$cpus")
    echo "$result" | sed "s/^/  run=$run mode=$mode /" >> "$out/runs.log"
    echo "$result" | awk -F, -v OFS=, -v m="$mode" -v r="$run" -v s="$started" \
        -v h="$(hostname)" -v k="$(uname -r)" '
        { u = ($1 == "throughput_mbps") ? "Mbit/s" : "%";
          print "e2", m, "TCP_STREAM", "same-vm", 4096, 1, r, s, h, k, $1, u, $2 }' \
        >> "$out/${mode}_TCP_STREAM_4096B_1c.csv"
}

for (( run = 1; run <= reps; run++ )); do
    if (( run % 2 )); then order=(loopback veth netkit); else order=(netkit veth loopback); fi
    for mode in "${order[@]}"; do one "$mode" "$run"; done
done

echo "finished_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$out/environment.txt"
echo "loadavg_end=$(cat /proc/loadavg)" >> "$out/environment.txt"
date -u +%Y-%m-%dT%H:%M:%SZ > "$out/COMPLETE"
echo "完成：$out"
