#!/usr/bin/env bash
# F2／F3：在乾淨條件（CPL0、e1000 TSO／GSO 關閉、netperf 綁 CPU）下重跑 E3 的 netperf，
# hostNetwork 與 Pod 網路（目前叢集的 veth 或 netkit）逐次交錯。
#
# 用法（VM1，repo 根目錄，整支以 sudo 執行；外層用 script 錄下過程）：
#   out=results/followup/F23-e3-netperf-MODE-$(date -u +%Y%m%dT%H%M%SZ)
#   mkdir -p "$out/logs" && sudo -v
#   script -q -f -T "$out/logs/run.timing" -c "sudo bash scripts/followup/f23_e3_netperf.sh $out MODE" "$out/logs/run.log"
#   MODE = 目前叢集的 Cilium datapath（veth｜netkit），腳本會核對。
#
# 選用環境變數：REPS（預設 10）、SECONDS_PER_RUN（預設 10）、COOLDOWN（每次 TCP_CRR 後等待秒數，
# 預設 65，同 A 的正式批，讓 TIME_WAIT 清掉）、TESTS（預設全部，見下）。
#
# 每一輪（run）依序量：
#   cross-node：TCP_STREAM 1024 B、TCP_RR 64 B、TCP_CRR 64 B
#   same-node ：TCP_RR 64 B、TCP_CRR 64 B（STREAM 原批已穩定，依大綱省略）
# 每個量測格中 hostNetwork 與 Pod 網路交錯：奇數輪 hostNetwork 先，偶數輪 Pod 先。
# 綁 CPU：cross-node 用 -T 1,1（client 與遠端 netserver 都在 CPU 1，同 E5）；
#        same-node 用 -T 1,2（兩端在同一台 VM，避免擠在同一顆 CPU）。
# 一次部署 6 個 Pod（client／server × hostNetwork／Pod × 兩個節點），量測過程不重建 Pod。
# 重傳：netperf 的 LOCAL／REMOTE_TRANSPORT_RETRANS 寫在 runs.log（不放進 CSV，CSV 維持共用格式）。
# 前置：scripts/e3/prepare-netperf.sh 已建立 e3-netperf namespace 與 netperf ConfigMap；
#       兩台 VM 的 ens33（e1000）都已關閉 TSO／GSO（本機由腳本處理並核對，VM2 須事先手動執行）。
set -euxo pipefail

out=${1:?用法：bash f23_e3_netperf.sh OUT_DIR veth|netkit}
mode=${2:?用法：bash f23_e3_netperf.sh OUT_DIR veth|netkit}
[[ $mode == veth || $mode == netkit ]] || exit 2
(( EUID == 0 )) || { echo "請用 sudo 執行" >&2; exit 1; }
reps=${REPS:-10}
secs=${SECONDS_PER_RUN:-10}
cooldown=${COOLDOWN:-65}
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
k() { k3s kubectl "$@"; }
ns=e3-netperf
nic=ens33
[[ ! -e $out/COMPLETE ]] || { echo "$out 已完成，請換新的資料夾" >&2; exit 1; }
mkdir -p "$out/logs"

actual=$(k -n kube-system get cm cilium-config -o jsonpath='{.data.datapath-mode}')
[[ $actual == "$mode" ]] || { echo "叢集是 $actual，不是 $mode" >&2; exit 1; }
k get cm -n "$ns" netperf-270-amd64 > /dev/null || { echo "請先執行 bash scripts/e3/prepare-netperf.sh" >&2; exit 1; }

n1=$(k get nodes -l node-role.kubernetes.io/control-plane -o jsonpath='{.items[0].metadata.name}')
n2=$(k get nodes -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}' | grep -vx "$n1" | head -1)
[[ -n $n1 && -n $n2 ]] || { echo "找不到兩個節點" >&2; exit 1; }
ip_of() { k get node "$1" -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}'; }
n1ip=$(ip_of "$n1"); n2ip=$(ip_of "$n2")

ethtool -K "$nic" tso off gso off
ethtool -k "$nic" | grep -E '^(tcp-segmentation-offload|generic-segmentation-offload):' | grep -q ': on' &&
    { echo "$nic 的 TSO／GSO 沒有關閉" >&2; exit 1; }

