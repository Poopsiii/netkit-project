# 成員 A 作業紀錄

## 2026-11-26｜E1-1

| 實際操作 | 結果與處理 |
| --- | --- |
| 完整閱讀 Proposal | 確認 E1-1 的 11/28 交付內容是安裝腳本與 VM 設定說明（或 OVA）。 |
| 用 Git 與 VMware 命令列檢查 Windows 主機 | Git 可用，工作目錄尚無 Git repository。VMware 的 `vmrun list` 回報 0 台運行中。 |
| 唯讀檢查既有 VM 設定與磁碟空間 | 找到 `Ubuntu_1` 和 `Ubuntu_2`，皆為 2 vCPU、6 GB RAM、NAT。設定檔引用 Ubuntu 24.04.5.1 Desktop ISO，已安裝的系統版本及用途待確認。C 槽空餘約 25 GiB，D 槽約 264 GiB。 |
| 查核 netperf 與 netkit CLI 的套件來源 | netperf 在 Noble 的 multiverse。Noble 的系統 iproute2 是 6.1 系列，因此腳本另外建置固定的 6.8.0 版，以 `ip-netkit` 呼叫。 |
| 建立安裝腳本與 VM 設定說明 | VM 內的套件安裝、裝置建立與交接規格仍待在目標 VM 驗證。 |

AI 使用與修正記錄見 [AI_USAGE.md](../AI_USAGE.md)。

### 建立專題專用 VM

