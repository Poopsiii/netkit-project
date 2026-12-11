# Netkit 容器網路效能專題

在 VMware 的 Ubuntu 24.04 VM 上比較 Linux netkit 與其他容器網路模式。環境規格、安裝方式和參考 VM 的驗證結果見 [共用 VM 設定說明](docs/vm-setup.md)。

## 目前進度與交接

截至 2026-12-11，A 已完成共用 VM、Git 結構、共用量測工具，以及 E1-4 的 E2、E3、E4 與 E3.5 正式量測及驗收。E5 由 B 在符合條件的主機完成正式量測，A 已核對原始資料。

- [E2 正式結果](results/final/e2/README.md)保留 72 份原始 CSV。統計排除 veth／TCP_STREAM／4096 B／單連線與 Windows 待機重疊的第 1 次，其餘 9 次照常納入。補跑與三模式對照另存，共同降速的原因仍待釐清。
- [E3 正式結果](results/final/e3/README.md)包含 18 組原始量測、三組跨節點 TCP_STREAM 補跑與 20 張圖。跨節點 TCP_STREAM 兩批都波動明顯，報告請一併呈現其限制。
- [E4 正式追蹤](results/final/e4/README.md)包含 E2 單 VM 與 E3 同節點、跨節點的計數和 CPU 火焰圖，並記錄跨節點核心對齊後的補跑。
- [E3.5 正式結果](results/final/e3-app/README.md)包含四組共 120 次 NGINX／Redis 量測。同節點採用 100 條連線，跨節點採用 25 條連線。veth 與 netkit 的比較以同一拓撲、相同連線數為準。
- [E5 正式結果](results/final/e5/README.md)包含兩種虛擬網卡、各五種模式的 200 次量測，附原始 CSV、環境紀錄和比較圖。

| 成員 | 接下來需要處理的工作 |
| --- | --- |
| A（E1） | 已完成正式量測驗收與成果整合，接續核對 Git 繳交內容。 |
| B（E2／E5） | 已完成 E5 正式量測。E2 三模式對照的共同降速原因仍待釐清。 |
| C（E3） | E3-4 已交付。請協助複核跨節點 TCP_STREAM 波動的解讀，並把 E3.5 所需的叢集設定與操作文件交給 E。 |
| D（E4） | 開發追蹤紀錄見 [PR #11](https://github.com/Poopsiii/netkit-project/pull/11)。A 的正式追蹤已有原始輸出及火焰圖可供報告引用。 |
| E（E3.5／報告） | 已在 [PR #12](https://github.com/Poopsiii/netkit-project/pull/12) 交付應用測試腳本和開發結果。A 自行整理正式數據及量測限制。 |

## 第一次架設環境

1. 接受 GitHub 協作者邀請，用自己的帳號確認能開啟專題 repository。
2. 在自己的 VMware Workstation Pro 建立專題 VM，配置 Ubuntu 24.04、4 vCPU、8 GB RAM、40 GB 虛擬磁碟與 NAT。依 [共用 VM 設定說明](docs/vm-setup.md) 安裝並開到 **Linux 6.8**。
3. 在 **Ubuntu VM 的終端機**準備 Git，並登入自己的 GitHub 帳號以存取私人 repository。若走 HTTPS 且 Git 要求輸入密碼，請使用有此 repo 存取權的 GitHub 個人存取權杖。[GitHub HTTPS 認證說明](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens)

   ```bash
   sudo apt update && sudo apt install -y git
   git clone https://github.com/Poopsiii/netkit-project.git
   cd netkit-project
   bash install.sh
   ```

4. 腳本會在需要時要求 Ubuntu 的 sudo 密碼。看到「已建立並確認 netkit 裝置」就通過基本檢查。記下 `uname -r` 的輸出。若遇到錯誤，把失敗指令與錯誤訊息記下並交給 A。
5. 第一次提交前，在這個 repo 設定自己的 Git 作者名稱和 GitHub 提交信箱。以下值請換成自己的資料。若要隱藏真實信箱，可使用 GitHub 帳號設定提供的 `noreply` 位址。

   ```bash
   git config --local user.name "你的 GitHub 使用者名稱"
   git config --local user.email "你的 GitHub 提交信箱"
   ```

## 每次開始做之前

1. 在 VMware 啟動自己的專題 VM，登入後在 Ubuntu 終端機執行以下指令。若核心不是 `6.8.0-…-generic`，先依 [VM 設定說明](docs/vm-setup.md) 改用 6.8 再測。

   ```bash
   uname -r
   cd ~/netkit-project
   git status --short --branch
   git fetch origin
   ```

   上面的路徑假設你在家目錄 clone。若 `git status` 顯示上次尚未提交的修改，先在原分支整理這些修改。
2. **新工作**從最新的 `main` 建立分支。下方以成員 B 的 E2 拓撲工作為例，請換成自己的實驗與工作名稱。

   ```bash
   git switch main
   git pull --ff-only
   git switch -c b/e2-topology
   ```

   **接續既有工作**就切回原本的分支。若同一分支也在其他電腦修改過，先用 `git pull --ff-only` 同步已追蹤的遠端分支。若需要帶入最新共用檔案，可在工作分支合併 `origin/main`。
3. 在專題 VM 內執行測試，記錄核心版本、測試指令與實驗條件。各自開發時取得的結果標記為開發資料。正式數據由 A 在指定量測機統一執行。

## 每次結束前

1. 儲存當天的程式、設定和實際輸出，記下已驗證的項目、遇到的錯誤與下次從哪裡繼續。用過 AI 時，在 [AI_USAGE.md](AI_USAGE.md) 加一筆。
2. 停止自己啟動的測試程式和背景服務。若實驗有清理步驟，依該實驗的說明移除這次建立的暫用裝置與命名空間。
3. 用 `git status` 檢查檔案。以 `git add -- 路徑` 只加入本次要交付的檔案，用 `git diff --cached` 檢查內容，再執行 `git commit -m "描述本次完成的工作"` 和 `git push -u origin HEAD`。請把密碼、權杖、私鑰和 VM 映像留在本機。
4. 成果可供組員使用時，開 Pull Request 到 `main`，附上如何重現與驗證。確認 GitHub 已收到提交，再從 Ubuntu 選單正常關機。

## 共用目錄

| 位置 | 放置內容 |
| --- | --- |
| `install.sh` | A 維護的共用 VM 安裝腳本 |
| `run_bench.sh`、`plot.py` | 共用的十次量測與繪圖工具 |
| `scripts/` | 可重現的實驗與量測腳本，按 `e2/` 至 `e5/` 分類 |
| `configs/` | 實驗設定，例如 Kubernetes YAML、Cilium values；可依實驗編號分目錄 |
| `results/e2/`、`results/e3/`、`results/e3-app/`、`results/e4/`、`results/e5/` | 各實驗的數據與必要的觀測輸出 |
| `results/final/` | A 在量測機上收集的正式數據 |
| `figures/` | 由結果產生的報告圖表 |
| `docs/` | 操作紀錄與重現步驟 |
| `AI_USAGE.md` | 全員的 AI 使用與驗證紀錄 |

結果請附上實驗條件與執行方式。各組的量測輸出請依 [共用 CSV 格式與量測流程](docs/benchmark.md) 接入。
