#!/usr/bin/env bash
# E2-2 測試矩陣（2026-12-02 於專題 VM 驗證，72 批全部成功）
#
# 用法：sudo bash scripts/e2/run_matrix.sh OUT_DIR [SECONDS] [MODE ...]
#   例：sudo bash scripts/e2/run_matrix.sh results/e2/dev-1202 5 veth netkit
#   MODE 省略時跑 loopback veth netkit
#
# 矩陣（為了控制時間，不做完整的 size×conns 笛卡兒積）：
#   1) 封包大小掃描：conns=1，SIZES 全部
#   2) 連線數掃描：  size=CONN_SIZE，CONNS 全部
# 3 模式 × 3 測試 × (6+2) 批 × 10 次 × SECONDS 秒；SECONDS=5 約 1.2 小時。
set -euo pipefail

out=${1:?用法：run_matrix.sh OUT_DIR [SECONDS] [MODE ...]}
secs=${2:-10}
shift; (( $# )) && shift
modes=("$@")
(( ${#modes[@]} )) || modes=(loopback veth netkit)

TESTS=(TCP_STREAM TCP_RR TCP_CRR)
SIZES=(64 256 1024 4096 16384 65536)
CONNS=(4 8)
CONN_SIZE=1024

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
root=$(cd -- "$here/../.." && pwd)
mkdir -p "$out"
rm -f "$out/failed.txt"

bench() {  # bench MODE TEST SIZE CONNS
    local f="$out/$1_$2_$3B_$4c.csv"
    if [[ -e $f ]]; then echo "略過已存在：$f"; return; fi
    # 單一組失敗時記錄下來並繼續，避免長時間的矩陣因一組失敗整個中止
    if ! bash "$root/run_bench.sh" "$f" e2 "$1" "$2" same-vm "$3" "$4" -- \
        bash "$here/netperf_adapter.sh" "$client_ns" "$target" "$2" "$3" "$4" "$secs"; then
        echo "$1 $2 $3B $4c" >> "$out/failed.txt"
        echo "!! 失敗並略過：$1 $2 $3B $4c" >&2
    fi
}

cleanup() {
    pkill -f "^netserver" 2>/dev/null || true
    bash "$here/setup_netns.sh" down
    # 用 sudo 執行時，把結果檔交還給原本的帳號，之後 cat / plot.py 不需要 sudo
    if [[ -n ${SUDO_USER:-} ]]; then
        chown -R "$SUDO_USER:" "$out"
        chmod -R u+rwX,go+rX "$out"
    fi
}
trap cleanup EXIT
for mode in "${modes[@]}"; do
    bash "$here/setup_netns.sh" "$mode"
    if [[ $mode == loopback ]]; then client_ns=e2-srv target=127.0.0.1
    else                             client_ns=e2-cli target=10.201.2.2; fi
    ip netns exec e2-srv netserver
    sleep 1
    for t in "${TESTS[@]}"; do
        for s in "${SIZES[@]}"; do bench "$mode" "$t" "$s" 1; done
        for c in "${CONNS[@]}"; do bench "$mode" "$t" "$CONN_SIZE" "$c"; done
    done
    pkill -f "^netserver" || true
done

if [[ -s $out/failed.txt ]]; then
    echo "以下組合失敗，請檢查後用相同 OUT_DIR 重跑（已完成的會自動略過）：" >&2
    cat "$out/failed.txt" >&2
fi
