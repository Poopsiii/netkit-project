#!/usr/bin/env bash
# E5 正式量測（在 VM1 執行）：跑一種模式的十次量測，非 host 模式再補一次 backlog 計數
#
# 用法：sudo bash scripts/e5/formal_mode.sh OUT_DIR MODE [SECONDS]
#   例：sudo bash scripts/e5/formal_mode.sh results/final/e5-vmxnet3 netkit-bpf
#   SECONDS 預設 10（與 A 的 E2 正式量測相同；開發資料為 5 秒）
#
# 執行前 VM2 須已切到同一個 MODE（host 以外的模式也要在 e5-srv 啟動 netserver）。
# 輸出：
#   OUT_DIR/MODE_TCP_RR_64B_1c.csv、MODE_TCP_STREAM_16384B_1c.csv（run_e5.sh）
#   OUT_DIR/backlog-MODE.txt：5 秒 TCP_RR 期間 e5h／e5c 的 netif_rx 次數（backlog_e5.bt）
# 已存在的檔案會略過，可用同一個資料夾補跑。
set -euo pipefail

out=${1:?用法：sudo bash formal_mode.sh OUT_DIR MODE [SECONDS]}
mode=${2:?用法：sudo bash formal_mode.sh OUT_DIR MODE [SECONDS]}
secs=${3:-10}
(( EUID == 0 )) || { echo "請用 sudo 執行" >&2; exit 1; }
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

bash "$here/run_e5.sh" "$out" "$mode" "$secs"

if [[ $mode != host ]]; then
    f="$out/backlog-$mode.txt"
    if [[ -e $f ]]; then
        echo "略過已存在：$f"
    else
        tmp=$(mktemp -d)
        trap 'rm -rf -- "$tmp"' EXIT
        echo "backlog 計數（約 10 秒）"
        bpftrace "$here/backlog_e5.bt" > "$tmp/bl" 2>&1 &
        bt=$!
        sleep 3
        ip netns exec e5-cli netperf -H 10.202.2.2 -t TCP_RR -l 5 -T 1,1 -P 0 -- -r 64,64 > "$tmp/np"
        wait "$bt"
        {
            echo "# mode=$mode recorded_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
            echo "# netperf TCP_RR 64 B, 5 s, -T 1,1"
            cat "$tmp/np"
            cat "$tmp/bl"
        } > "$f"
        cat "$f"
    fi
fi

if [[ -n ${SUDO_USER:-} ]]; then
    chown -R "$SUDO_USER:" "$out"
    chmod -R u+rwX,go+rX "$out"
fi
echo "完成：$mode"
