# F1：E3.5 同節點應用程式（NGINX／Redis）在乾淨叢集重跑

**結論：在 Hyper-V 關閉（CPL0）的乾淨雙節點叢集上，同節點 NGINX、Redis SET、GET 的 veth 和 netkit 差距都在 1.5% 以內。兩輪 veth 之間差距 < 2%，關掉 Hubble 也沒有變化（< 1%）。A 正式批中 veth 比 netkit 慢 8–10 倍的情況沒有重現。backlog 次數顯示，兩種模式的封包經過 backlog 的次數相同，只是位置不同。**

整體報告見 [補做實驗結果報告](../README.md)。

## 條件

| 項目 | 值 |
| --- | --- |
| 環境 | B 的筆電，兩台 VM 皆為 CPL0。叢集設定與 A 正式叢集的 `cilium config view` 完全相同（見總報告） |
| 工作負載 | C 的 `scripts/e3/app-benchmark.sh MODE n1 n1`，參數與 A 正式批相同：`CONNECTIONS=100 DURATION=30 THREADS=2 REDIS_REQUESTS=100000`，NGINX、Redis SET、GET 各 10 次 |
| 包裝腳本 | `scripts/followup/f1_e3app.sh`：開始前重啟 cilium agent；記錄前後兩個節點的 `cilium-dbg status --verbose`；量測期間記錄 VM1 的 `cilium-dbg monitor --type drop` 和 bpftrace `net:netif_rx` 依裝置計數 |
| 順序 | 每個 Cilium 叢集先跑 F2/F3，再跑 F1 |

| 標籤 | 叢集 | Hubble | 開始時間（UTC） | git |
| --- | --- | --- | --- | --- |
| `veth-1` | veth 第一輪 | 開 | 2026-12-16 09:50 | `b751435` |
| `veth-hubble-off` | 同一個 veth 叢集，`hubble.enabled=false` | 關 | 10:17 | `c291bc9` |
| `netkit-1` | netkit（從快照 `k3s-no-cni` 重新安裝） | 開 | 15:23 | `da8ed79` |
| `veth-2` | veth 第二輪（從快照重新安裝） | 開 | 16:11 | `2b73c8f` |

每個標籤的資料夾內容：
- `app-benchmark/`：原始 CSV，以及 app-benchmark.sh 的完整輸出；
- `environment.txt`、`drops.txt`、`backlog.txt`、`COMPLETE`；
- 終端機紀錄在 `logs/LABEL.log`；
- 主機環境在 `environment-host-{veth,netkit,veth2}.txt`。

## 結果（rate_ops_s 中位數，十次）

| 測試 | veth-1 | veth-hubble-off | netkit-1 | veth-2 | A 正式批 veth | A 正式批 netkit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| NGINX（wrk） | 111238 | 111080 | 111706 | 111365 | 4851 | 39115 |
| Redis SET | 164475 | 163132 | 165976 | 167650 | 5648 | 56370 |
| Redis GET | 167084 | 167786 | 167085 | 166667 | 5756 | 57192 |

每組十次的最大／最小都 ≤ 1.13×。A 的數字來自 `results/final/e3-app/*_same-node_*`，量測機不同，只比較趨勢。

## drop 與 backlog

| 標籤 | Cilium drop 事件 | backlog 主要裝置（netif_rx 次數） |
| --- | --- | --- |
| veth-1 | 84（Unsupported L2 50、L3 34） | `lxc…` 69,879,049＋67,852,960＋2,008,724 |
| veth-hubble-off | 82（L2 50、L3 32） | `lxc…` 70,002,052＋67,974,010＋2,008,724 |
| netkit-1 | 18（L3 18） | `eth0` 139,404,445（主機端 `lxc…` 只有數千次） |
| veth-2 | 83（L2 50、L3 33） | `lxc…` 70,266,649＋68,240,304＋2,008,724 |

- **drop 事件都是 Cilium 不處理的非 IP 背景封包**，數量很少，而且 Hubble 開或關都一樣，和量測流量無關。
- **backlog 總數相同**：veth 三個 `lxc` 介面合計約 1.397 億次，netkit 的 `eth0` 約 1.394 億次。
  - bpftrace 依裝置名稱統計，所有 Pod 的 `eth0` 同名，所以會合在一起計數。
  - 這和 Linux 6.8 的程式碼一致：
    - veth：Pod 送出的封包經過 `veth_xmit()`，在主機端 `lxc` 進入 backlog；
    - netkit：送往目的 Pod 時由 `netkit_xmit()` 呼叫 `__netif_rx()`，在 Pod 的 `eth0` 進入 backlog。
  - 不掛自訂 BPF 的 netkit 並沒有省下 backlog。

## 限制與問題紀錄

- **veth-hubble-off 第一次嘗試失敗，還沒有開始量測。**
  - `cilium upgrade --reuse-values` 把 `k8sServiceHost` 改成 `127.0.0.1`，VM2 的 agent 因此無法啟動；包裝腳本在 rollout 等待逾時後中止。
  - 紀錄保留在 `logs/veth-hubble-off-failed1.*`。
  - 加上 `--set k8sServiceHost=192.168.5.131 --set k8sServicePort=6443` 重新更新後才完成量測，`environment.txt` 中的 `hubble_enabled=false` 已確認。
- 大綱建議用 `hubble observe` 記錄流量，本次改用 `cilium-dbg monitor --type drop` 記錄丟包；在 Hubble 關閉時也能使用。
- 只量同節點。跨節點在 A 的正式批要降到 25 條連線才能完成，這次沒有重跑。
