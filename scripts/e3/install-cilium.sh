#!/usr/bin/env bash
set -euo pipefail

# Usage:
# bash scripts/e3/install-cilium.sh veth
# bash scripts/e3/install-cilium.sh netkit
#
# Run only on a clean K3s cluster without Cilium installed.
# Do not use this script to switch an existing Cilium cluster
# from veth to netkit or vice versa.

MODE="${1:-}"

if [[ "$MODE" != "veth" && "$MODE" != "netkit" ]]; then
    echo "Usage: bash scripts/e3/install-cilium.sh {veth|netkit}"
    exit 1
fi

if ! command -v cilium >/dev/null 2>&1; then
    echo "Error: Cilium CLI is not installed."
    exit 1
fi

export KUBECONFIG="$HOME/.kube/config"

if [[ ! -r "$KUBECONFIG" ]]; then
    echo "Error: kubeconfig not found or not readable."
    exit 1
fi

if kubectl -n kube-system get daemonset cilium \
    >/dev/null 2>&1; then
    echo "Error: Cilium is already installed."
    echo "Restore the clean Before-K3s-Cilium snapshot first."
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
VALUES="$PROJECT_ROOT/configs/e3/values-$MODE.yaml"

if [[ ! -f "$VALUES" ]]; then
    echo "Error: Missing configuration: $VALUES"
    exit 1
fi

NODE_IP="$(ip -4 route get 1.1.1.1 | \
    awk '{for(i=1;i<=NF;i++) if($i=="src") {print $(i+1); exit}}')"

if [[ -z "$NODE_IP" ]]; then
    echo "Error: Cannot detect node IPv4 address."
    exit 1
fi

echo "===== Deployment ====="
echo "Mode: $MODE"
echo "Node IP: $NODE_IP"
echo "Values: $VALUES"

cilium install --version 1.20.5 \
    --values "$VALUES" \
    --set k8sServiceHost="$NODE_IP" \
    --set k8sServicePort=6443

echo "===== Waiting for Cilium ====="
cilium status --wait --wait-duration 5m

echo "===== Kubernetes Nodes ====="
kubectl get nodes -o wide

echo "===== Datapath Mode ====="
cilium config view | grep '^datapath-mode'
