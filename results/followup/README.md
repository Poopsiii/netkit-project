# 補做實驗結果報告（F1–F6）

**結論：在 Hyper-V 關閉（VMware `Monitor Mode: CPL0`）的乾淨環境重跑後，報告中 veth 大幅落後 netkit 的幾個結果都沒有重現。K8s + Cilium 下，veth 和 netkit 在 netperf 與 NGINX／Redis 的差距都在約 6% 以內，多數項目在 1% 以內。netkit 不掛自訂 BPF 時，封包經過 backlog 的總次數和 veth 相同，只是位置從主機端介面移到 Pod 內的 `eth0`。原本的落差（E2 共同降速、E3 跨節點 veth 430 Mbit/s、E3.5 同節點 veth 慢 8 倍）比較可能來自 ULM 環境下主機層級的不穩定，而不是 veth 本身。F4 的 A/B 對照支持這一點：同一台筆電只把 Hyper-V 打開，E2 三種模式就一起降速 5–18 倍，但同一批內 netkit 和 veth 仍然相當。**

- 補做期間：2026-12-16（台北時間 12/16 下午至 12/17 凌晨；F4 ULM 批在 12/17 01:08 重新開啟 Hyper-V 後執行）
- 執行者：B（李采紜），在自己的筆電上執行，使用 Claude Code 協助撰寫腳本與分析。
- 計畫：`補做實驗大綱-v2`。F1–F6 全部改在 B 的筆電上執行，原因是 A 的量測機無法關閉 Hyper-V。

## 總覽

| 編號 | 原本的問題 | 狀態 | 一句話結論 | 結果 |
| --- | --- | --- | --- | --- |
| F1 | E3.5 同節點 veth 比 netkit 慢 8–10 倍 | ✅ 完成 | 沒有重現：veth、netkit 差距 < 1.5%，關掉 Hubble 也沒差 | [F1-e3app-same-node-20261216](F1-e3app-same-node-20261216/README.md) |
| F2 | E3 跨節點 TCP_STREAM 波動大（veth 中位數 430） | ✅ 完成 | 沒有重現：三批十次最大／最小 ≤ 1.18×，veth ≈ hostNetwork | 見下方 F2/F3 |
| F3 | E3 TCP_CRR／RR 的差異是否可重現 | ✅ 完成 | 同節點建立連線時，Pod 網路比 hostNetwork 慢約 35%，veth 和 netkit 一樣；其他項目差距在 ±7% 內 | 見下方 F2/F3 |
| F4 | E2 三種模式一起降速 | ✅ 完成（CPL0 與 ULM 兩批） | 同一台機器只把 Hyper-V 打開（ULM），三種模式就一起降速（loopback 約 18 倍，veth／netkit 約 5.3 倍）；兩批內 netkit 和 veth 都相當（+1.4%、+1.1%） | [CPL0](F4-e2-stream4096-cpl0-20261216T064839Z/README.md)、[ULM](F4-e2-stream4096-ulm-20261216T170800Z/README.md) |
| F5 | E5 正式／開發資料標示 | ✅ 完成（PR #13） | E5 是 B 的筆電在 CPL0 下的正式量測 | `results/final/e5` |
| F6 | e1000 上 host 模式 STREAM 比 netkit 慢 | ✅ 完成 | 每個封包的成本相同；netkit 經過 backlog 後，在 CPU0 上批次送出，中斷和 softirq 次數比較少 | [F6-e1000-stream-20261216](F6-e1000-stream-20261216/README.md) |
| — | E4 README「netkit backlog 1 次」的範圍 | ✅ 完成 | 已補註：Pod 內 `eth0` 仍會經過一次 backlog | `results/final/e4/README.md` |

## 共同條件

