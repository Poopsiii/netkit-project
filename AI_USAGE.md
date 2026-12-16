# AI 使用紀錄

每位成員在使用 AI 後新增一列，記錄實際採用的內容、修正與驗證。驗證尚未完成時，填寫待確認的項目。

填寫時請寫明 AI 工具、提示詞摘要、實際採用的內容與人工修正。驗證欄記下命令或實作檢查和實際結果。若 AI 建議有誤，記下錯誤及修正方式。請省略密碼、金鑰及其他憑證。

| 日期 | 成員／任務 | AI 工具 | 提示詞摘要 | 採用內容與修正 | 驗證方法與結果 |
| --- | --- | --- | --- | --- | --- |
| 2026-11-26 | A／E1-1 | OpenAI Codex | 讀完整份 Proposal，檢查 Windows 與 VMware，建立 Ubuntu 共用環境與安裝腳本 | 採用唯讀 VM 盤點、安裝腳本與操作紀錄。查到上游 `wrk --version` 仍會檢查 URL，將版本檢查改成 `dpkg-query -W wrk`。 | 以 `vmrun list` 與 VMX 查核現有 VM，對照 Ubuntu 套件庫及 iproute2 上游來源。目標 VM 的安裝與 netkit 裝置驗證待完成。 |
| 2026-11-26 | A／E1-1 | OpenAI Codex | 建立一台獨立的專題 VM | 在空間充足的 D 槽建立 VM，沿用已下載的 Ubuntu Desktop ISO。 | 核對 ISO 的官方 SHA-256、檢查磁碟建立結果，並以 `vmrun list` 確認新 VM 運行中。Ubuntu 安裝待完成。 |
| 2026-11-26 | A／E1-1 | OpenAI Codex | 協助操作專題 VM 並傳送安裝腳本 | 剪貼簿貼不上後改用 SSH。首次公鑰無法讀取，改由發起 SSH 的 Windows 帳號建立金鑰。 | 公鑰登入成功，核對 VM 的核心與可用的 6.8 套件。SCP 傳送後核對兩端 SHA-256，並在 VM 執行 Bash 語法檢查。 |
| 2026-11-26 | A／E1-1 | OpenAI Codex | 在目標 VM 安裝、排錯與驗證 netkit | 以 6.8 對齊 Proposal。首次腳本建置整套 iproute2，在 `tc` 因缺少 `bison` 失敗，改為只建置 `lib ip`。 | 透過 VM 的安裝紀錄確認重試成功、工具版本與 netkit 裝置類型，並檢查生成的 GRUB 預設核心項目。 |
| 2026-11-26 | A／E1-2 | OpenAI Codex | 建立 Git repository、目錄規則及 AI 使用紀錄範本，推送到成員 A 指定的 GitHub 遠端 | 採用依實驗編號分類的目錄、LF 換行規則和虛擬機／憑證忽略清單。針對 Git 目錄所有權檢查，在個別命令指定可信任路徑。 | 檢查暫存內容與檔案權限，用 `git ls-remote` 核對 GitHub 的 `main`。 |
| 2026-11-26 | A／E1-3 | OpenAI Codex | 實作十次共用量測、CSV 格式、繪圖工具與範例圖 | 採用每指標一列與固定單位。把十次重複的 p99 與單次量測的請求延遲 p99 分開定義。檢視範例圖後修正座標標題。 | 在 VMware Ubuntu 24.04 目標 VM 實際執行十次 iperf3 loopback，保存原始 CSV 與圖。另檢查失敗命令與不完整批次。 |
| 2026-12-02 | B／E2-1 | Claude Code | 依 Proposal 與 A 的框架規劃 B 的工作，撰寫 netns 拓撲、netperf 轉接器與矩陣腳本，查 Linux 6.8 netkit 原始碼 | 採用 setup_netns.sh 三種模式；依原始碼確認未掛 BPF 的 netkit 仍走 __netif_rx，且 netkit 程式不能用 bpf_redirect_peer，因此 E2 的 netkit 不掛 BPF、backlog 差異改在 E5 驗證 | 在專題 VM 實測：兩種模式 ping 3/3、netperf 互通；bpftrace 計數 tracepoint:net:netif_rx，veth 與 netkit 每個裝置計數相同（約 12.4–12.7 萬／4 秒），推論成立 |
| 2026-12-02 | B／E2-2 | Claude Code | 修正 netperf 轉接器、排除 loopback 模式錯誤、撰寫 E2 報告腳本並判讀結果 | RR／CRR 移除 -f m（原本回報成位元率），加入單位檢查；netperf 失敗時先印出錯誤；loopback netns 加 dummy IPv4，因 netperf 以 AI_ADDRCONFIG 解析 127.0.0.1；矩陣單組失敗時記錄並繼續；新增 report.py 產生中位數表與折線圖 | 在專題 VM 實測：修正後 RR 單位為 Trans/s、約 3.2 萬 ops/s；STREAM 約 23 Gbit/s 與手動量測一致；完整矩陣 72 批全部成功；report.py 先以假資料測試，再以真實資料產生 summary.md 與 3 張圖 |
| 2026-12-03 | C／E3-1 | ChatGPT | 部署單節點 K3s 與 Cilium veth | 停用 Flannel、內建 Network Policy 與 kube-proxy，使用 Cilium native routing | 確認 Node Ready、datapath-mode 為 veth，Connectivity Test 共 79 項成功 |
| 2026-12-03 | C／E3-2 | ChatGPT | 建立獨立的 Cilium netkit 環境 | 從乾淨 Snapshot 重新部署，維持 K3s、Cilium 與 Kernel 版本一致 | 確認 Device Mode: netkit，Connectivity Test 共 79 項成功；BPF Host Routing 尚待確認 |
| 2026-12-03 | C／E3-1、E3-2 | ChatGPT | 整理可重現的安裝腳本與 Cilium values YAML | 固定版本、分離兩種 datapath 設定並加入基本安裝防護 | Bash 語法與靜態內容檢查通過；完整自動化部署尚待驗證 |
| 2026-12-03 | C／E3 交接 | ChatGPT | 整理 Git 交付文件與規劃雙節點環境 | 採用獨立工作分支及 Full Clone 策略；修正 AI 提供的 PowerShell 多行字串複製問題 | 確認 13 份備份檔案匯入及 README 成功建立；雙節點建置尚待執行 |
| 2026-12-04 | B／E5-1 | Claude Code | 建立跨 VM 拓撲與量測腳本、排除結果不穩定、產生 E5 對照圖並判讀 | 新增 setup_e5.sh／run_e5.sh／plot_e5.py；依實測加入四項條件：關 Hyper-V、e1000 關 TSO／GSO、vmxnet3 RSS 導到單一佇列、netperf -T 1,1；更正 AI 先前「vmxnet3 namespace 讓 RR 少 7–10%」與「e1000 host 偏低是 GSO」兩個錯誤推論 | 兩台 VM 實測 6 組資料夾各 10 次；最終兩組十次最大／最小皆在 1.27 倍以內；e1000 開回 GSO 對照確認推論錯誤；圖檔目視檢查無標籤重疊 |
| 2026-12-04～06 | C／E3-3 | ChatGPT | 協助雙節點 K3s 與 Cilium veth/netkit 建置 | 採用雙節點環境、清除舊工作負載後切換 datapath，並保留成對 Snapshot | 雙節點 ICMP、HTTP、Native Routing 與 Kernel netkit L3 裝置驗證通過 |
| 2026-12-06 | C／E3-3 | ChatGPT | 排查 Cilium 初始化及 Operator 調度錯誤 | 修正 API Server 位址、解除 Cordon，並以實際 Helm Release 取代 dry-run 設定證據 | 雙節點 Cilium、Operator 與系統服務恢復正常 |
| 2026-12-06 | C／E3-3 | ChatGPT | 整理建置文件、驗證腳本及實驗證據 | 區分功能驗證與正式效能量測，保留原始證據並使用獨立 Git 分支 | 手動功能驗證通過；自動驗證腳本僅完成語法檢查，正式 Benchmark 尚待 E3-4 |
| 2026-12-03 | D／E4-1、E4-2 | OpenAI Codex | 協助撰寫 backlog 計數、hook 間隔直方圖與 perf 火焰圖流程 | 使用 netif_rx 作為 backlog 路徑指標；腳本依 E2 介面篩選。hook 間隔尚未完整驗證，不當成純排隊延遲 | 在個人 Ubuntu VM 分別執行 veth、netkit，保存計數、直方圖與火焰圖；屬開發驗證，非正式比較 |
| 2026-12-05～12-07 | B／E5 第二階段 | Claude Code | 撰寫 netkit／veth 的 BPF 直接轉送程式與 libbpf 載入程式、backlog 計數腳本，更新報告與畫圖腳本並判讀結果 | 新增 e5_redirect.bpf.c（網卡 tcx ingress redirect_peer、netkit peer 與 veth host 端 redirect_neigh）、e5_bpf.c、backlog_e5.bt（改寫自 D 的 E4 腳本）；setup_e5.sh 新增 veth-bpf／netkit-bpf；report.py 新增對照欄；兩次 Bash heredoc 跳脫字元錯誤由 AI 自行發現並修正 | 兩台 VM 實測：ping 與封包計數確認流量走 BPF；backlog 計數 netkit 26072 → netkit-bpf 46；e1000、vmxnet3 五種模式各 10 次；report.py 以舊資料比對輸出表格不變；圖檔以假資料與真實資料目視檢查 |
| 2026-12-07 | D／E4 結果整理 | OpenAI Codex | 協助解析 E2 原始輸出、繪圖及撰寫結果說明 | 去除重複列印，按交易數正規化 backlog；直方圖轉為百分比並註明量測限制。修正 AI 初稿多餘程式碼 | VM 執行繪圖成功；veth/netkit 每筆交易事件數為 4.0009/4.0003，已目視確認兩張圖正常 |
| 2026-12-07 | C／E3-4 | ChatGPT | 協助 netperf Pod 範本、部署腳本及 adapter 設計 | 固定工具版本與映像 digest、加入 SHA-256 驗證、使用非 root Pod、統一輸出 metric,value | 在開發 VM 執行 netperf smoke test，確認共用 runner 可產生 CSV |
| 2026-12-07 | C／E3-4 | ChatGPT | 協助測試矩陣及 CSV 驗收 | 區分 hostNetwork、veth、netkit 與同節點、跨節點拓撲；修正 AI 提供的終端機及工作目錄錯誤 | 實際確認 hostNetwork 與 netkit 共 12 份 CSV、400 筆量測紀錄，欄位及抽樣數值符合規格 |
| 2026-12-07 | C／E3-4 | ChatGPT | 協助文件整理、Git 交付及量測限制說明 | 保留共用 runner，區分開發測試與正式量測，註明 CPU 統計範圍與單連線限制 | 確認測試工具 commit 842f550 已 push 至獨立分支，文件與 PR 另行交付 |
| 2026-12-09 | A／E1-4 | OpenAI Codex | 在指定量測機的 VM 驗證 E2 執行流程 | 因先前暫存金鑰已不存在，經成員 A 授權新公鑰恢復 SSH。短測只停止本次啟動的 netserver，保留原本的服務 | 目標 VM 三種拓撲各十次 TCP_STREAM 短測成功，三份 CSV 與圖已生成。唯讀查到 VMware Monitor Mode 為 ULM |
| 2026-12-09 | A／E1-4 | OpenAI Codex | 啟動並監看 E2 正式量測 | 在 ULM 環境以獨立 PID 命名空間執行組員腳本，避免清理程序影響 VM 原有 netserver | 在目標 VM 驗收 72 份 CSV、每組十次，無失敗，生成三張圖。傳回本機後核對 77 份檔案的 SHA-256 |
| 2026-12-09 | A／E1-4 E3 | OpenAI Codex | 在指定量測機部署並驗證 E3 單節點流程 | 使用 C 的固定版本與 Pod／netperf 腳本。保留安裝 Cilium 前的基準快照，分開部署不同模式 | 核對 Cilium 模式與 netkit 測試 Pod 的核心裝置。veth、hostNetwork、netkit 各完成十次同節點短測，CSV 與 VM 原檔雜湊一致 |
| 2026-12-10 | A／E1-4 E3 | OpenAI Codex | 在指定量測機執行 E3 正式矩陣、驗收並補跑高波動組別 | 排除與 Windows 待機重疊的批次，對 TCP_CRR 加入 65 秒間隔。保留三種跨節點 TCP_STREAM 的原始與補跑資料，標記吞吐排名的限制 | 在 VM 驗證 18 組各十次並生成 20 張圖。補跑三組各十次，未遇新待機但仍有明顯波動 |
| 2026-12-10 | A／E1-4 E2 | OpenAI Codex | 補跑受待機影響的 E2 veth TCP_STREAM 單組 | 還原 E2 單 VM 快照，只停止本輪暫用 netserver，保留兩批分開比較 | 十次完整、雜湊一致、無新待機；補跑吞吐中位數與原批差異大，未替換或發布原批 |
| 2026-12-10 | A／E1-4 E2 | OpenAI Codex | 用三模式對照確認補跑降速範圍 | 沿用原始批的 netserver 啟動方式與工作負載，在同一時段跑三種模式 | 三組各十次、檔案雜湊一致、無待機。三種模式都比原始批慢，原因待查 |
| 2026-12-10 | A／E1-4 E2 | OpenAI Codex | 依 A 決定發布 E2 原始批與交接事項 | 為摘要及圖表加入指定排除項目，只排除與待機重疊的 veth 第 1 次，另存補跑與對照 | 在目標 VM 驗證有效樣本為 9 次，重建摘要及三張圖，核對 72 份原始 CSV 的 SHA-256 |
| 2026-12-10 | A／E1-4 E4 | OpenAI Codex | 準備並檢查正式追蹤前的短測 | A 在 VM 終端機授權 sudo；以獨立 PID 命名空間執行 D 的腳本並補裝 FlameGraph | 在目標 VM 確認 veth、netkit 皆產出指定介面計數、hook 間隔分布與 SVG，測試拓撲已清理 |
| 2026-12-10 | A／E1-4 E4 | OpenAI Codex | 準備 E2 正式追蹤並驗收 | A 在 VM 終端機啟動，保存腳本版本、原始輸出與執行時間 | 兩種模式取得計數、直方圖和火焰圖；核對該時段無 Windows 待機事件，26 份檔案雜湊一致 |
| 2026-12-10 | A／E1-4 E4 | OpenAI Codex | 準備並驗收 E3 veth 追蹤 | 在成對快照上重用 E3 測試 Pod 與 netperf；用 Pod 介面索引核對主機介面，分開執行計數與 perf | 同節點、跨節點均產出追蹤和火焰圖，31 份原始輸出雜湊一致 |
| 2026-12-11 | A／E1-4 E4 | OpenAI Codex | 驗收 E3 netkit 和 hostNetwork，整理結果 | 核對節點核心版本，對齊後只補跑 netkit 跨節點；在主 VM 檢查 hostNetwork 路由 | 核對 netkit 原批、補跑及 hostNetwork 檔案雜湊和待機紀錄，保留原始資料和環境差異 |
| 2026-12-11 | A／E1-4 E3.5 | OpenAI Codex | 依 PR #12 在統一量測機跑應用層測試 | 補上 CSV 工具、修正服務路徑、恢復 Agent；保留原參數重試兩種模式的跨節點 | 同節點各完成 30 次；兩種跨節點均重現第一輪 NGINX 逾時，原始紀錄另存 |
| 2026-12-11 | A／E1-4 E3.5 | OpenAI Codex | 診斷跨節點逾時，補跑並驗收 | 對齊兩台核心，改用持續 SSH 連線。兩種模式均以 25 連線補跑跨節點 | 兩個補跑批次各 30 次、45 檔雜湊相符。連同同節點共 120 次，記錄兩種拓撲的負載差異 |
| 2026-12-11 | B／E5 正式量測 | Claude Code | 確認量測環境（Monitor Mode、電源設定）、撰寫正式量測與環境紀錄腳本、整理正式結果 | 新增 formal_mode.sh、record_env.sh；AI 發現開機後第一次設定時 vmxnet3 的 RSS 未生效，修正 setup_e5.sh 為先啟用網卡再設定並加入檢查；AI 暫時調整 Windows 電源設定（接電源時不休眠、最佳效能），量測後還原；更正 e5-log 的 VM 記憶體 | 由 vmware.log 確認兩台 VM 皆為 CPL0；量測結束時兩台 RSS 對照表皆為全 0；Windows 系統紀錄確認量測期間無睡眠事件；摘要表與圖由原始 CSV 重建並目視檢查 |
| 2026-12-11 | A／E1-4 E5 | OpenAI Codex | 檢查正式量測前的主機與 VM 條件 | 唯讀核對 VMware 日誌和網卡，在兩台 Ubuntu 編譯同版 E5 工具 | 兩台編譯成功。現有主機為 ULM 且尚缺實驗網卡，正式量測未啟動 |
| 2026-12-11 | A／E1-5 | OpenAI Codex | 完成 Git 繳交文件 | 整合 E5 前置紀錄，補 E4 與 E3.5 重現步驟 | 核對五項結果入口與本機相對連結，保留原始量測檔 |
| 2026-12-16 | B／補做 F4、F6、E4 補註 | Claude Code | 撰寫 F4 交錯量測、F6 雙 VM perf 火焰圖與計數腳本及分析程式，整理結果說明；在 E4 README 補註 netkit 的 backlog 範圍 | 新增 f4_e2_interleave.sh、f6_e1000_stream.sh、f6_analyze.py；AI 初版分析把 softirq 中的 idle 堆疊誤判為閒置，改為以 `pv_native_safe_halt` 結尾才算閒置；F6 摘要中前一次嘗試的 3 筆數據經比對 log 後排除並註明 | 由 vmware.log 確認 CPL0；F4 三模式十輪最大／最小 ≤ 1.06×；F6 兩台 VM 計數與火焰圖占比交叉核對 |
| 2026-12-16～17 | B／補做 F1、F2、F3 | Claude Code | 撰寫雙節點 k3s＋Cilium 建置腳本、E3 netperf 交錯量測腳本、E3.5 包裝腳本（drop 與 backlog 紀錄），指引在 B 的兩台 VM 以 veth → netkit → veth 三批執行，比對 A 的 Cilium 設定並撰寫補做實驗結果報告 | 新增 e3_cluster.sh、f23_e3_netperf.sh、f1_e3app.sh；k3s join token 不經過 AI；`cilium upgrade --reuse-values` 把 k8sServiceHost 改成 127.0.0.1，造成 VM2 agent 起不來，AI 依 DaemonSet 環境變數找出原因並改為明確指定；AI 先前說分工表「netkit-bpf 約 50 次」有誤，經 Demo 實測 47 次後撤回 | 每次開機確認兩台 VM 為 CPL0；A 與 B 叢集的 cilium-config 163 項逐項相同；三批 netperf 與四組 F1 各自完整（COMPLETE、次數正確），最大／最小 ≤ 1.23× |
| 2026-12-17 | B／Demo 片段（E2、E5） | Claude Code | 依影片錄製分工表整理 E2、E5 兩段的錄影指令與旁白數字，確認 log 推上 Git | 旁白數字依 `results/final` 更正：vmxnet3 約 5 倍只適用 RR；AI 一度誤判分工表的「約 50 次」為錯誤，實測 netkit-bpf 剛切換時 46–47 次後撤回 | `demo-logs/` 四個檔案已在 Git；log 中 netkit 25908 → netkit-bpf 46 次 |
| 2026-12-17 | B／補做 F4 ULM 對照、還原主機設定 | Claude Code | 確認 Hyper-V、VBS、記憶體完整性、休眠設定已還原，確認 VM1 為 ULM 後指引執行 F4 對照批，撰寫說明並更新總報告 | 發現記憶體完整性第一次重開機後仍未開啟，請 B 再開一次並確認生效；F4 只改虛擬化模式、其餘條件與 CPL0 批相同 | 由 vmware.log 確認 ULM、Win32_DeviceGuard 確認 VBS 與記憶體完整性執行中；三模式十輪完整，最大／最小 ≤ 1.07× |