pod() {  # pod NAME NODE HOSTNET client|server
    local cmd
    if [[ $4 == client ]]; then cmd='["/bin/sleep", "infinity"]'
    else cmd='["/opt/netperf/netserver", "-D", "-4", "-p", "22065"]'; fi
    cat <<YAML
---
apiVersion: v1
kind: Pod
metadata: {name: $1, namespace: $ns, labels: {app: f23}}
spec:
  nodeName: "$2"
  hostNetwork: $3
  automountServiceAccountToken: false
  restartPolicy: Never
  containers:
    - name: main
      image: docker.io/library/debian@sha256:311f7a192fd9a92b165a86b32fa3aae9005b11849bfb1db2d4fd784559ee464f
      command: $cmd
      securityContext: {runAsUser: 65534, allowPrivilegeEscalation: false, capabilities: {drop: ["ALL"]}}
      volumeMounts: [{name: tools, mountPath: /opt/netperf, readOnly: true}]
  volumes: [{name: tools, configMap: {name: netperf-270-amd64, defaultMode: 365}}]
YAML
}
k -n "$ns" delete pod -l app=f23 --ignore-not-found --wait=true
k -n "$ns" delete pod netperf-client netperf-server --ignore-not-found --wait=true
{
    pod client-pod "$n1" false client
    pod client-host "$n1" true client
    pod server-pod-n1 "$n1" false server
    pod server-pod-n2 "$n2" false server
    pod server-host-n1 "$n1" true server
    pod server-host-n2 "$n2" true server
} > "$out/pods.yaml"
k apply -f "$out/pods.yaml"
k -n "$ns" wait --for=condition=Ready pod -l app=f23 --timeout=300s
k -n "$ns" get pods -o wide
podip() { k -n "$ns" get pod "$1" -o jsonpath='{.status.podIP}'; }
declare -A target client
target[pod,same-node]=$(podip server-pod-n1);  target[pod,cross-node]=$(podip server-pod-n2)
target[host,same-node]=$n1ip;                  target[host,cross-node]=$n2ip
client[pod]=client-pod; client[host]=client-host

cilium_status() {
    for node in "$n1" "$n2"; do
        local a
        a=$(k -n kube-system get pods -l k8s-app=cilium --field-selector "spec.nodeName=$node" -o jsonpath='{.items[0].metadata.name}')
        echo "===== cilium-dbg status --verbose ($node) ====="
        k -n kube-system exec "$a" -c cilium-agent -- cilium-dbg status --verbose
    done
}

{
    echo "started_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "git_commit=$(git -C "$root" rev-parse --short HEAD)"
    echo "hostname=$(hostname)"
    echo "kernel=$(uname -r)"
    echo "nproc=$(nproc)"
    free -m
    echo "cluster_datapath=$mode"
    echo "nodes: client_node=$n1 ($n1ip) agent_node=$n2 ($n2ip)"
    k3s --version | head -1
    ethtool -i "$nic" | grep -E '^(driver|version):'
    ethtool -k "$nic" | grep -E '^(tcp-segmentation-offload|generic-segmentation-offload|generic-receive-offload):'
    echo "workload=netperf 2.7.0 (Debian pkg in ConfigMap), ${secs} s per run, ${reps} runs, interleaved hostNetwork/pod"
    echo "pinning=cross-node -T 1,1; same-node -T 1,2"
    echo "tcp_crr_cooldown_seconds=$cooldown"
    echo "cpu_pct=/proc/stat of $n1 (VM1) during each run"
    k get nodes -o wide
    k -n "$ns" get pods -o wide
    k -n kube-system get cm cilium-config -o yaml
    cilium_status
} > "$out/environment.txt" 2>&1

header=experiment,mode,workload,scenario,payload_bytes,connections,run,started_utc,hostname,kernel,metric,unit,value
cpu_snapshot() { awk '/^cpu /{b=$2+$3+$4+$7+$8+$9; print b, b+$5+$6; exit}' /proc/stat; }

