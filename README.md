# Netkit 容器網路效能專題

在 VMware 的 Ubuntu 24.04 VM 上比較 Linux netkit 與其他容器網路模式。環境規格、安裝方式和參考 VM 的驗證結果見 [共用 VM 設定說明](docs/vm-setup.md)。

## 開始使用

在專題 Ubuntu VM 內取得 repository 後，以一般帳號在專案根目錄執行 `bash install.sh`。腳本會在需要時要求 Ubuntu 的 sudo 密碼，並在安裝後建立一對暫用 netkit 裝置以確認環境。

## 共用目錄

| 位置 | 放置內容 |
| --- | --- |
| `install.sh` | A 維護的共用 VM 安裝腳本 |
| `scripts/` | 可重現的實驗與量測腳本，按 `e2/` 至 `e5/` 分類 |
| `configs/` | 實驗設定，例如 Kubernetes YAML、Cilium values；可依實驗編號分目錄 |
| `results/e2/`、`results/e3/`、`results/e3-app/`、`results/e4/`、`results/e5/` | 各實驗的數據與必要的觀測輸出 |
| `results/final/` | A 在量測機上收集的正式數據 |
| `figures/` | 由結果產生的報告圖表 |
| `docs/` | 操作紀錄與重現步驟 |
| `AI_USAGE.md` | 全員的 AI 使用與驗證紀錄 |

為每項工作建立分支，提交自己的腳本、設定、數據或紀錄，再透過 Pull Request 整合。數據附上實驗條件與執行方式。正式 CSV 格式由 E1-3 定義。請把憑證與虛擬機映像留在本機。
