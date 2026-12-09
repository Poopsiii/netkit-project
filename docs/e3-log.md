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

---

## E3-3：雙節點環境完成（2026-12-06）

- 完成雙節點 K3s Cluster 建置。
- 完成 Cilium veth 與 netkit 雙節點環境驗證。
- 驗證同節點及跨節點 ICMP、HTTP 連通性。
- 驗證 native routing 與 kernel netkit L3 裝置。
- 保留兩種 datapath 對應的 VM Snapshot。
- 整理雙節點建置、除錯及驗證文件。
- 已透過 PR #6 合併至 main。

自動驗證腳本已完成語法檢查，完整功能驗證以實際手動操作紀錄為準。

## E3-4：netperf benchmark（2026-12-07）

### 實作內容

- 建立 netperf Client／Server Pod YAML 範本。
- 支援指定 Node、same-node、cross-node 與 hostNetwork。
- 固定 Debian container image digest 與 netperf 套件版本。
- 使用 SHA-256 驗證下載套件。
- 透過 ConfigMap 提供 netperf 及 netserver binary。
- 使用非 root 使用者執行測試 Pod。
- 建立 netperf adapter，支援 TCP_STREAM、TCP_RR、TCP_CRR。
- 加入量測逾時、數值及單位檢查。
- 介接 E1 提供的 run_bench.sh 與 scripts/bench_csv.py。

### 開發測試參數

| 項目 | 設定 |
| --- | --- |
| 網路模式 | hostNetwork、veth、netkit |
| 拓撲 | same-node、cross-node |
| Workload | TCP_STREAM、TCP_RR、TCP_CRR |
| 重複次數 | 10 |
| 單次測試時間 | 3 秒 |
| STREAM 訊息大小 | 1024 Bytes |
| RR／CRR request、response 大小 | 各 64 Bytes |
| 連線數 | 1 |

### Smoke test 驗證

已於開發 VM 執行三種網路模式的基本矩陣測試。

其中 hostNetwork 與 netkit 共確認 12 份 CSV：

- TCP_STREAM 每份包含 20 筆量測紀錄。
- TCP_RR／TCP_CRR 每份包含 40 筆量測紀錄。
- 合計 400 筆量測紀錄，不含 CSV 表頭。
- CSV 欄位及指標名稱符合共用 benchmark 規格。
- 已完成數據抽樣檢查。

veth 開發測試結果保留於對應環境，尚待集中備份及完整驗收。

### 量測限制

- CPU 使用率為 Server VM 整體使用率，不代表單一 Pod 或兩台 VM 合計的 CPU 成本。
- 目前 adapter 使用單連線。
- 開發 smoke test 用於驗證工作流程，不作為正式效能結論。
- Windows Host 發生非正常系統當機，因此暫停額外效能測試，優先保存程式碼及完成文件交付。

### Git 交付

- 工作分支：c/e3-netperf。
- 測試工具 commit：842f550。
- 共用 runner 未修改。
- 正式效能量測由 A 在統一量測機執行。

### 目前剩餘工作

- 集中備份開發環境的 smoke CSV。
- 確認交付文件及 Git 分支內容。
- 建立 Pull Request 並交付組員。
- 由 A 執行正式效能量測。

本節更新後，前文「尚未完成」項目應視為當時的歷史開發狀態；最新進度以本節為準。