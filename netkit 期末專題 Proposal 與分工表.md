# netkit 期末專題 Proposal 與分工表

Nov 25, 2026 · @Echo

## 專題摘要

我們在 Windows 筆電上的 Ubuntu VM 裡重現 netkit 的效能結果，並用 eBPF 證明效能差異的來源，再延伸到「在虛擬機裡 netkit 是否仍然有效」。

- **專題題目**：Implementation and Performance Evaluation of Netkit for Container Networking
- **基礎論文**：Borkmann & Chaignon，*Netkit: Specializing Linux Packet Delivery for Container Networks*，eBPF '26 workshop（ACM SOSP）
- **目標**：高完整度、偏高難度，全部實驗在 Windows 筆電上完成，5 人平行進行，12/15 報告、12/24 繳交 Demo 影片與 Git。

**研究問題**

1. **重現**：netkit 相較於 veth，對 container 網路的吞吐量、延遲、CPU 使用率改善多少？能否接近 host 網路？
2. **解釋**：改善是否真的來自跳過 per-CPU backlog queue？（用 eBPF 統計 kernel 函式呼叫作證）
3. **延伸**：當 Kubernetes 節點本身是 VM（雲端常態），VM 虛擬網卡（e1000 vs vmxnet3）的成本是否蓋過 netkit 的好處？
4. **應用**：對 nginx、Redis 等真實服務，差距還剩多少？

## 論文背景

veth 讓封包每次跨 network namespace 都多排一次 per-CPU backlog queue；netkit 用 eBPF 直接導向封包，跳過這個佇列，讓 container 網路追上 host。

- **問題**：作者量到同主機上兩個 container 的吞吐量比同 namespace 的兩個 process 低約 31%，跨主機比兩台 host 直連低約 26%。
- **做法**：收包用 `bpf_redirect_peer` 從實體網卡直接送進 container namespace；發包時 netkit 在切換 namespace 後執行 BPF 程式並直接導向。peer 端 BPF 程式只能由 host 端管理，container 無法卸除。
- **結果**：Cilium 開啟 netkit 後，netperf TCP\_RR 與 TCP\_CRR 跟 host 網路相當；跨主機 TCP\_CRR 的 CPU 使用甚至更低（略過 conntrack）。
- **版本需求**：`bpf_redirect_peer` 需 Linux 5.10+，netkit 裝置需 6.7+；作者實驗用 Cilium v1.19.5，設定 `bpf.datapathMode=netkit`、`bpf.hostLegacyRouting=false`。

以上內容整理自作者部落格，論文全文在 ACM Digital Library；實驗細節與硬體規格請對照組員手上的論文原文。

## 實驗設計

五組實驗共用同一個 Ubuntu VM 範本與同一個數據格式，彼此不互相等待，可以平行進行。

**環境（全組統一）**

- Windows 上裝 VMware Workstation Pro（已免費），建立 Ubuntu 24.04 VM（kernel 6.8，高於 netkit 需要的 6.7）。
- 單 VM：4 vCPU、8GB RAM、40GB 磁碟。跨節點實驗需要兩台 VM（各 4GB），主機至少 16GB RAM。
- 不需要巢狀虛擬化、GPU 或實體 Linux 機。
- **正式數據只在一台「量測機」上跑**（組內規格最好的筆電），插電、電源模式設「最佳效能」、關掉背景程式；其他人的電腦用來開發與除錯。
- 每項測試重複 10 次，報中位數與 p99，結果存成統一格式的 CSV。

**五組實驗**

| 編號 | 實驗 | 比較對象 | 量測指標 | 對應研究問題 |
| --- | --- | --- | --- | --- |
| E1 | 環境與自動化 | — | 一鍵安裝腳本、共用 VM 範本、CSV 格式、繪圖程式 | 全部 |
| E2 | 不用 Kubernetes 的基礎實驗 | loopback、veth、netkit（兩個 `ip netns`） | TCP\_STREAM 吞吐、TCP\_RR／TCP\_CRR 延遲、CPU %；封包大小與連線數變化 | 1 |
| E3 | Kubernetes 加 Cilium | hostNetwork Pod、Cilium veth、Cilium netkit；同節點與跨節點 | 同 E2，加上 nginx（wrk）與 Redis（redis-benchmark） | 1、4 |
| E4 | eBPF 觀測 | E2、E3 的各模式 | `enqueue_to_backlog`、`process_backlog` 呼叫次數；封包延遲直方圖；CPU 火焰圖 | 2 |
| E5 | VM 網卡延伸 | 兩台 VM 間用 e1000 vs vmxnet3，各搭 veth 與 netkit | 跨節點吞吐與延遲、每種組合的改善幅度 | 3 |

