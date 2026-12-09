# E3：Kubernetes + Cilium 網路實驗

比較 hostNetwork、Cilium veth 與 Cilium netkit 在同節點及跨節點環境下的網路效能。

## 開發進度

| 項目 | 狀態 |
| --- | --- |
| E3-1：單節點 Cilium veth | 功能驗證完成 |
| E3-2：單節點 Cilium netkit | 功能驗證完成 |
| E3-3：雙節點 Kubernetes Cluster | 功能驗證完成 |
| E3-4：netperf benchmark | 開發環境 smoke test 完成 |
| 正式效能量測 | 待 A 於統一量測機執行 |

## 環境版本

| 項目 | 版本 |
| --- | --- |
| Ubuntu | 24.04.5 Desktop |
| Linux Kernel | 6.8.0-151-generic |
| K3s | v1.37.2+k3s1 |
| Cilium | v1.20.5 |
| Cilium CLI | v0.20.3 |
| Container Runtime | K3s containerd |
| netperf | 2.7.0 |

## 檔案說明

| 檔案 | 用途 |
| --- | --- |
| install-k3s.sh | 安裝單節點 K3s Server |
| install-cilium.sh | 安裝指定 Cilium datapath |
| validate-dual-node.sh | 雙節點環境驗證 |
| prepare-netperf.sh | 準備 netperf binary 與 ConfigMap |
| render-netperf.sh | 產生指定拓撲的 Pod YAML |
| netperf-adapter.sh | 執行 netperf 並輸出共用量測指標 |
| ../../configs/e3/netperf-pods.yaml.in | netperf Pod 範本 |
| ../../configs/e3/values-veth.yaml | 單節點 veth 設定 |
| ../../configs/e3/values-netkit.yaml | 單節點 netkit 設定 |
| ../../configs/e3/values-veth-dual-node.yaml | 雙節點 veth 設定 |
| ../../configs/e3/values-netkit-dual-node.yaml | 雙節點 netkit 設定 |

## 環境建置

單節點安裝方式：

```bash
bash scripts/e3/install-k3s.sh
bash scripts/e3/install-cilium.sh veth
```

netkit 模式應從適當的乾淨環境重新部署，不要直接在既有 Cluster 執行上述安裝腳本切換 datapath。

雙節點建置及驗證請參考：

- [Dual-node setup](../../docs/e3-dual-node-setup.md)
- [Dual-node troubleshooting](../../docs/e3-dual-node-troubleshooting.md)
- [Dual-node validation](../../docs/e3-dual-node-validation.md)

## netperf 測試

以下指令均在 K3s Server VM 的專案根目錄執行。

### 1. 確認節點及 Cilium 模式

```bash
sudo k3s kubectl get nodes -o wide
sudo k3s kubectl -n kube-system get configmap cilium-config \
  -o jsonpath='{.data.datapath-mode}'
echo
```

確認兩個 Node 均為 Ready，且目前 datapath 與欲量測的模式一致。

### 2. 準備 netperf

```bash
bash scripts/e3/prepare-netperf.sh
```

此腳本會下載指定版本的 amd64 netperf 套件、驗證 SHA-256，並在 e3-netperf namespace 建立 ConfigMap。

### 3. 指定實驗參數

```bash
CLIENT_NODE="<實際的 Server Node 名稱>"
AGENT_NODE="<實際的 Agent Node 名稱>"

MODE=netkit
SCENARIO=same-node
NETWORK=pod
SECONDS_PER_RUN=3
```

MODE 可使用 hostNetwork、veth 或 netkit。

SCENARIO 可使用 same-node 或 cross-node。

veth 與 netkit 使用 NETWORK=pod；hostNetwork 使用 NETWORK=hostNetwork。

MODE 必須與實際網路環境一致。設定此變數不會切換 Cilium datapath。

### 4. 部署測試 Pod

先清除前一組測試 Pod，再建立新拓撲：