| 項目 | 值 |
| --- | --- |
| 主機 | B 的筆電：i7-13620H、23.7 GB RAM、Windows 11 Home；接 AC、電源模式「最佳效能」；K8s 量測期間關閉休眠（`hibernate-timeout-ac 0`） |
| 虛擬化 | Hyper-V／VBS 關閉。每次開機都從 `vmware.log` 確認兩台 VM 皆為 `Monitor Mode: CPL0`（見各資料夾的 `environment-host*.txt`） |
| VM | VM1（client／k3s server）、VM2（k3s agent），各 4 vCPU／4 GB，Ubuntu 24.04、`6.8.0-151-generic`；第一張網卡 e1000（NAT），TSO／GSO 關閉 |
| K8s | K3s v1.37.2+k3s1、Cilium 1.20.5（CLI v0.20.3），沿用 `configs/e3/values-{veth,netkit}-dual-node.yaml`：native routing、kube-proxy replacement，Hubble 開啟、Relay 停用 |
| 與 A 正式叢集的設定比對 | 把 A 提供的 `cilium config view`（[A-cilium-config-20261216](A-cilium-config-20261216/README.md)）和本批記錄的 `cilium-config` 逐項比對，veth、netkit 兩種模式的 163 個設定值**完全相同** |
| 紀錄 | 腳本使用 `set -euxo pipefail`，外層用 `script -q -f -T` 錄下完整終端機輸出，放在各資料夾的 `logs/` |

**解讀限制**：這是 B 的筆電上的獨立批次，CPU 與虛擬化模式都和 A 的量測機不同。因此和 A 的正式批只比較「趨勢是否一致」，**不直接比絕對數值**。結論以同一批內的相對差距為主。

---

## F2/F3：E3 netperf 在乾淨叢集重跑

### 做法
- 每個 Cilium 叢集都從快照 `k3s-no-cni` 重新安裝。
- 批次順序：**veth → netkit → veth（第二輪 5 次）**，用來檢查結果是否隨時間漂移。
- 同一批內，hostNetwork 和 Pod 網路逐次交錯，奇數次、偶數次的先後順序互換。
- 測試項目與 A 的正式批相同：
  - 跨節點：TCP_STREAM 1024 B、TCP_RR 64 B、TCP_CRR 64 B；
  - 同節點：TCP_RR、TCP_CRR。
  - 每次 10 秒，單連線；跨節點用 `-T 1,1` 綁 CPU，同節點用 `-T 1,2`。
  - TCP_CRR 每次結束後冷卻 65 秒。
- 腳本：`scripts/followup/f23_e3_netperf.sh`（叢集建置用 `scripts/followup/e3_cluster.sh`）。

| 批次 | 資料夾 | 時間（UTC） | 次數 |
| --- | --- | --- | --- |
| veth 第一輪 | [F23-e3-netperf-veth-20261216T083256Z](F23-e3-netperf-veth-20261216T083256Z/) | 08:33–09:38 | 10 |
| netkit | [F23-e3-netperf-netkit-20261216T141720Z](F23-e3-netperf-netkit-20261216T141720Z/) | 14:17–15:22 | 10 |
| veth 第二輪 | [F23-e3-netperf-veth2-20261216T153729Z](F23-e3-netperf-veth2-20261216T153729Z/) | 15:37–16:10 | 5 |

### 結果（中位數；括號內是和同一批 hostNetwork 的差距）

| 測試 | 指標 | veth 第一輪 | netkit | veth 第二輪 |
| --- | --- | ---: | ---: | ---: |
| 跨節點 TCP_STREAM | Mbit/s | 2184（+4.4%） | 2048（+0.3%） | 2201（+7.5%） |
| 跨節點 TCP_RR | 次/秒 | 2597（+2.7%） | 2586（+2.0%） | 2626（+6.0%） |
| 跨節點 TCP_CRR | 次/秒 | 634（−4.4%） | 638（−3.5%） | 613（−4.5%） |
| 同節點 TCP_RR | 次/秒 | 27366（+4.7%） | 27415（+4.8%） | 27491（+5.0%） |
| 同節點 TCP_CRR | 次/秒 | 8987（**−34.8%**） | 8963（**−34.9%**） | 9023（**−34.8%**） |
| 同節點 TCP_RR p99 延遲 | µs | 92.5 | 93.0 | 92.0 |
| 跨節點 TCP_RR CPU | % | 4.8 | 5.1 | 4.8 |

hostNetwork 在三批中的中位數：
- 跨節點 STREAM：2092／2043／2047 Mbit/s；
- 同節點 CRR：13792／13761／13844 次/秒。

三批之間的差距都在 2.5% 以內，代表主機狀態在補做期間是穩定的。

