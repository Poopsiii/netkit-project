#!/usr/bin/env bash
set -euo pipefail

MODE=${1:?Usage: bash scripts/e4/capture_flamegraph.sh veth|netkit}
OUT_DIR=${2:-results/e4/dev}
DURATION=${DURATION:-15}
FREQUENCY=${FREQUENCY:-99}
FLAMEGRAPH_DIR=${FLAMEGRAPH_DIR:-"$HOME/FlameGraph"}

if [[ "$MODE" != "veth" && "$MODE" != "netkit" ]]; then
    echo "MODE must be veth or netkit" >&2
    exit 2
fi

if [[ ! -x "$FLAMEGRAPH_DIR/stackcollapse-perf.pl" ||
      ! -x "$FLAMEGRAPH_DIR/flamegraph.pl" ]]; then
    echo "FlameGraph not found: $FLAMEGRAPH_DIR" >&2
    exit 1
fi

mkdir -p "$OUT_DIR"

cleanup() {
    sudo bash scripts/e2/setup_netns.sh down >/dev/null 2>&1 || true
    sudo pkill netserver >/dev/null 2>&1 || true
}
trap cleanup EXIT

cleanup
sudo bash scripts/e2/setup_netns.sh "$MODE"
sudo ip netns exec e2-srv netserver

echo "Recording $MODE for $DURATION seconds..."

sudo perf record \
    -a \
    -F "$FREQUENCY" \
    -g \
    --call-graph dwarf,16384 \
    -o "$OUT_DIR/$MODE-perf.data" \
    -- sleep "$DURATION" &
PERF_PID=$!

sleep 2

sudo ip netns exec e2-cli \
    netperf -H 10.201.2.2 -t TCP_RR \
    -l $((DURATION - 3)) -P 0 -- -r 64,64 \
    > "$OUT_DIR/$MODE-flame-netperf.txt" 2>&1

wait "$PERF_PID"

sudo perf script \
    -i "$OUT_DIR/$MODE-perf.data" \
    > "$OUT_DIR/$MODE-perf.script"

"$FLAMEGRAPH_DIR/stackcollapse-perf.pl" \
    "$OUT_DIR/$MODE-perf.script" \
    > "$OUT_DIR/$MODE-folded.txt"

"$FLAMEGRAPH_DIR/flamegraph.pl" \
    --title "E2 $MODE TCP_RR CPU Flame Graph" \
    --countname samples \
    "$OUT_DIR/$MODE-folded.txt" \
    > "$OUT_DIR/$MODE-flamegraph.svg"

echo "Created $OUT_DIR/$MODE-flamegraph.svg"
