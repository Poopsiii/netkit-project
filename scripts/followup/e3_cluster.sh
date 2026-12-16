#!/usr/bin/env bash
# F1／F2／F3：在 B 的兩台 VM 上建立與 E3 正式叢集相同版本的 k3s + Cilium（依 docs/e3-dual-node-setup.md）。
# 以一般使用者執行（內部會用 sudo），在 repo 根目錄。
#
#   VM1：bash scripts/followup/e3_cluster.sh server SERVER_IP          # 安裝 k3s server 與 Cilium CLI
#   VM1：bash scripts/followup/e3_cluster.sh token                      # 顯示 join token（只在 VM 之間複製，不要貼到聊天或 Git）
#   VM2：bash scripts/followup/e3_cluster.sh agent SERVER_IP NODE_IP    # 安裝 k3s agent（會要求輸入 token，不會顯示）
#   VM1：bash scripts/followup/e3_cluster.sh cilium veth|netkit SERVER_IP
#   VM1：bash scripts/followup/e3_cluster.sh check veth|netkit         # 兩個節點 Ready、Device Mode 正確、各節點 Cilium 狀態
#
# 版本固定為 E3 正式叢集：K3s v1.37.2+k3s1、Cilium 1.20.5、Cilium CLI v0.20.3。
# Cilium 設定沿用 configs/e3/values-MODE-dual-node.yaml，只把 k8sServiceHost 改成 SERVER_IP。
set -euxo pipefail

K3S_VERSION=v1.37.2+k3s1
CILIUM_VERSION=1.20.5
CLI_VERSION=v0.20.3
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
export KUBECONFIG="$HOME/.kube/config"
ip_re='^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$'

install_cli() {
    if command -v cilium > /dev/null && cilium version --client 2> /dev/null | grep -q "${CLI_VERSION#v}"; then return; fi
    local tmp
    tmp=$(mktemp -d)
    (cd "$tmp" &&
        curl -fsSL --retry 3 --remote-name-all \
            "https://github.com/cilium/cilium-cli/releases/download/$CLI_VERSION/cilium-linux-amd64.tar.gz"{,.sha256sum} &&
        sha256sum --check cilium-linux-amd64.tar.gz.sha256sum &&
        sudo tar xzf cilium-linux-amd64.tar.gz -C /usr/local/bin)
    rm -rf "$tmp"
    cilium version --client
}

case ${1:-} in
    server)
        ip=${2:?用法：e3_cluster.sh server SERVER_IP}
        [[ $ip =~ $ip_re ]] || exit 2
        if ! command -v k3s > /dev/null; then
            curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION=$K3S_VERSION sh -s - server \
                --flannel-backend=none --disable-network-policy --disable-kube-proxy --node-ip "$ip"
        fi
        mkdir -p "$HOME/.kube"
        sudo install -m 600 -o "$(id -u)" -g "$(id -g)" /etc/rancher/k3s/k3s.yaml "$KUBECONFIG"
        install_cli
        k3s --version
        kubectl get nodes -o wide
        ;;
    token)
        set +x
        sudo cat /var/lib/rancher/k3s/server/node-token
        ;;
    agent)
        server=${2:?用法：e3_cluster.sh agent SERVER_IP NODE_IP}
        ip=${3:?用法：e3_cluster.sh agent SERVER_IP NODE_IP}
        [[ $server =~ $ip_re && $ip =~ $ip_re ]] || exit 2
        if command -v k3s > /dev/null; then echo "k3s 已安裝"; exit 0; fi
        set +x
        read -rsp 'K3s token（輸入時不會顯示）: ' TOKEN; echo
        curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION=$K3S_VERSION K3S_URL="https://$server:6443" \
            K3S_TOKEN="$TOKEN" sh -s - agent --node-ip "$ip"
        unset TOKEN
        set -x
        k3s --version
        ;;
    cilium)
        mode=${2:?用法：e3_cluster.sh cilium veth|netkit SERVER_IP}
        server=${3:?用法：e3_cluster.sh cilium veth|netkit SERVER_IP}
        [[ $mode == veth || $mode == netkit ]] || exit 2
        [[ $server =~ $ip_re ]] || exit 2
        if kubectl -n kube-system get daemonset cilium > /dev/null 2>&1; then
            echo "Cilium 已安裝。要換模式請還原 k3s-no-cni 快照，不要在同一個叢集重裝。" >&2
            exit 1
        fi
        cilium install --version "$CILIUM_VERSION" -f "$root/configs/e3/values-$mode-dual-node.yaml" \
            --set k8sServiceHost="$server" --set k8sServicePort=6443
        cilium status --wait --wait-duration 10m
        bash "$0" check "$mode"
        ;;
    check)
        mode=${2:?用法：e3_cluster.sh check veth|netkit}
        kubectl wait --for=condition=Ready node --all --timeout=300s
        kubectl get nodes -o wide
        actual=$(kubectl -n kube-system get cm cilium-config -o jsonpath='{.data.datapath-mode}')
        [[ $actual == "$mode" ]] || { echo "datapath-mode 是 $actual，不是 $mode" >&2; exit 1; }
        for node in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}'); do
            pod=$(kubectl -n kube-system get pods -l k8s-app=cilium --field-selector "spec.nodeName=$node" \
                -o jsonpath='{.items[0].metadata.name}')
            status=$(kubectl -n kube-system exec "$pod" -c cilium-agent -- cilium-dbg status)
            printf '%s\n' "$status"
            grep -Eq "Device Mode:[[:space:]]+$mode([[:space:]]|$)" <<< "$status" ||
                { echo "$node 的 Device Mode 不是 $mode" >&2; exit 1; }
        done
        echo "檢查通過：兩個節點 Ready，Device Mode 皆為 $mode"
        ;;
    *)
        echo "用法：e3_cluster.sh {server|token|agent|cilium|check} ..." >&2
        exit 2
        ;;
esac