### 判讀
1. **F2：跨節點 STREAM 很穩定。**
   - 三批所有 Pod 網路組別，十次的最大／最小都 ≤ 1.18×。
   - A 正式批的 veth 是 430 Mbit/s，十次範圍到 2477，約 5.8 倍；在乾淨環境下這種現象沒有出現。
   - veth 和 hostNetwork 相當。
2. **netkit 和 veth 在所有項目都相當。**
   - 同節點 RR、CRR，以及跨節點 RR、CRR 的差距都在 1% 以內。
   - 跨節點 STREAM 方面，netkit 比 veth 第一輪低 6%。但 netkit 那批的 hostNetwork 也比較低，以各批 hostNetwork 為基準看，netkit 是 +0.3%，veth 是 +4.4% 和 +7.5%。這個差距不能解讀成 netkit 比較慢。
3. **F3：唯一明顯且可重現的差異是「同節點建立新連線」。**
   - Pod 網路比 hostNetwork 慢約 35%，veth 和 netkit 完全一樣，三批都重現。
   - 所以這個開銷來自 Cilium 對每條新連線的處理（例如連線追蹤與策略查詢），不是網路裝置的差別。
   - A 的正式批是 −70%（4094 對 1239），方向一致但幅度更大。
4. **A 正式批中 netkit 的優勢在這裡都沒有出現**：
   - 同節點 RR：A 是 +7%，這裡是 0%；
   - 同節點 RR 的 p99 延遲：A 是 −22%，這裡是 +0.5%；
   - 跨節點 RR 的 CPU：A 是 −40%，這裡是 +6%。
5. **只有重傳數不一樣。**
   - veth 的跨節點 STREAM 每次有 6–181 次本機重傳（兩輪皆然）；netkit 和 hostNetwork 幾乎是 0（只有一次 41）。
   - 但 veth 的吞吐量並沒有因此變低，原因尚未追查。

### 本項限制
- `cpu_pct` 是 VM1 整台機器在量測期間的 `/proc/stat` 使用率，不是單一行程的使用率。
- TCP_CRR 無法取得重傳數，CSV 中記為 `-1`。
- 為了不破壞共用 adapter 的解析，沒有使用 netperf `-v 2`，改為把重傳數等額外欄位寫進 `runs.log`。
- `environment.txt` 夾有 `set -x` 的追蹤行，這不影響內容。
- 每批之前都先做過 1 次短測，輸出到 `/tmp`，沒有保留。
- 大綱中的「第二組換成 vmxnet3」和「TSO 開著的 STREAM 對照」這次沒有做。

---

## F1：E3.5 同節點應用程式

詳見 [F1 README](F1-e3app-same-node-20261216/README.md)。

| 測試（次/秒，中位數） | veth-1 | veth 關 Hubble | netkit-1 | veth-2 | A 正式批 veth | A 正式批 netkit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| NGINX（wrk） | 111238 | 111080 | 111706 | 111365 | 4851 | 39115 |
| Redis SET | 164475 | 163132 | 165976 | 167650 | 5648 | 56370 |
| Redis GET | 167084 | 167786 | 167085 | 166667 | 5756 | 57192 |

- **veth 和 netkit 的差距 < 1.5%**，兩輪 veth 之間也 < 2%。A 正式批中 veth 慢 8–10 倍的情況沒有重現。
- **Hubble 不是原因**：關掉 Hubble 後，差距在 1% 以內。
- **Cilium 回報的丟包與量測無關**：每次約 18–84 筆，原因都是「Unsupported L2／L3 protocol」，屬於背景的非 IP 封包。
- **backlog 次數（bpftrace `net:netif_rx`，依裝置名稱統計）**：
  - veth：封包在 Pod 的主機端 `lxc*` 介面進入 backlog，三個介面合計約 1.397 億次；
  - netkit：主機端介面幾乎是 0，Pod 內的 `eth0` 共 1.394 億次（所有 Pod 的 `eth0` 同名，所以合在一起計數）。
  - 兩者幾乎相等，支持 [netkit backlog 的分析](../final/e4/README.md)：不掛自訂 BPF 時，每個封包仍經過一次 backlog，只是位置不同。

---

## F4：E2 共同降速（CPL0／ULM A/B 對照）

詳見 [CPL0 批](F4-e2-stream4096-cpl0-20261216T064839Z/README.md) 與 [ULM 批](F4-e2-stream4096-ulm-20261216T170800Z/README.md)。兩批在同一台筆電的同一個 VM、用同一支腳本執行，只差 Hyper-V 開或關。內容是 TCP_STREAM 4096 B，loopback、veth、netkit 交錯量測十輪。