```bash
sudo k3s kubectl -n e3-netperf delete pod \
  netperf-client netperf-server \
  --ignore-not-found --wait=true

bash scripts/e3/render-netperf.sh \
  "$NETWORK" "$SCENARIO" \
  "$CLIENT_NODE" "$AGENT_NODE" |
  sudo k3s kubectl apply -f -

sudo k3s kubectl -n e3-netperf wait \
  --for=condition=Ready \
  pod/netperf-client pod/netperf-server \
  --timeout=180s

sudo k3s kubectl -n e3-netperf get pods -o wide
```

取得 Server Pod 的 IPv4 位址：

```bash
TARGET_IP=$(sudo k3s kubectl -n e3-netperf \
  get pod netperf-server \
  -o jsonpath='{.status.podIP}')

echo "$TARGET_IP"
```

確認 Pod 所在節點與預期拓撲一致。hostNetwork 模式使用節點網路及其 IP 位址。

### 5. 執行共用 benchmark runner

建立新的開發測試結果目錄：

```bash
mkdir -p results/smoke
OUT_DIR=$(mktemp -d results/smoke/e3-netperf-XXXXXX)
```

執行三種 workload：

```bash
for TEST in TCP_STREAM TCP_RR TCP_CRR; do
    if [[ "$TEST" == TCP_STREAM ]]; then
        SIZE=1024
    else
        SIZE=64
    fi

    bash run_bench.sh \
        "$OUT_DIR/${MODE}_${SCENARIO}_${TEST}.csv" \
        e3 "$MODE" "$TEST" "$SCENARIO" "$SIZE" 1 -- \
        bash scripts/e3/netperf-adapter.sh \
        e3-netperf netperf-client "$TARGET_IP" \
        "$TEST" "$SIZE" "$SECONDS_PER_RUN" || break
done
```

共用 runner 會對每組固定條件執行十次量測，所有量測成功後才發布 CSV。

以上參數為開發 smoke test 使用的設定，不代表最終正式實驗參數。

### 6. 清理測試 Pod

```bash
sudo k3s kubectl -n e3-netperf delete pod \
  netperf-client netperf-server \
  --ignore-not-found --wait=true
```

切換 Cilium datapath 前，應依雙節點建置文件完成清理及環境驗證。

## 實驗矩陣

| 網路模式 | same-node | cross-node |
| --- | --- | --- |
| hostNetwork | STREAM、RR、CRR | STREAM、RR、CRR |
| veth | STREAM、RR、CRR | STREAM、RR、CRR |
| netkit | STREAM、RR、CRR | STREAM、RR、CRR |

基本矩陣包含 18 組測試，每組重複十次。

## 量測指標與限制

- TCP_STREAM：throughput_mbps、cpu_pct。
- TCP_RR／TCP_CRR：rate_ops_s、latency_mean_us、latency_p99_us、cpu_pct。
- STREAM 的 payload_bytes 為 netperf 傳送訊息大小。
- RR／CRR 的 payload_bytes 為 request 與 response 各自的大小。
- 目前 adapter 使用單連線測試。
- cpu_pct 由 Server VM 的 /proc/stat 計算，為整台 VM 的 CPU 使用率，不是單一 Pod 或雙節點 CPU 使用率總和。
- latency_p99_us 為 netperf 單次量測回報的請求延遲 p99，與十次重複觀測值的 p99 不同。
- hostNetwork 使用目前所在 Cluster 的節點網路，不代表完全移除 Kubernetes 或 Cilium 的原生環境。
- 正式量測前須確認兩台 VM 的核心、網卡、資源配置與量測參數一致。

CSV 格式及繪圖方式依照 [共用量測規格](../../docs/benchmark.md)。

開發測試結果不得直接當作正式效能比較。正式結果由 A 在統一量測機重跑後存入 results/final/。

## 驗證紀錄

單節點 veth 與 netkit 的 Connectivity Test 均為 79 tests、308 actions 成功，59 tests skipped。

雙節點功能驗證及開發紀錄請參考 [E3 開發紀錄](../../docs/e3-log.md)。