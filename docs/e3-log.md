# E3 開發紀錄

## E3-1：單節點 Cilium veth

已完成：

- 安裝 K3s，停用 Flannel、內建 Network Policy 與 kube-proxy。
- 安裝 Cilium v1.20.5，使用 veth datapath。
- 確認 Kubernetes Node Ready。
- 確認 Cilium Agent、Operator、Envoy 正常。
- 確認 datapath-mode 為 veth。
- Connectivity Test：79 tests、308 actions 成功，59 tests skipped。

VM Snapshot：After-Cilium-veth。

## E3-2：單節點 Cilium netkit

從 Before-K3s-Cilium Snapshot 重新部署。

- 使用與 veth 相同的 K3s、Cilium 及 Kernel 版本。
- 確認 Kubernetes Node Ready。
- 確認 datapath-mode 為 netkit。
- 確認 Cilium Agent 回報 Device Mode: netkit。
- Connectivity Test：79 tests、308 actions 成功，59 tests skipped。

VM Snapshot：After-Cilium-netkit。

## 實驗控制變因

- K3s 與 Cilium 版本一致。
- Kernel 版本一致。
- 使用 native routing。
- 使用相同的 Pod CIDR 與 BPF masquerade 設定。
- 兩份 values YAML 的實質設定差異為 datapathMode。

## 可重現性

已整理兩份安裝腳本與兩份 Cilium values YAML。

腳本已完成 Bash 語法及靜態內容檢查，
尚未從乾淨 VM 重新執行完整安裝流程。

實際成功的功能驗證來自先前手動部署。

## 尚未完成

- ip -d link 確認 Pod netkit 裝置。
- BPF Host Routing 狀態驗證。
- E3-3：雙節點 Kubernetes Cluster。
- E3-4：Pod-to-Pod netperf 與 hostNetwork baseline。
- 開發及正式效能 CSV。

## 後續工作

保留原始單節點 Snapshot，建立獨立雙節點 VM 環境。
確認 VM、Node、Pod 三層網路均可互通後再開始效能量測。

正式量測由 A 在統一量測機執行。
目前的功能驗證紀錄不屬於正式效能數據。