| 批次 | loopback | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: |
| CPL0（Hyper-V 關） | 50937 | 9419 | 9553 | +1.4% | 1.06× |
| ULM（Hyper-V 開） | 2877 | 1779 | 1799 | +1.1% | 1.07× |
| ULM ÷ CPL0 | 1/17.7 | 1/5.3 | 1/5.3 | — | — |

- **只改虛擬化模式，就重現了「三種模式一起降速」。** 受影響最大的是不經過 veth／netkit 的 loopback，所以這是主機虛擬化層的效應，不是 datapath 的問題。
- 兩批的十次結果都很集中，netkit 和 veth 在兩種模式下都相當。
- ULM 的絕對數值在不同機器、不同時間差很多：A 的 12/9 和 12/10 兩批 loopback 是 10381 和 1121，本批是 2877。所以 ULM 下只能比較同一批內的相對關係。

## F6：e1000 上 host 模式 STREAM 較慢

詳見 [F6 README](F6-e1000-stream-20261216/README.md) 與 [analysis.md](F6-e1000-stream-20261216/analysis.md)。

- netkit 的吞吐比 host 模式高約 10%（2383–2405 對 2163–2194 Mbit/s）。
- 兩種模式下，`e1000_xmit_frame` 占 CPU 的比例都和送出的封包數成正比，所以每個封包的成本相同。
- host 模式的中斷比較多（97k 對 80k），NET_TX softirq 也比較多（41k 對 19k）。netkit 經過 backlog 後，轉送和送出集中在 CPU0 上批次執行。

## 其他觀察

- **錄製 E5 Demo 時看到的現象（尚未驗證）**：剛把模式切換成 netkit-bpf 就做第一次 backlog 計數，兩次錄製分別是 46、47 次（netkit 不掛 BPF 時是 25067、25908 次，紀錄見 [demo-logs/e5-bpf.log](../../demo-logs/e5-bpf.log)）；正式量測暖機後是 0。
  - 推測是第一次連線前的準備封包（例如 ARP、netperf 控制連線）走了一般網路堆疊。
  - 這不影響「netkit-bpf 跳過 backlog」的結論，因為 netkit 不掛 BPF 時同一個量測是約 2.5 萬次。

## 執行中的問題與處理

- **Cilium 更新後 API 位址被改掉。** 為了做「關掉 Hubble」的對照，執行了 `cilium upgrade --reuse-values --set hubble.enabled=false`。
  - 結果 CLI 把 `k8sServiceHost` 改成 `127.0.0.1`，VM2 的 Cilium agent 因此初始化失敗。
  - 那次 F1 在 rollout 等待逾時時中止，**還沒有開始量測**，紀錄保留為 `F1-…/logs/veth-hubble-off-failed1.*`。
  - 改為明確加上 `--set k8sServiceHost=192.168.5.131 --set k8sServicePort=6443` 重新更新後恢復正常，再重跑 veth-hubble-off。
  - 之後凡是更新 Cilium，都要明確指定 API 位址。
- **每次還原快照、重新開機後都重新確認環境**：Monitor Mode（CPL0，F4 ULM 批則確認為 ULM）、AC 電源與休眠設定，並記錄在 `environment-host*.txt`。

## 對簡報與影片的影響（給 E）

- 第 16／17 頁和影片中 E3 段落的「同節點 TCP_RR +7%、p99 −22%；跨節點 CPU −40%」，以及 E3.5 段落的「veth 慢 8–10 倍」，建議改成：
  - 「這些差異在 A 的量測機（Hyper-V 開啟）上觀察到；在關閉 Hyper-V 的乾淨環境重跑後沒有重現，veth 與 netkit 相當；可重現的差異是同節點建立新連線時 Pod 網路比 hostNetwork 慢約 35%，兩種裝置相同。」
- E5 的 netkit-bpf backlog：正式量測是 0；剛切換模式後的第一次量測會有幾十次。

## 未完成與後續

- 沒有做的選做項目：F2/F3 的 vmxnet3 組、TSO 開著的 STREAM 對照、F1 的 `hubble observe` 紀錄（改用 `cilium-dbg monitor --type drop`）。
