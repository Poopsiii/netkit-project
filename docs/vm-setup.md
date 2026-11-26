# E1-1 共用 Ubuntu VM

## 共用規格

| 項目 | 設定 |
| --- | --- |
| 虛擬機名稱 | netkit-ubuntu-2404 |
| 作業系統 | Ubuntu 24.04 LTS amd64 |
| 核心 | 以 Proposal 的 Linux 6.8 為基準，交接時記錄完整版本 |
| 單台規格 | 4 vCPU、8 GB RAM、40 GB 虛擬磁碟 |
| 跨節點規格 | 兩台各 4 GB RAM，使用不同主機名稱 |
| VMware 網路 | 基礎環境用 NAT，外部套件由 VM 下載 |
| 磁碟 | 隨用量成長。主機若有充足空間的其他磁碟，可將專題 VM 放在該磁碟 |

使用 VMware Workstation Pro。建立新 VM 時，先核對專題名稱與虛擬磁碟，再將 Ubuntu 安裝到該虛擬磁碟。若沿用既有 Ubuntu，先確認它是專題專用，若有其他用途則建立獨立 VM。成員 A 的參考 VM 使用 Ubuntu 24.04.5.1 Desktop amd64 映像。映像檔可從 [Ubuntu 24.04 官方下載頁](https://releases.ubuntu.com/24.04/) 取得，並核對同頁 SHA256SUMS。

這份 Desktop 映像安裝後實際啟動的是 Linux 7.0。需要對齊 6.8 時，在 VM 內執行 `sudo apt update && sudo apt install -y linux-generic`，重新開機時從 GRUB 的 Advanced options for Ubuntu 選擇已安裝的 6.8 核心。用 `uname -r` 確認後才開始專題驗證或正式量測。

## 在 Ubuntu VM 內安裝並驗證

1. 登入 VM，用 `cat /etc/os-release`、`uname -r` 和 `systemd-detect-virt --vm` 核對 Ubuntu 24.04、Linux 核心版本與 VMware。
2. 把 `install.sh` 複製到 VM，使用一般帳號執行 `bash install.sh`。腳本需要 Ubuntu 帳號的 sudo 權限與 VM 的網路連線。
3. 腳本會列印工具版本，然後在暫用的網路命名空間建立一對 netkit 裝置並顯示裝置詳情。看到最後的確認訊息後，把核心版本、工具版本及裝置輸出記入作業紀錄。
4. 交接前記下 VMware 的 vCPU、RAM、磁碟上限與網路模式。組員可依本頁重建同一套環境。

專題需要由命令列建立 netkit 時，可使用 `/usr/local/bin/ip-netkit`。這是固定版本的 iproute2 6.8.0，來源壓縮檔以 SHA-256 核對。K3s 前置工具由安裝腳本準備，叢集設定由成員 C 負責。

參考：[Ubuntu iproute2 套件](https://packages.ubuntu.com/noble/iproute2) · [iproute2 6.8.0 發布公告](https://lists.openwall.net/linux-kernel/2024/03/11/873) · [kernel.org SHA-256 清單](https://www.kernel.org/pub/linux/utils/net/iproute2/sha256sums.asc) · [K3s 環境需求](https://docs.k3s.io/installation/requirements)

## 參考 VM 驗證結果

2026-11-26 在專題 VM 驗證 Ubuntu 24.04.5 LTS 預設重啟進入 `6.8.0-151-generic`。工具版本為 netperf 2.7.0、iperf3 3.16、bpftrace 0.20.2、wrk 4.1.0、iproute2 6.8.0。暫用網路命名空間內建立 `e1nk0@e1nk1`，裝置詳情顯示 `netkit mode l3 type primary policy forward`。操作與排錯細節見 [成員 A 作業紀錄](e1-log.md)。
