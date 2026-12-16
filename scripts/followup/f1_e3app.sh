#!/usr/bin/env bash
# F1：E3.5 同節點 veth 異常慢的補做。包住 C 的 scripts/e3/app-benchmark.sh（NGINX、Redis SET、GET 各 10 次，
# 100 連線，條件同正式批），另外記錄：
#   - 量測前後兩個節點的 cilium-dbg status --verbose（Device Mode、Hubble Flows/s）
#   - 量測期間 VM1 的 Cilium drop 事件（cilium-dbg monitor --type drop）
#   - 量測期間 VM1 各介面的 netif_rx（backlog）次數：主機端 lxc*／Pod 內 eth0 都會列出
# 開始前重啟 cilium agent（大綱 F1 第 1 步），app-benchmark.sh 每次都會建立新的測試 Pod。
#
# 用法（VM1，repo 根目錄，整支以 sudo 執行；外層用 script 錄下過程）：
#   out=results/followup/F1-e3app-same-node-$(date -u +%Y%m%d)
#   mkdir -p "$out/logs" && sudo -v
#   script -q -f -T "$out/logs/LABEL.timing" -c "sudo bash scripts/followup/f1_e3app.sh $out MODE LABEL" "$out/logs/LABEL.log"
#   MODE = 目前叢集的 Cilium datapath（veth｜netkit）；LABEL 例如 veth-1、netkit-1、veth-hubble-off、veth-2
# 結果放在 OUT/LABEL/（app-benchmark.sh 的輸出整個搬進來）。
set -euxo pipefail

out=${1:?用法：sudo bash f1_e3app.sh OUT_DIR veth|netkit LABEL}
mode=${2:?用法：sudo bash f1_e3app.sh OUT_DIR veth|netkit LABEL}
label=${3:?用法：sudo bash f1_e3app.sh OUT_DIR veth|netkit LABEL}
[[ $mode == veth || $mode == netkit ]] || exit 2
(( EUID == 0 )) || { echo "請用 sudo 執行" >&2; exit 1; }
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
dir="$out/$label"
[[ ! -e $dir/COMPLETE ]] || { echo "$dir 已完成，請換 LABEL" >&2; exit 1; }
mkdir -p "$dir"

n1=$(kubectl get nodes -l node-role.kubernetes.io/control-plane -o jsonpath='{.items[0].metadata.name}')
agent_of() { kubectl -n kube-system get pods -l k8s-app=cilium --field-selector "spec.nodeName=$1" -o jsonpath='{.items[0].metadata.name}'; }
cilium_status() {
    for node in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}'); do
        echo "===== cilium-dbg status --verbose ($node) $(date -u +%Y-%m-%dT%H:%M:%SZ) ====="
        kubectl -n kube-system exec "$(agent_of "$node")" -c cilium-agent -- cilium-dbg status --verbose
    done
}

kubectl -n kube-system rollout restart daemonset/cilium
kubectl -n kube-system rollout status daemonset/cilium --timeout=300s
sleep 10
{
    echo "started_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "git_commit=$(git -C "$root" rev-parse --short HEAD)"
    echo "hostname=$(hostname)"
    echo "kernel=$(uname -r)"
    echo "nproc=$(nproc)"
    free -m
    echo "label=$label cluster_datapath=$mode"
    echo "hubble_enabled=$(kubectl -n kube-system get cm cilium-config -o jsonpath='{.data.enable-hubble}')"
    ethtool -k ens33 | grep -E '^(tcp-segmentation-offload|generic-segmentation-offload):'
    kubectl get nodes -o wide
    cilium_status
} > "$dir/environment.txt" 2>&1

kubectl -n kube-system exec "$(agent_of "$n1")" -c cilium-agent -- cilium-dbg monitor --type drop > "$dir/drops.txt" 2>&1 &
mon=$!
bpftrace -e 'tracepoint:net:netif_rx { @netif_rx[str(args->name)] = count(); }' > "$dir/backlog.txt" 2>&1 &
bt=$!
stop_bg() { kill -INT "$bt" 2> /dev/null || true; kill "$mon" 2> /dev/null || true; wait "$bt" "$mon" 2> /dev/null || true; }
trap stop_bg EXIT
sleep 3

before=$(ls -d "$root"/results/e3-app/*/ 2> /dev/null | sort || true)
CONNECTIONS=100 DURATION=30 THREADS=2 REDIS_REQUESTS=100000 bash "$root/scripts/e3/app-benchmark.sh" "$mode" "$n1" "$n1"
new=$(comm -13 <(printf '%s\n' "$before") <(ls -d "$root"/results/e3-app/*/ | sort) | tail -1)
[[ -n $new && -e $new/COMPLETE ]] || { echo "找不到 app-benchmark 的輸出" >&2; exit 1; }

stop_bg
trap - EXIT
mv "$new" "$dir/app-benchmark"
{
    echo "finished_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    cilium_status
} >> "$dir/environment.txt" 2>&1
echo "drop 事件行數：$(grep -c 'xx drop' "$dir/drops.txt" || true)"
sort -t: -k2 -n "$dir/backlog.txt" | tail -n 8
for op in wrk redis-set redis-get; do
    echo "$op rate_ops_s 中位數：$(awk -F, '$11=="rate_ops_s"{print $13}' "$dir/app-benchmark/$op.csv" | sort -n | awk '{a[NR]=$1} END{print (a[5]+a[6])/2}')"
done
date -u +%Y-%m-%dT%H:%M:%SZ > "$dir/COMPLETE"
if [[ -n ${SUDO_USER:-} ]]; then chown -R "$SUDO_USER:" "$out"; fi
echo "完成：$dir"
