#!/usr/bin/env bash
set -euo pipefail

MODE=${1:?Usage: bash scripts/e4/run_e4_smoke.sh veth|netkit}
OUT_DIR=${2:-results/e4/dev}

if [[ "$MODE" != "veth" && "$MODE" != "netkit" ]]; then
    echo "MODE must be veth or netkit" >&2
    exit 2
fi

mkdir -p "$OUT_DIR"

cleanup() {
    sudo bash scripts/e2/setup_netns.sh down >/dev/null 2>&1 || true
    sudo pkill netserver >/dev/null 2>&1 || true
}
trap cleanup EXIT

echo "mode=$MODE"
echo "output=$OUT_DIR"

cleanup
sudo bash scripts/e2/setup_netns.sh "$MODE"
sudo ip netns exec e2-srv netserver
sudo bash scripts/e2/setup_netns.sh status \
    > "$OUT_DIR/$MODE-status.txt"

echo "Running backlog baseline..."

sudo bpftrace scripts/e4/backlog_count.bt \
    > "$OUT_DIR/$MODE-backlog.txt" 2>&1 &
BPF_PID=$!

sleep 2

sudo ip netns exec e2-cli \
    netperf -H 10.201.2.2 -t TCP_RR -l 10 -P 0 -- -r 64,64 \
    > "$OUT_DIR/$MODE-backlog-netperf.txt" 2>&1

wait "$BPF_PID"

echo "Running latency histogram..."

sudo bpftrace scripts/e4/latency_hist.bt \
    > "$OUT_DIR/$MODE-latency.txt" 2>&1 &
BPF_PID=$!

sleep 2

sudo ip netns exec e2-cli \
    netperf -H 10.201.2.2 -t TCP_RR -l 10 -P 0 -- -r 64,64 \
    > "$OUT_DIR/$MODE-latency-netperf.txt" 2>&1

wait "$BPF_PID"

echo "Completed $MODE"
