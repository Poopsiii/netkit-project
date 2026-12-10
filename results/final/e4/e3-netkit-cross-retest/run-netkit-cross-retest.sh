#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
owner=$(stat -c '%u:%g' .)
home=$(dirname "$PWD")
export KUBECONFIG="$home/.kube/config"
repo="$home/netkit-e14-6756e2f"
fg="$home/FlameGraph"
ns=e3-netperf
client=netkit-vmware20-1
agent=netkit-e3-agent
k() { k3s kubectl "$@"; }
k wait --for=condition=Ready "node/$client" "node/$agent" --timeout=45s
k -n kube-system rollout status ds/cilium --timeout=45s
[[ $(k -n kube-system get cm cilium-config -o jsonpath='{.data.datapath-mode}') == netkit ]]
for node in "$client" "$agent"; do
    [[ $(k get node "$node" -o jsonpath='{.status.nodeInfo.kernelVersion}') == 6.8.0-151-generic ]]
done
[[ -z $(k -n "$ns" get pods -o name) ]]
k -n "$ns" get cm netperf-270-amd64 >/dev/null
out=$(mktemp -d "$PWD/netkit-cross-retest.XXXXXX")
cleanup() {
    k -n "$ns" delete pod netperf-client netperf-server --ignore-not-found --wait=false >/dev/null || true
    chown -R "$owner" "$out"
}
trap cleanup EXIT
echo "Output: $out"
{ date -Is; uname -r; k get nodes -o wide; git -C "$fg" rev-parse HEAD; } > "$out/environment.txt"
cat > "$out/backlog.bt" <<'TRACE'
BEGIN { printf("READY\n"); }
tracepoint:net:netif_rx { @by_device[str(args->name)] = count(); }
interval:s:15 { exit(); }
TRACE
for scenario in cross-node; do
    d="$out/$scenario"; mkdir -p "$d"
    bash "$repo/scripts/e3/render-netperf.sh" pod "$scenario" "$client" "$agent" > "$d/pods.yaml"
    k apply -f "$d/pods.yaml"
    k -n "$ns" wait --for=condition=Ready pod/netperf-client pod/netperf-server --timeout=90s
    k -n "$ns" get pods -o wide > "$d/pods.txt"
    target=$(k -n "$ns" get pod netperf-server -o jsonpath='{.status.podIP}')
    iflink=$(k -n "$ns" exec netperf-client -- cat /sys/class/net/eth0/iflink)
    ip -d -o link show | awk -v index_number="$iflink" '$1 == index_number ":" {print; found=1} END {exit !found}' > "$d/client-device.txt"
    bpftrace "$out/backlog.bt" > "$d/backlog-idle.txt" 2>&1
    stdbuf -oL bpftrace "$out/backlog.bt" > "$d/backlog-loaded.txt" 2>&1 &
    trace_pid=$!
    for i in {1..20}; do grep -q READY "$d/backlog-loaded.txt" && break; sleep .2; done
    if ! grep -q READY "$d/backlog-loaded.txt"; then wait "$trace_pid" || true; exit 1; fi
    rc=0
    bash "$repo/scripts/e3/netperf-adapter.sh" "$ns" netperf-client "$target" TCP_STREAM 1024 10 > "$d/backlog-metrics.txt" 2> "$d/backlog-netperf.txt" || rc=$?
    wait "$trace_pid"
    ((rc == 0))
    perf record -a -e cpu-clock -F 99 -g -o "$d/perf.data" -- sleep 15 > "$d/perf-record.txt" 2>&1 &
    perf_pid=$!
    sleep 2
    rc=0
    bash "$repo/scripts/e3/netperf-adapter.sh" "$ns" netperf-client "$target" TCP_STREAM 1024 10 > "$d/perf-metrics.txt" 2> "$d/perf-netperf.txt" || rc=$?
    wait "$perf_pid"
    ((rc == 0))
    perf script -i "$d/perf.data" > "$d/perf.script"
    "$fg/stackcollapse-perf.pl" "$d/perf.script" > "$d/folded.txt"
    "$fg/flamegraph.pl" "$d/folded.txt" > "$d/flamegraph.svg"
    grep -q '<svg ' "$d/flamegraph.svg"
    k -n "$ns" delete pod netperf-client netperf-server --timeout=60s
done
date -Is >> "$out/environment.txt"
touch "$out/COMPLETE"
