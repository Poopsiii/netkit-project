# E3-3 — 雙節點 K3s / Cilium 建置與交接

## 實驗環境

2026-12-04（veth）、2026-12-06（netkit）；VMware Workstation，兩台 VM 各 4 vCPU、4 GB RAM，Ubuntu 24.04.5 LTS，Linux 6.8.0-151-generic，e1000 / NAT。K3s v1.37.2+k3s1、Cilium 1.20.5、Cilium CLI 0.20.3。

| Node | IP | Pod CIDR |
|---|---|---|
| netkit-ubuntu-c (Server) | 192.168.178.128 | 10.42.0.0/24 |
| netkit-agent-c (Agent) | 192.168.178.129 | 10.42.1.0/24 |

## 重建方式（供 B / 正式實驗環境使用）

以下為依已驗證環境整理的重建指令，尚未在 A 的正式量測機重新執行。不要對現有正式環境直接重裝。先確認兩台 VM 的 hostname、machine-id、SSH host keys、MAC 與 IP 不重複，互相可達；IP 必須保持穩定。確認兩台 kernel 支援 CONFIG_NETKIT，並備妥可辨識 netkit 的 iproute2（本次使用 `/usr/local/bin/ip-netkit`）。

Server（新環境）：

```bash
curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION='v1.37.2+k3s1' sh -s - server --flannel-backend=none --disable-network-policy --disable-kube-proxy
sudo install -m 600 -o "$(id -u)" -g "$(id -g)" /etc/rancher/k3s/k3s.yaml "$HOME/.kube-e3-config"
export KUBECONFIG="$HOME/.kube-e3-config"
```

透過安全管道取得 Server `/var/lib/rancher/k3s/server/node-token`，不要放進 Git、聊天或紀錄。Agent（新環境）：

```bash
read -rsp 'K3s token: ' TOKEN; echo
curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION='v1.37.2+k3s1' K3S_URL=https://192.168.178.128:6443 K3S_TOKEN="$TOKEN" sh -s - agent
unset TOKEN
```

Server：先備妥 Cilium CLI（沿用 E3-1/E3-2 安裝文件），在 repo 根目錄擇一設定安裝 Cilium。若 IP 或 hostname 不同，先調整 values 與測試 YAML。兩份新 values 只差 datapathMode；veth 版本為修正 API 位址後的預定重建配置，不是舊 Snapshot 的實際設定。

```bash
cilium install --version 1.20.5 -f configs/e3/values-veth-dual-node.yaml
# netkit 使用獨立乾淨環境，改用 values-netkit-dual-node.yaml（不要在上行後直接執行第二次 install）
cilium status --wait
sudo k3s kubectl get nodes -o wide
```

## 已建置環境切換與驗證

本次實驗於專用 cluster 停機清除一般 Pods、暫停四個系統 Deployment 與 ServiceLB，再更新 Cilium；不是生產環境的無中斷遷移。既有 veth Pods 不可直接當成 netkit Pods。操作紀錄見 troubleshooting 文件。正式重建優先使用獨立乾淨環境。兩台 VM 的同模式 Snapshot 應成對還原；舊 veth snapshot API 位址需要修正並重新驗證後才能用於正式比較。

```bash
sudo k3s kubectl apply -f configs/e3/netkit-connectivity.yaml
sudo k3s kubectl -n netkit-e3 wait --for=condition=Ready pod --all --timeout=180s
bash scripts/e3/validate-dual-node.sh netkit
```

veth 環境改用 veth YAML 與 `veth` 參數。驗證腳本依本次手動驗證整理，尚未在 VM 實跑；不自動切換模式或安裝套件。

參考： [K3s network options](https://docs.k3s.io/installation/network-options/)、[Cilium 1.20 tuning guide](https://docs.cilium.io/en/stable/operations/performance/tuning/)、[Cilium upgrade guide](https://docs.cilium.io/en/stable/operations/upgrade/)。