- 成員 A 確認兩台既有 Ubuntu VM 皆非專題專用，改在 `D:\netkit-ubuntu-2404` 建立獨立 VM。
- 將 Downloads 裡的 Ubuntu 24.04.5.1 Desktop amd64 ISO 與 [Ubuntu 官方 SHA256SUMS](https://releases.ubuntu.com/24.04/SHA256SUMS) 比對，兩者吻合。採用現有映像檔，實際開機的核心版本待確認。
- VMware 虛擬磁碟工具回報建立成功。VM 配置 4 vCPU、8 GB RAM、40 GB 隨用量成長的虛擬磁碟、EFI 和 NAT。啟動後 `vmrun list` 列出這台新 VM。Ubuntu 安裝畫面與安裝結果待確認。
- 成員 A 完成互動式安裝。安裝程式顯示 Ubuntu 24.04.5 LTS 安裝完成。VMware 光碟選單顯示 ISO 已卸載，重開後進入 Ubuntu 桌面。實際執行中的核心版本仍待在 VM 終端機確認。
- 在 VM 確認目前執行的核心為 `7.0.0-44-generic`。Ubuntu 套件庫提供 `linux-generic` 的 6.8 系列，已確認可供安裝，尚待切換核心。
- 成員 A 在 VM 裝好 OpenSSH。Windows 與 VM 的剪貼簿無法互通，改用 SSH／SCP。首次公鑰測試因 Windows 的 SSH 執行帳號讀不到隔離帳號建立的私鑰而失敗，改由實際發起連線的帳號建立金鑰後成功登入。已透過 SCP 傳送 `install.sh`，兩端 SHA-256 相符，VM 內 Bash 語法檢查通過。尚未執行安裝腳本。
- 成員 A 安裝 `linux-generic`。透過 GRUB 一次性開到 `6.8.0-151-generic`，SSH 確認執行中的核心及 `CONFIG_NETKIT=y`。原本的 7.0 核心仍可從 GRUB 選擇。
- 透過 SSH 啟動 Ubuntu 終端機中的安裝腳本，成員 A 在 VM 內輸入 sudo 密碼。首次安裝的套件配置完成，但 iproute2 全套建置在 `tc` 因缺少 `bison` 中止。將建置範圍改為 `lib ip`，重新傳送與執行後成功。
- 目標 VM 確認 netperf 2.7.0、iperf3 3.16、bpftrace 0.20.2、wrk 4.1.0、iproute2 6.8.0。腳本在暫用網路命名空間建立 `e1nk0@e1nk1`，顯示 `netkit mode l3 type primary policy forward`。這是裝置建立驗證，未收集正式效能數據。
- 在專題 VM 寫入 `/etc/default/grub.d/99-netkit-ga.cfg`，讓 Ubuntu 的 GRUB 產生器將最新已裝的 6.8 核心排到預設項目。重新產生的第一個 Linux 項目指向 `6.8.0-151-generic`。
- 以 VMware 正常重啟後，SSH 再次確認 `uname -r` 為 `6.8.0-151-generic`，工具仍可用，暫用裝置未留在 VM 的預設網路命名空間。E1-1 以設定說明與安裝腳本交付。

## 2026-11-26｜E1-2

- 初始化本機 Git repository，預設分支為 `main`。依 Proposal 建立各實驗的腳本與結果目錄，另建設定與圖表目錄。
- 新增 README 目錄規則、Git 換行規則和忽略清單，並補上 AI 使用紀錄的填寫說明。確認 `install.sh` 的 Git 執行權限為 `100755`，並用測試路徑確認 `.env` 與 VMware 虛擬磁碟會被忽略。
- 首次提交為 `0196e52`，作者使用成員 A 的 GitHub noreply 位址。Git 檢查出隔離帳號與實際執行帳號不同，對寫入指令個別指定專題目錄為可信任路徑。
- 連到成員 A 建立的 GitHub repository。首次查詢因缺少認證而失敗，啟動 Git Credential Manager 的瀏覽器登入後，讀取遠端分支成功。確認遠端沒有既有分支，再推送 `main`。用 `git ls-remote` 核對遠端提交，用 `git status` 確認本機追蹤 `origin/main`。
- 在 README 整理組員第一次架設、每次開工與收工的流程，並註明個人 VM 與正式量測機的資料用途。

## 2026-11-26｜E1-3

- 建立 `run_bench.sh`、CSV 欄位規格與 `plot.py`。選擇每個指標一列，讓吞吐量、延遲、CPU 與事件計數可以共用一份格式。跨十次的 p99 採 nearest-rank 法。
- 在 Ubuntu 24.04 VMware 專題 VM（`6.8.0-151-generic`）執行 iperf3 loopback 十次，每次一秒。產生 [實測 CSV](../results/e1-smoke/loopback.csv) 和 [範例圖](../figures/e1-smoke-loopback.png)。這些數據供框架驗證，正式量測另行執行。
- 在同一 VM 用回傳非零狀態的命令驗證失敗時不發布 CSV；用只保留九次的驗證資料確認繪圖會拒絕不完整批次。

## 2026-12-09｜E1-4 量測機與 E2 短測

- 成員 A 指定自己的 Windows 電腦作為正式量測機。原暫存 SSH 私鑰已不存在，由成員 A 在專題 VM 授權本次公鑰後恢復 SSH，並把提交 `6756e2f` 傳到 VM 的獨立目錄。
- 目標 VM 核心為 `6.8.0-151-generic`，配置 4 vCPU，客體可見約 7.8 GiB RAM。有 netperf、netserver 和 `ip-netkit`。VMware 顯示只執行一台 VM。
- 使用 B 的拓撲與 netperf adapter，在 loopback、veth、netkit 各執行十次 TCP_STREAM，每次 1 秒，1024 B、單連線。三份 CSV 各有 20 筆指標列，繪圖確認各模式都有 10 次。短測資料留在 VM 的 `results/e2/e14-smoke-NiCQ0K/`，未納入正式數據。
- 短測只停止自行啟動的 netserver，保留 VM 原有的程序。確認 E2 的暫用命名空間已清除，IPv4 forwarding 恢復原值。
- 唯讀查核 Windows 電源計畫為 Performance，VMware 記錄顯示 `Monitor Mode: ULM`。這與 E5 的正式量測條件不符。成員 A 同意先在現況執行 E2。
- 19:52（台灣時間）啟動 E2 正式量測。開跑前確認主機接電、只開一台 VM。使用獨立 PID 命名空間限制 E2 腳本的 netserver 清理範圍，並啟用執行結束後的 CSV 驗收及繪圖。確認第一個案例完成十次並寫出 CSV，下一個案例已開始。完整矩陣仍在背景執行。
- 22:08:58（台灣時間）完成 E2 正式量測、CSV 驗收及繪圖，從啟動至完成為 2 小時 16 分 45 秒。三種模式各 24 個案例、每組十次，共 72 份 CSV，失敗清單為空。已把 CSV、三張圖、摘要和環境紀錄取回本機 `results/final/e2/`，VM 與本機的 77 份檔案 SHA-256 全數一致。
- 12/10 上傳前補查 Windows 事件，發現 12/09 20:42:58 至 20:43:00 因闔蓋進入 Modern Standby，與 `veth_TCP_STREAM_4096B_1c.csv` 第一次量測重疊。保留 E2 本機原檔，待該批重跑和重新出圖後再發布。

## 2026-12-09｜E1-4 E3 單節點短測

- 確認專題 VM 尚未安裝 K3s。依 C 的交接安裝 K3s `v1.37.2+k3s1`，下載並核對 Cilium CLI `v0.20.3`。建立裝 K3s 前及裝 Cilium 前的 VMware 快照。
- 部署 Cilium `1.20.5` veth，確認實際 datapath 顯示 `veth` 且節點為 Ready。使用 C 的 netperf Pod 和 adapter，在同節點分別以 veth、hostNetwork 做 TCP_STREAM 1024 B 單連線短測，每個模式十次、每次三秒。共用工具產生兩份 CSV 與比較圖，歸類為短測。
- 保存 veth 快照，還原到共同 K3s 基準後另裝 Cilium netkit。以兩個測試 Pod 的 `eth0/iflink` 對應 host ifindex 36、38，驗證皆為 netkit L3。netkit 同條件短測完成十次，CSV 有 20 筆指標列。三種模式的短測輸出均已備份到本機 `results/e3/`，雜湊與 VM 原檔一致。
- 進入雙節點準備。VMware 拒絕從帶有開機狀態的快照直接複製第二台 VM，改先保存已驗證的 netkit 環境，再把安裝 K3s 前的基準正常關機後作為複製來源。
- 正常關機後成功建立獨立的完整副本 `netkit-e3-agent`。Server 與 Agent 各配置 4 vCPU、4 GB RAM。Agent 第一次啟動時網卡不連線，待更新主機名稱和複製來的系統識別再加入叢集。

## 2026-12-10｜E1-4 E3 雙節點準備

- 自動審查因使用額度用盡而未執行第一次共享資料夾設定。恢復後確認四個快照、E2 正式 CSV 和三種 E3 單節點短測資料仍在。
- 透過 VMware 唯讀共享資料夾提供 Agent 身分設定腳本，由成員 A 在 Agent 桌面執行。重新接上 NAT 並重啟後，透過 DHCP 與 SSH 確認兩台 VM 有不同 MAC、主機名稱與 IP。Agent 為 `192.168.88.131`，Server 為 `192.168.88.132`，兩台皆使用 Linux `6.8.0-151-generic`。
- Server 桌面黑畫面時 SSH 仍可用，安裝在等 sudo。依成員 A 指示正常重啟，登入後重新啟動安裝。K3s API 通過就緒檢查，Agent 透過短效憑證加入。兩台雙向 ICMP 通過，Server 列出兩個節點，兩台均以 e1000／NAT、4 vCPU、4 GB 配置運行。
- 保存兩台尚未部署 Cilium 的基準快照，以目前 Server IP 覆寫組員環境的 Cilium API 位址。Cilium veth 部署後，兩台節點與 DaemonSet 均就緒。正式矩陣為三種模式 × 同／跨節點 × 三種 workload，每組十次、每次 10 秒，固定單連線。TCP_STREAM 為 1024 B，TCP_RR／TCP_CRR 的 request 和 response 各 64 B。
- hostNetwork 同節點 TCP_CRR 初次批次在第六次遇到 K3s API 逾時。K3s 恢復後，使用既有 kubeconfig 執行 VM 內腳本副本，並在每次 TCP_CRR 後等待 65 秒。重試完成同節點 TCP_CRR，未把失敗批次寫入正式 CSV。
- Windows 事件顯示 01:44:25 至 01:47:04 進入 Modern Standby，與 hostNetwork 跨節點 TCP_RR／TCP_CRR 重疊。保留四份未重疊的正式 CSV，將重疊資料與部份執行紀錄移出正式資料夾。啟用量測期間的暫時防睡眠請求，跨節點 TCP_RR 已補跑完成。
- 01:56:29 至 02:01:44 再次出現 Modern Standby。保留已重跑且時間未重疊的 TCP_RR，另存當時進行中的跨節點 TCP_CRR 紀錄。暫時同時要求 Windows 保留螢幕與系統喚醒後，重新量測該組並完成 hostNetwork 的六個條件。
- 約 02:53 完成雙節點 veth 叢集下的 hostNetwork 與 veth 共十二組正式量測。確認每組十次，CSV 與環境紀錄傳回本機的雜湊一致。Windows 事件記錄未顯示 02:04 之後有新的待機。
- netkit 六組在約 03:37 完成。早上重啟 VM 後核對完成標記，在 Server 驗收全部十八組、共 180 次，產生 20 張比較圖。核對 02:04 至完成期間未出現新的 Windows 待機事件。
- 複查發現跨節點 veth TCP_STREAM 波動約 14.3 倍，未確認原因，保留原始十次資料並標記待重跑。另修正摘要中文標題的字元編碼；原始 CSV 與圖表未改動。
- 進一步複查發現 hostNetwork 與 netkit 的跨節點 TCP_STREAM 也大幅波動。保持相同測試條件，切換成對快照後補跑三種模式，各十次。veth 快照還原後 Agent 的 K3s 連線逾時，正常重啟 Agent 後恢復 Ready；補跑在叢集就緒後才開始。
- 補跑 CSV 與 VM 原檔雜湊一致，當時 Windows 無待機事件，三種模式仍有波動。保留兩批資料，在 [E3 正式結果](../results/final/e3/README.md) 註記該吞吐比較的限制。依成員 A 指示發布 E3。E2 仍待補跑受待機影響的一組。E4、E5 與 E3.5 正式量測仍待進行。

## 2026-12-10｜E1-4 E2 單組補跑

- 關閉 Agent 並還原原本的 E2 單 VM 快照。確認 Linux `6.8.0-151-generic`、4 vCPU、8 GB RAM、VMware ULM、Windows Performance 與接電。補跑 veth TCP_STREAM、4096 B、單連線，每次 10 秒，共十次。暫用拓撲及 netserver 已清理，IPv4 forwarding 已還原。暫時防睡眠已解除。
- [補跑 CSV](../results/e2/e14-repeat-4096-qrAVHd/veth_TCP_STREAM_4096B_1c.csv) 的兩項指標各有十次，與 VM 原始檔雜湊一致，量測時間內無新的 Windows 待機事件。補跑吞吐為 488.58–503.83 Mbit/s，中位數 496.74 Mbit/s；原始批為 2261.15–3032.33 Mbit/s，中位數 2867.63 Mbit/s，且原始第一次與待機重疊。兩批差異尚未釐清，保留正式資料夾的原始批及原圖，補跑另外保存，暫未發布 E2。
- 使用原本啟動 netserver 的方式做 [三模式對照](../results/e2/e14-control-4096-61idQP/)。4096 B 單連線 TCP_STREAM，各十次，檔案雜湊相符，期間無待機。loopback 原始／對照中位數為 10381.29／1120.99 Mbit/s、veth 為 2867.63／505.22、netkit 為 3073.94／496.69。三種模式在同一批都變慢，尚未定位共同原因。保留完整原始及對照數據，E2 未上傳。暫用拓撲已清理，保留 VM 原有 netserver，解除暫時防睡眠。

## 2026-12-10｜E1-4 E2 正式結果與交接

- 依成員 A 決定發布 [E2 正式結果](../results/final/e2/README.md)，保留 72 份原始 CSV，單組補跑與三模式對照一併另存。原始 veth TCP_STREAM／4096 B／單連線第 1 次與待機重疊，僅從摘要與圖表排除，該組有效樣本為 9 次。
- VM IP 從 `192.168.88.131` 改為 `192.168.88.132`。透過 VMware 查得新 IP，沿用已驗證的 SSH 主機金鑰重新連線，在原 VM 重建摘要及三張圖，並比對 72 份原始 CSV 的 SHA-256。以預設參數確認仍可產出含全部樣本的摘要，並驗證不存在的排除項目會中止。
- 在 [專案首頁](../README.md#目前進度與交接)列出各成員交接事項。
