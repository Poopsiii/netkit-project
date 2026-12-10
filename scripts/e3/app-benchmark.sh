#!/usr/bin/env bash
# E3-5: application benchmark using the project's shared ten-run CSV runner.
set -Eeuo pipefail
export LC_ALL=C
SELF=$(realpath "$0")
if [[ ${1:-} == --adapter ]]; then
  shift
  ns=$1; op=$2; target=$3; rawdir=$4
  f=$(mktemp "$rawdir/${op}.XXXXXX")
  case "$op" in
    wrk) timeout "$((DURATION+60))" kubectl -n "$ns" exec app-client -c wrk -- wrk -t "$THREADS" -c "$CONNECTIONS" -d "${DURATION}s" --latency "http://$target:80/" > "$f" ;;
    redis-set|redis-get)
      args=(GET e3bench:key)
      if [[ $op == redis-set ]]; then args=(SET e3bench:key "$(printf '%064d' 0)"); fi
      timeout 180 kubectl -n "$ns" exec app-client -c redis -- redis-benchmark -h "$target" -p 6379 -c "$CONNECTIONS" -n "$REDIS_REQUESTS" -P 1 -k 1 --csv "${args[@]}" > "$f" ;;
    *) exit 2 ;;
  esac
  python3 - "$op" "$f" <<'PY'
import csv, math, re, sys
op, path = sys.argv[1:]
s = open(path).read()
if op == 'wrk':
    for line in re.findall(r'Socket errors:.*|Non-2xx or 3xx responses:.*', s):
        nums = re.findall(r'\d+', line.split(':', 1)[1])
        if any(int(x) for x in nums): raise SystemExit('wrk errors: ' + line)
    def lat(pattern):
        m = re.search(pattern, s, re.M)
        if not m: raise SystemExit('Missing wrk latency: ' + pattern)
        return float(m[1])*{'ns':.001,'us':1,'ms':1000,'s':1000000}[m[2]]
    m = re.search(r'^Requests/sec:\s*([\d.]+)',s,re.M)
    if not m: raise SystemExit('Missing wrk rate')
    values = [float(m[1]),lat(r'^\s*Latency\s+([\d.]+)(ns|us|ms|s)\b'),lat(r'^\s*99(?:\.0+)?%\s+([\d.]+)(ns|us|ms|s)\b')]
else:
    rows = list(csv.DictReader(s.splitlines()))
    if len(rows)!=1: raise SystemExit('Unexpected Redis CSV rows')
    r=rows[0]
    values=[float(r['rps']),float(r['avg_latency_ms'])*1000,float(r['p99_latency_ms'])*1000]
if not all(math.isfinite(v) and v>=0 for v in values) or values[0]<=0: raise SystemExit('Invalid measurements')
for key, value in zip(('rate_ops_s','latency_mean_us','latency_p99_us'),values):
    print(f'{key},{value:.6f}')
PY
  exit
