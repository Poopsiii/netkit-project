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