&#91;embedded content: 實驗架構 · 五組實驗在兩台 VM 裡的位置\]

E2 與 E3 產生流量，E4 在同一個 kernel 裡觀測它們；E5 比較兩台 VM 之間的虛擬網卡。

## 從論文延伸出去的地方

論文在實體機上證明「netkit 讓 container 網路追上 host」；我們的主軸是追問「**當 Kubernetes 節點本身是 VM（雲端的常態），netkit 還有效嗎？為什麼？**」。這把論文的 container 網路問題接回本課的 I/O 與網路虛擬化。

| 論文做了什麼 | 沒有深挖的地方 | 我們怎麼延伸 | 實驗 |
| --- | --- | --- | --- |
| 在實體主機上量測 container 與 host 網路 | 節點是 VM 時，虛擬網卡的 VM exit 成本是否蓋過 netkit 省下的時間 | 在兩台 VM 間比較 e1000 與 vmxnet3，各搭 veth 與 netkit，算出 netkit 的改善幅度在不同網卡下如何變化 | E5（主要創新） |
| 用效能數字說明「跳過 backlog queue」帶來改善 | 沒有直接展示 kernel 內部的證據 | 用 bpftrace 計算 backlog 函式呼叫次數與封包延遲分佈，從「相關」推進到「因果」 | E4 |
| 結果來自開啟 netkit 的 Cilium | Cilium 另外還有 eBPF host routing、略過 conntrack 等優化，各自貢獻多少不清楚 | 用純 netns 加 netkit 的最小實驗，對照 Cilium 的 veth 與 netkit 模式，拆出 netkit 本身的貢獻（ablation） | E2 對照 E3 |
| 以 netperf TCP\_RR／TCP\_CRR 等 microbenchmark 為主 | 對實際服務、不同封包大小與連線數的影響 | 掃描封包大小與連線數，並加測 nginx 與 Redis，找出改善最大與消失的工作負載 | E2、E3 |

這個對照表依據作者部落格對論文範圍的描述；請拿論文原文的實驗章節再確認一次，若論文已經做過其中一項，就把那項改成「重現」而非「延伸」。

## 難度在哪裡

難度不在「跑一個工具」，而在四個層面都要自己處理 kernel 與系統整合。

1. **Kernel 資料路徑**：要看懂封包在 veth、netkit、per-CPU backlog queue、softirq 之間怎麼走；netkit 需要 BPF 程式決定轉送，可能要自己用 C 寫並用 bpftool 掛上，不是現成指令。
2. **六層系統整合**：Windows → VMware → Ubuntu → k3s → Cilium（取代 kube-proxy 的 eBPF 資料路徑）→ Pod，任一層設定錯 netkit 模式就開不起來；另外還要架雙節點、切換 VM 網卡。
3. **eBPF 觀測**：目標 kernel 函式可能被 inline 而無法掛 kprobe，要另找 tracepoint；計算延遲要配對封包的進出時間戳；追蹤本身有 overhead，必須和效能量測分開跑。
4. **虛擬化環境的量測方法論**：VM 裡的數字雜訊大，要設計重複次數、中位數與 p99、固定量測機與自動化流程，才能分辨「真的差異」與「雜訊」；這也是 E5 成立的前提。

## 分工表

每人約 25 到 28 小時，分散在三週。五個人都負責一塊實作、做自己那部分的投影片、上台報告、錄自己的 Demo 片段；E 另外負責統整，但也分擔應用層實驗，減輕 C 的負擔。

**成員對照**

| 代號 | 角色 | 姓名 |
| --- | --- | --- |
| A | 環境與 Git | 粘詠程 |
| B | 基礎實驗與網卡延伸 | 李采紜 |
| C | Kubernetes | 傅康睿 |
| D | eBPF 分析 | 甘宸熏 |
| E | 應用實驗與統整 | 邱培佑 |

