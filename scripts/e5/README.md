# E5：VMware 虛擬網卡 × host／veth／netkit

負責：B。開發紀錄與判讀見 [docs/e5-log.md](../../docs/e5-log.md)。目前為第一階段（netkit 不掛 BPF）。

## 需要的環境

- 兩台 Ubuntu 24.04 VM（`6.8.0-151-generic`），各 4 vCPU／8 GB，主機建議 16 GB 以上記憶體。VM2 可由 VM1 Full Clone，clone 後改 hostname 並讓 VMware 重新產生 MAC。
- 每台 VM 加第二張網卡，接到同一個 LAN Segment（例如 `e5-net`）。第一張網卡維持 NAT 供上網。
- 兩台都已依 E2 安裝 netperf 與 `/usr/local/bin/ip-netkit`（iproute2 6.8）。
- **Windows 主機須關閉 Hyper-V／VBS。** 確認方式：開機後看 VM 目錄的 `vmware.log`，`Monitor Mode` 不可以是 `ULM`（ULM 代表 VMware 跑在 Windows Hypervisor Platform 上，結果會變慢且不穩定）。關閉方式：Windows 安全性關閉「記憶體完整性」、系統管理員執行 `bcdedit /set hypervisorlaunchtype off`、重開機。量完記得還原。

## 切換網卡類型

兩台 VM 都要從 Ubuntu 內關機（不要直接 Power Off，曾造成 git 損壞），再完全關閉 VMware，然後修改兩台 `.vmx` 中實驗網卡那一行：

```text
ethernet1.virtualDev = "e1000"      ← 或 "vmxnet3"
```

修改前先備份 `.vmx`，並確認 VM 目錄沒有 `.lck` 資料夾。腳本會自動找出實驗網卡（有實體裝置、且不是預設路由的那張），換網卡後介面名稱改變也不用改腳本。

## 量測步驟

每種網卡、每種模式重複一次（共 2 × 3 次）。`MODE` 為 `host`、`veth` 或 `netkit`。

1. VM2（server）：

   ```bash
   sudo bash scripts/e5/setup_e5.sh 2 MODE
   sudo ip netns exec e5-srv netserver   # 只有 veth／netkit 需要；host 使用開機時自動啟動的 netserver
   ```

2. VM1（client）：

   ```bash
   sudo bash scripts/e5/run_e5.sh results/final/e5-<網卡> MODE
   ```

   會自動設定 VM1、檢查互通、各跑 `TCP_RR` 64 B 與 `TCP_STREAM` 16384 B 十次。已存在的 CSV 會略過，可用同一個資料夾補跑。

3. 三種模式都跑完後產生摘要與圖：

   ```bash
   python3 scripts/e2/report.py summary results/final/e5-e1000
   python3 scripts/e5/plot_e5.py results/final/e5-e1000 results/final/e5-vmxnet3 \
       --output figures/e5-nic-comparison.png
   ```

每種模式約 2 分鐘，兩張網卡含切換約 30 分鐘。

## 腳本自動套用的量測條件

這些條件是為了讓十次結果穩定（原因與對照資料見 e5-log）：

- e1000：關閉 TSO／GSO。
- vmxnet3：RSS 收包全導到佇列 0（`ethtool -X equal 1`）。
- netperf 與遠端 netserver 都以 `-T 1,1` 綁在 CPU 1。
- NetworkManager 永久不管理實驗網卡（`/etc/NetworkManager/conf.d/99-e5-net.conf`），避免一直跳「連線失敗」。

IP 位址不會永久保存，VM 重開機後重新執行 `setup_e5.sh` 即可。用完可執行 `sudo bash scripts/e5/setup_e5.sh NODE down` 移除 namespace。

## 已知限制

- e1000 的 host STREAM 低於 veth／netkit，原因未明（不是 GSO）。
- netkit 未掛 BPF，結果只反映裝置本身，不代表 netkit 搭配 BPF 的效能；第二階段待補。