fi
[[ $# == 3 ]] || { echo "Usage: bash $0 {veth|netkit} CLIENT_NODE SERVER_NODE" >&2; exit 2; }
MODE=$1; CLIENT=$2; SERVER=$3
[[ $MODE == veth || $MODE == netkit ]] || exit 2
for n in "$CLIENT" "$SERVER"; do [[ $n =~ ^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$ ]] || exit 2; done
export DURATION=${DURATION:-30} THREADS=${THREADS:-2} CONNECTIONS=${CONNECTIONS:-100} REDIS_REQUESTS=${REDIS_REQUESTS:-100000}
for n in "$DURATION" "$THREADS" "$CONNECTIONS" "$REDIS_REQUESTS"; do [[ $n =~ ^[1-9][0-9]*$ ]] || exit 2; done
(( CONNECTIONS >= THREADS && REDIS_REQUESTS >= CONNECTIONS )) || exit 2
ROOT=$(cd "$(dirname "$SELF")/../.." && pwd)
cd "$ROOT"
[[ -f run_bench.sh ]] || { echo 'Place script under scripts/e3/' >&2; exit 1; }
SCENARIO=same-node; [[ $CLIENT == "$SERVER" ]] || SCENARIO=cross-node
NS=e3-app-$(date +%s)-$$
OUT="$ROOT/results/e3-app/${MODE}_${SCENARIO}_$(date -u +%Y%m%dT%H%M%SZ)-$$"
mkdir -p "$OUT/raw"
verify() {
  local actual
  actual=$(kubectl -n kube-system get cm cilium-config -o jsonpath='{.data.datapath-mode}')
  [[ $actual == "$MODE" ]] || { echo "Expected $MODE, actual $actual" >&2; return 1; }
  kubectl -n kube-system rollout status daemonset/cilium --timeout=120s >&2
}
verify
kubectl wait --for=condition=Ready "node/$CLIENT" "node/$SERVER" --timeout=60s
kubectl create namespace "$NS"
cleanup() { rc=$?; trap - EXIT; kubectl -n "$NS" get pods -o wide > "$OUT/pods-final.txt" 2>&1 || true; kubectl delete namespace "$NS" --wait=false >&2 || true; if ((rc)); then echo "Failed; inspect $OUT" >&2; fi; exit "$rc"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
cat > "$OUT/pods.yaml" <<YAML
apiVersion: v1
kind: Pod
metadata:
  name: nginx
spec:
  nodeName: "$SERVER"
  containers:
  - name: nginx
    image: nginx:1.28-alpine
    readinessProbe:
      httpGet: {path: /, port: 80}
---
apiVersion: v1
kind: Pod
metadata:
  name: redis
spec:
  nodeName: "$SERVER"
  containers:
  - name: redis
    image: redis:7.2-alpine
    args: ["redis-server", "--save", "", "--appendonly", "no"]
    readinessProbe:
      exec: {command: ["redis-cli", "ping"]}
---
apiVersion: v1
kind: Pod
metadata:
  name: app-client
spec:
  nodeName: "$CLIENT"
  containers:
  - name: wrk
    image: debian:bookworm-slim
    command: ["sh", "-ec"]
    args: ["apt-get update && apt-get install -y --no-install-recommends wrk && touch /tmp/ready && exec sleep infinity"]
    readinessProbe:
      exec: {command: ["test", "-f", "/tmp/ready"]}
  - name: redis
    image: redis:7.2-alpine
    command: ["sleep", "2147483647"]
YAML
kubectl -n "$NS" apply -f "$OUT/pods.yaml"
kubectl -n "$NS" wait --for=condition=Ready pod/nginx pod/redis pod/app-client --timeout=600s
HTTP=$(kubectl -n "$NS" get pod nginx -o jsonpath='{.status.podIP}')
REDIS=$(kubectl -n "$NS" get pod redis -o jsonpath='{.status.podIP}')
[[ $HTTP =~ ^[0-9.]+$ && $REDIS =~ ^[0-9.]+$ ]] || exit 1
kubectl -n "$NS" exec nginx -- sh -ec 'head -c 1024 /dev/zero | tr "\\000" x > /usr/share/nginx/html/index.html'
VALUE=$(printf '%064d' 0)
[[ $(kubectl -n "$NS" exec app-client -c redis -- redis-cli -h "$REDIS" SET e3bench:key "$VALUE") == OK ]]
[[ $(kubectl -n "$NS" exec app-client -c redis -- redis-cli -h "$REDIS" GET e3bench:key) == "$VALUE" ]]
{
  printf 'mode=%s\nscenario=%s\nclient=%s\nserver=%s\nthreads=%s\nconnections=%s\nwrk_seconds=%s\nredis_requests=%s\nnginx_response_body_bytes=1024\nredis_value_bytes=64\nredis_pipeline=1\nredis_key=single_fixed_key\nredis_persistence=disabled\n' "$MODE" "$SCENARIO" "$CLIENT" "$SERVER" "$THREADS" "$CONNECTIONS" "$DURATION" "$REDIS_REQUESTS"
  kubectl get nodes -o wide
  kubectl -n "$NS" get pods -o wide
  kubectl -n "$NS" get pods -o jsonpath='{range .items[*]}{.metadata.name}{" "}{range .status.containerStatuses[*]}{.imageID}{" "}{end}{"\n"}{end}'
  kubectl -n "$NS" exec app-client -c wrk -- dpkg-query -W wrk
  kubectl -n "$NS" exec app-client -c redis -- redis-benchmark --version
} > "$OUT/environment.txt"
for node in $(printf '%s\n' "$CLIENT" "$SERVER" | sort -u); do
  agent=$(kubectl -n kube-system get pod -l k8s-app=cilium --field-selector "spec.nodeName=$node" -o jsonpath='{.items[0].metadata.name}')
  kubectl -n kube-system exec "$agent" -c cilium-agent -- cilium-dbg status > "$OUT/cilium-$node.txt"
done
for op in wrk redis-set redis-get; do
  target=$REDIS; size=64
  if [[ $op == wrk ]]; then target=$HTTP; size=1024; fi
  echo "Warm-up: $op"
  DURATION=3 REDIS_REQUESTS="$((CONNECTIONS*10))" bash "$SELF" --adapter "$NS" "$op" "$target" "$OUT/raw" > "$OUT/warmup-$op.txt"
  echo "Benchmark: $op (10 repetitions)"
  bash run_bench.sh "$OUT/$op.csv" e3-app "$MODE" "$op" "$SCENARIO" "$size" "$CONNECTIONS" -- bash "$SELF" --adapter "$NS" "$op" "$target" "$OUT/raw"
  sleep 3
done
verify
touch "$OUT/COMPLETE"
echo "Completed: $OUT"