**實作分工**

| 成員／角色 | 任務 | 預估時間 | 完成日 | 交付成果 → 交給誰 |
| --- | --- | --- | --- | --- |
| A 環境與 Git | E1-1 建 VM 範本與 `install.sh`（netperf、iperf3、bpftrace、wrk、k3s 前置） | 6 小時 | 11/28 | 安裝腳本、VM 設定說明（或匯出的 OVA）→ 全員 |
| A | E1-2 Git repo 結構、`AI_USAGE.md` 範本 | 2 小時 | 11/28 | repo 連結與資料夾規則 → 全員 |
| A | E1-3 共用量測框架：`run_bench.sh`（重複 10 次、輸出 CSV）與 `plot.py` | 5 小時 | 11/30 | CSV 欄位定義、腳本、範例圖 → B、C、D、E |
| A | E1-4 在量測機上統一跑正式數據（B、C、D、E 的腳本） | 6 小時 | 12/9 | `results/final/*.csv` 與全部圖表 → E |
| A | E1-5 Git 整理：README、重現步驟、結果說明 | 5 小時 | 12/22 | 可繳交的 Git 連結 → 繳交 |
| B 基礎實驗與網卡延伸 | E2-1 netns 拓撲腳本：loopback、veth、netkit（必要時寫最小 BPF 轉送程式） | 6 小時 | 12/1 | `setup_netns.sh`、三種模式能互通的截圖 → D |
| B | E2-2 測試矩陣：3 種模式 × STREAM／RR／CRR × 封包 64B 到 64KB × 連線數 1／4／8 | 6 小時 | 12/5 | `results/e2/*.csv`、初步 3 張圖 → A、E |
| B | E5-1 兩台 VM 間實驗：e1000 vs vmxnet3，各搭 veth 與 netkit | 7 小時 | 12/8 | `results/e5/*.csv`、「各組合改善幅度」圖 → A、E |
| C Kubernetes | E3-1 k3s 單節點加 Cilium（關閉 flannel、取代 kube-proxy），veth 模式跑通 | 8 小時 | 12/2 | 安裝腳本、`values-veth.yaml` → D、E |
| C | E3-2 切換 netkit 模式，用 `ip -d link` 確認 Pod 網卡為 netkit | 4 小時 | 12/3 | `values-netkit.yaml`、確認截圖 → D、E |
| C | E3-3 加入第二台 VM 組成雙節點叢集 | 5 小時 | 12/6 | 雙節點設定步驟 → B（E5 可共用） |
| C | E3-4 Pod 對 Pod netperf、hostNetwork 基準，同節點與跨節點 | 4 小時 | 12/7 | `results/e3/*.csv`、測試 Pod 的 YAML → A、E |
| D eBPF 分析 | E4-1 `backlog_count.bt`：統計 `enqueue_to_backlog`、`process_backlog` 呼叫次數，先在 B 的 netns 上驗證 | 6 小時 | 12/3 | 腳本與第一份計數結果 → B、C |
| D | E4-2 封包延遲直方圖腳本與 perf CPU 火焰圖 | 8 小時 | 12/7 | `latency_hist.bt`、火焰圖產生步驟 → A |
| D | E4-3 對 E2、E3 每種模式各跑一次正式追蹤 | 5 小時 | 12/8 | `results/e4/`：計數長條圖、延遲圖、火焰圖 SVG → E |
| E 應用實驗與統整 | 論文精讀，整理背景與動機素材 | 4 小時 | 11/30 | 一頁論文重點筆記 → 全員 |
| E | E3-5 應用層實驗：在 C 的叢集上跑 nginx（wrk）與 Redis（redis-benchmark），veth vs netkit | 6 小時 | 12/8 | `results/e3-app/*.csv`、測試 YAML → A |
| E | 跨實驗比較：把 E2、E3、E5 的改善幅度放在同一張總結圖 | 4 小時 | 12/10 | 總結圖與三句主要發現 → 全員 |
| E | 投影片模板與故事線；12/12 整合各人頁面 | 7 小時 | 11/30、至 12/12 | 模板 → 全員；完整初稿 → 全員排練 |
| E | 彙整全員 AI 使用紀錄 | 2 小時 | 12/12 | AI 使用說明投影片、`AI_USAGE.md` → A |
| E | 合併各人 Demo 片段、加字幕與轉場 | 4 小時 | 12/22 | Demo 影片 → 繳交 |

