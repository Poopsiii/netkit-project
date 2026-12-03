#!/usr/bin/env bash
set -euo pipefail

# E3: Install K3s without the built-in CNI and kube-proxy.
# Run only on a clean Ubuntu VM.

if command -v k3s >/dev/null 2>&1; then
    echo "K3s is already installed. No changes made."
    exit 0
fi

curl -sfL https://get.k3s.io | \
    INSTALL_K3S_VERSION="v1.37.2+k3s1" \
    INSTALL_K3S_EXEC="server --flannel-backend=none --disable-network-policy --disable-kube-proxy" \
    sh -

mkdir -p "$HOME/.kube"

sudo install -m 600 \
    -o "$(id -u)" -g "$(id -g)" \
    /etc/rancher/k3s/k3s.yaml \
    "$HOME/.kube/config"

export KUBECONFIG="$HOME/.kube/config"

echo "===== K3s Version ====="
k3s --version

echo "===== Node Status ====="
kubectl get nodes -o wide
