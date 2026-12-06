# E3-3 — Debug 與遷移紀錄

- 2026-12-06：在專用雙節點 veth cluster 清除測試 namespaces、備份設定，確認無 PV/PVC；cordon 兩台 nodes，將 coredns、local-path-provisioner、metrics-server、traefik 縮為 0，將 traefik Service 暫改 ClusterIP，使 ServiceLB Pods 移除。確認無一般 CiliumEndpoint 後才切換。此為本次實驗停機操作，不是通用遷移腳本。
- 初次 `cilium upgrade --version 1.20.5 --reuse-values --set bpf.datapathMode=netkit --restart` 後 Agent config init container exit 255，連線 127.0.0.1:6443 refused。Agent 只有本地 6444 listener；直連 Server 6443 回 HTTP 401，證明可達。
- 修正：`cilium upgrade --version 1.20.5 --reuse-values --set bpf.datapathMode=netkit --set k8sServiceHost=192.168.178.128 --set k8sServicePort=6443 --restart`。兩台 Agent 隨後 ready。
- Operator 因兩台 nodes cordon 而 Pending（FailedScheduling）。解除 Server cordon，Operator 進入 Running；先前 progress deadline 已超時，改以 `kubectl wait --for=condition=Ready pod -l io.cilium/app=operator -n kube-system --timeout=120s` 驗收成功。
- 確認雙節點 Device Mode netkit 後，解除 Agent cordon、恢復四個 Deployment 至 1 replica、Traefik Service 改回 LoadBalancer。六個系統 endpoints ready。NodePort 與部分系統 Pods 位置改變。
- Cilium CLI dry-run Helm Values 顯示 127.0.0.1，與實際設定不一致；查 Helm release v3 config 與 DaemonSet env 均確認 192.168.178.128。正式 netkit 設定證據為 helm-values-actual.json。不要提交完整 Helm Secret 或 token。
- VMware clone Shared Folder 已存在但停用；啟用既有 share 並 vmhgfs-fuse 掛載，無需重裝 VMware Tools。Server/Agent 共 29 個檔案完成 Windows 備份且 evidence diff 驗證成功。

正式 benchmark 前修正舊 veth snapshot 的 API 位址、重新驗證並統一背景工作負載。不重跑已通過的功能驗證，除非環境有變更。