**報告與影片分工**（以 15 分鐘報告估算，依老師規定的時間等比調整）

| 成員 | 投影片內容 | 上台時間 | Demo 影片片段 | 預估時間 |
| --- | --- | --- | --- | --- |
| E | 開場：動機、netkit 原理、課程關聯（3 頁）；結尾：總結與 AI 使用（2 頁） | 2.5 分鐘＋1.5 分鐘 | 0:00–0:40 問題與原理；4:20–5:00 結論；負責剪輯 | 6 小時 |
| A | 環境與方法論：架構圖、量測流程、可重現性（2 頁） | 2 分鐘 | 0:40–1:10 一鍵安裝與自動量測 | 4 小時 |
| B | E2 基礎實驗與 E5 VM 網卡延伸（3 頁） | 3 分鐘 | 1:10–2:10 netns 切換與 VM 網卡對照 | 6 小時 |
| C | E3 Kubernetes 加 Cilium 結果（2–3 頁） | 2.5 分鐘 | 2:10–3:10 Cilium 從 veth 切到 netkit | 5 小時 |
| D | E4 eBPF 證據（2–3 頁） | 2.5 分鐘 | 3:10–4:20 兩種模式的即時計數並排 | 6 小時 |

共同規則：各人的投影片用 E 的模板，12/11 前交給 E；Demo 片段用 OBS 錄螢幕加旁白，12/19 前交給 E；12/13 與 12/14 全員排練兩次；每人隨時在 `AI_USAGE.md` 記下自己用 AI 做了什麼、採用或修正了什麼。

## 時程

三個階段：11/28 前環境完成、四組實驗平行到 12/9 數據凍結、之後只做報告與影片。每週日晚上組會 30 分鐘，對照分工表交接成果。

&#91;embedded content: 專題時程 · 11/25 至 12/24\]

12/3 是最關鍵的檢查點：若 Cilium 的 netkit 模式沒跑通，當天就啟動備案。

## 交付物與評分對應

三項繳交物各有負責人，每個評分項目都對應到具體的內容。

| 繳交物 | 期限 | 負責人 | 內容 |
| --- | --- | --- | --- |
| (a) 報告投影片 | 12/15 報告前 | 全員各做自己的頁面，E 整合並上傳 | 動機 → 原理 → 方法 → E2–E5 結果 → eBPF 證據 → 結論 → AI 使用說明 |
| (b) Demo 影片（5 分鐘內） | 12/24（內部目標 12/22） | 全員各錄自己的片段，E 剪輯 | 五個片段加開場與結論 |
| (c) Git 連結 | 12/24（內部目標 12/22） | A（全員提交各自腳本與數據） | 腳本、設定檔、原始數據、圖表、README、`AI_USAGE.md` |

**Demo 影片腳本（約 5 分鐘）**

1. 0:00–0:40 問題與原理：veth 路徑與 backlog queue（E）
2. 0:40–1:10 一鍵建置環境與自動量測流程（A）
3. 1:10–2:10 netns 實驗：同一組 netperf 分別跑 veth 與 netkit，再展示 VM 網卡對照（B）
4. 2:10–3:10 Kubernetes：Cilium 從 veth 切到 netkit，`ip -d link` 確認後重跑測試（C）
5. 3:10–4:20 eBPF：兩種模式並排，backlog 計數即時對比（D）
6. 4:20–5:00 總結圖與結論（E）

**評分對應**