one() {  # one NET SCENARIO TEST SIZE RUN
    local net=$1 sc=$2 test=$3 size=$4 run=$5 name f pin fmt opt keys started raw b1 t1 b2 t2
    if [[ $net == host ]]; then name=hostNetwork; else name=$mode; fi
    f="$out/${name}_${sc}_${test}.csv"
    [[ -e $f ]] || echo "$header" > "$f"
    if [[ $sc == cross-node ]]; then pin=1,1; else pin=1,2; fi
    case $test in
        TCP_STREAM) fmt=(-f m); opt=(-m "$size");       keys=THROUGHPUT,THROUGHPUT_UNITS ;;
        *)          fmt=(-j);   opt=(-r "$size,$size"); keys=THROUGHPUT,THROUGHPUT_UNITS,MEAN_LATENCY,P99_LATENCY ;;
    esac
    keys+=,LOCAL_TRANSPORT_RETRANS,REMOTE_TRANSPORT_RETRANS
    started=$(date -u +%Y-%m-%dT%H:%M:%S.%3N+00:00)
    read -r b1 t1 < <(cpu_snapshot)
    raw=$(timeout "$((secs + 60))s" k3s kubectl -n "$ns" exec "${client[$net]}" -- \
        /opt/netperf/netperf "${fmt[@]}" -H "${target[$net,$sc]}" -p 22065 -t "$test" -l "$secs" -T "$pin" -P 0 \
        -- "${opt[@]}" -k "$keys")
    read -r b2 t2 < <(cpu_snapshot)
    printf '%s\n' "$raw"
    printf '%s\n' "$raw" | awk -F= -v OFS=, -v e=e3 -v m="$name" -v w="$test" -v s="$sc" -v p="$size" -v r="$run" \
        -v st="$started" -v h="$(hostname)" -v kr="$(uname -r)" -v cpu="$(awk -v a="$b1" -v b="$b2" -v c="$t1" -v d="$t2" 'BEGIN{printf "%.3f", 100*(b-a)/(d-c)}')" '
        { v[$1] = $2 }
        END {
            if (!(v["THROUGHPUT"] > 0)) { print "netperf 沒有有效結果" > "/dev/stderr"; exit 1 }
            pre = e OFS m OFS w OFS s OFS p OFS 1 OFS r OFS st OFS h OFS kr
            if (w == "TCP_STREAM") {
                if (v["THROUGHPUT_UNITS"] != "10^6bits/s") { print "單位錯誤" > "/dev/stderr"; exit 1 }
                print pre, "throughput_mbps", "Mbit/s", v["THROUGHPUT"]
            } else {
                if (v["THROUGHPUT_UNITS"] != "Trans/s") { print "單位錯誤" > "/dev/stderr"; exit 1 }
                print pre, "rate_ops_s", "ops/s", v["THROUGHPUT"]
                print pre, "latency_mean_us", "us", v["MEAN_LATENCY"]
                print pre, "latency_p99_us", "us", v["P99_LATENCY"]
            }
            print pre, "cpu_pct", "%", cpu
        }' >> "$f"
    echo "run=$run net=$name scenario=$sc test=$test started=$started value=$(printf '%s\n' "$raw" | sed -n 's/^THROUGHPUT=//p') retrans_local=$(printf '%s\n' "$raw" | sed -n 's/^LOCAL_TRANSPORT_RETRANS=//p') retrans_remote=$(printf '%s\n' "$raw" | sed -n 's/^REMOTE_TRANSPORT_RETRANS=//p') loadavg=$(cut -d' ' -f1-3 /proc/loadavg)" >> "$out/runs.log"
    if [[ $test == TCP_CRR ]]; then sleep "$cooldown"; else sleep 2; fi
}

cells=("cross-node TCP_STREAM 1024" "cross-node TCP_RR 64" "cross-node TCP_CRR 64" "same-node TCP_RR 64" "same-node TCP_CRR 64")
if [[ -n ${TESTS:-} ]]; then IFS=';' read -ra cells <<< "$TESTS"; fi
for (( run = 1; run <= reps; run++ )); do
    if (( run % 2 )); then order=(host pod); else order=(pod host); fi
    for cell in "${cells[@]}"; do
        read -r sc test size <<< "$cell"
        for net in "${order[@]}"; do one "$net" "$sc" "$test" "$size" "$run"; done
    done
done

{
    echo "finished_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    cilium_status
} >> "$out/environment.txt" 2>&1
k -n "$ns" delete pod -l app=f23 --wait=false
date -u +%Y-%m-%dT%H:%M:%SZ > "$out/COMPLETE"
if [[ -n ${SUDO_USER:-} ]]; then chown -R "$SUDO_USER:" "$out"; fi
echo "完成：$out"
