# E3：Kubernetes + Cilium 網路實驗

比較 hostNetwork、Cilium veth 與 Cilium netkit
在同節點及跨節點環境下的網路效能。

目前已完成 E3-1、E3-2 單節點功能驗證。
雙節點環境與效能量測尚未完成。

## 環境版本

| 項目 | 版本 |
| --- | --- |
| Ubuntu | 24.04.5 Desktop |
| Linux Kernel | 6.8.0-151-generic |
| K3s | v1.37.2+k3s1 |
| Cilium | v1.20.5 |
| Cilium CLI | v0.20.3 |
| Container Runtime | K3s containerd |

## 檔案

| 檔案 | 用途 |
| --- | --- |
| install-k3s.sh | 安裝單節點 K3s Server |
| install-cilium.sh | 安裝指定 Cilium datapath |
| ../../configs/e3/values-veth.yaml | veth 設定 |
| ../../configs/e3/values-netkit.yaml | netkit 設定 |

## 前置條件

- 已完成共用 VM 的 install.sh。
- 使用 Linux 6.8 核心。
- 已安裝 Cilium CLI v0.20.3。
- 從乾淨且尚未安裝 K3s 的 VM 開始。

## 安裝方式

在 Ubuntu VM 的專案根目錄執行。

以下腳本已完成靜態及 Bash 語法檢查，
但尚未進行完整自動化部署驗證。

### veth

```bash
bash scripts/e3/install-k3s.sh
bash scripts/e3/install-cilium.sh veth
```

### netkit

還原乾淨的 VM 環境後執行：

```bash
bash scripts/e3/install-k3s.sh
bash scripts/e3/install-cilium.sh netkit
```

不要在既有 Cilium Cluster 直接執行上述腳本切換模式。

## 功能驗證

```bash
kubectl get nodes -o wide
kubectl get pods -A -o wide
cilium status --wait
cilium config view
cilium connectivity test
```

預期 Node 為 Ready，Cilium 元件正常運行，
datapath-mode 與實驗設定一致。

兩種模式先前皆透過手動部署完成 Connectivity Test。

## 驗證結果

| 模式 | 成功測試 | 成功動作 | 略過測試 |
| --- | --- | --- | --- |
| veth | 79 | 308 | 59 |
| netkit | 79 | 308 | 59 |

驗證紀錄位於 ../../results/e3/validation/。

## 已知限制

- 目前僅完成單節點功能驗證。
- 尚未確認 BPF Host Routing 的實際狀態。
- 安裝腳本尚未完整重新部署驗證。
- 尚未產生效能數據。
- 雙節點及 hostNetwork benchmark 尚待實作。

詳細實作紀錄見 ../../docs/e3-log.md。