| 評分項目 | 我們怎麼拿分 |
| --- | --- |
| 報告：清晰度 | 每個實驗一個問題、一張圖、一句結論；用統一配色的圖表 |
| 報告：時間 | 12/13–14 至少排練兩次，E 計時 |
| 報告：動機 | 從雲端服務「container 網路比 host 慢」切入，連到課程的 network virtualization 與 Container 單元 |
| 報告：創意 | 不只重現：eBPF 證據（E4）與「VM 裡的 netkit」延伸（E5） |
| 實作：完整性 | E1–E5 全部可由 Git 腳本重現，原始 CSV 一併上傳 |
| 實作：難度 | Kubernetes 加 Cilium、自寫 BPF／bpftrace、雙節點與網卡對照 |
| 實作：說明 | README 寫清楚環境、步驟與已知限制（VM 內數字與論文不同） |
| 實作：AI 使用 | `AI_USAGE.md`：每筆記錄工具、用途、提示詞摘要、AI 給的答案哪裡錯、我們怎麼驗證；投影片用一頁總結 |

## 風險與備案

最大的風險在 E3（Cilium 的 netkit 模式），所以 12/3 設一個檢查點，失敗就立刻啟動備案。

| 風險 | 檢查點 | 備案 |
| --- | --- | --- |
| Cilium 在 k3s 裡開不了 netkit 模式 | 12/3 | 改用 kubeadm 或 kind；仍不行就以 E2 為主結果，E3 只做 veth 與 hostNetwork，C 轉去支援 E5 |
| netkit 不掛 BPF 程式無法轉送 | 12/1 | B 與 D 一起寫最小的 BPF 轉送程式（反而提高難度） |
| bpftrace 找不到指定的 kernel 函式（被 inline） | 12/3 | 改掛 `net:netif_rx`、`net:netif_receive_skb` 等 tracepoint |
| VM 內數字與論文差很多 | 12/9 | 報告以「相對改善幅度」為主，並把差異本身當成 E5 的發現 |
| 筆電記憶體不夠開兩台 VM | 11/28 | 雙節點實驗只在 16GB 以上的量測機上跑 |
| 進度落後 | 每週日組會 | 12/9 數據凍結，之後不再加實驗，只整理與報告 |

## 參考資源

| 資源 | 用途 |
| --- | --- |
| [作者部落格：netkit 論文介紹](https://pchaigno.github.io/ebpf/2026/09/22/netkit-paper.html) | 論文重點與 Cilium 設定 |
| [Cilium Tuning Guide](https://docs.cilium.io/en/stable/operations/performance/tuning/) | 開啟 netkit 模式（C） |
| [Cilium CNI Performance Benchmark](https://docs.cilium.io/en/latest/operations/performance/benchmark/) | 測試方法參考（A、C） |
| [netperf](https://github.com/HewlettPackard/netperf) | 主要量測工具（B、C） |
| [super\_netperf](https://raw.githubusercontent.com/borkmann/netperf_scripts/master/super_netperf) | 多連線測試（B） |
| [cilium/kubenetbench](https://github.com/cilium/kubenetbench) | Kubernetes 內自動測試（C） |
| [cilium/cilium-perf-networking](https://github.com/cilium/cilium-perf-networking) | 官方測試流程參考（A、C） |
| [FOSDEM 2025：An Introduction to netkit](https://fosdem.org/2025/events/attachments/fosdem-2025-4045-an-introduction-to-netkit-the-bpf-programmable-network-device/slides/237196/An_Introd_TgFgOaU.pdf) | 原理與圖示（E） |
| [LSF/MM/BPF 2025：Borkmann netkit 報告](https://bpfconf.ebpf.io/bpfconf2025/bpfconf2025_material/lsfmmbpf_2025_netkit_borkmann.pdf) | 技術細節（B、D） |
| [All Systems Go 2025：Container Networking With Netkit（影片）](https://app.media.ccc.de/v/all-systems-go-2025-327-container-networking-with-netkit-the-bpf-programmable-network-device) | 理解原理的演講（全員） |
| [Isovalent：Cilium netkit 部落格](https://isovalent.com/blog/post/cilium-netkit-a-new-container-networking-paradigm-for-the-ai-era/) | 業界背景，動機投影片可用（E） |
| [The New Stack：ByteDance 用 netkit 串接百萬 container](https://thenewstack.io/bytedance-to-network-a-million-containers-with-netkit/) | 業界實例，動機投影片可用（E） |
| [bpftrace](https://github.com/bpftrace/bpftrace) | eBPF 追蹤工具（D） |
| Linux kernel `drivers/net/netkit.c` | netkit 原始碼（B、D） |

後三個業界連結只看過搜尋摘要，引用內容前請先打開確認。
