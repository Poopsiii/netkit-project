# E5：VMware 虛擬網卡 × host／veth／netkit（含 BPF 直接轉送）

負責：B。開發紀錄與判讀見 [docs/e5-log.md](../../docs/e5-log.md)，正式結果見 [results/final/e5](../../results/final/e5/README.md)。

## 需要的環境

- 兩台 Ubuntu 24.04 VM（`6.8.0-151-generic`），各 4 vCPU／4 GB（正式量測使用的設定），主機建議 16 GB 以上記憶體。VM2 可由 VM1 Full Clone，clone 後改 hostname 並讓 VMware 重新產生 MAC。
- 每台 VM 加第二張網卡，接到同一個 LAN Segment（例如 `e5-net`）。第一張網卡維持 NAT 供上網。
- 兩台都已執行 `install.sh`（netperf、bpftrace、clang、libbpf-dev）並安裝 `/usr/local/bin/ip-netkit`（iproute2 6.8）。
- 兩台都以一般使用者（不要 sudo）編譯 BPF 程式：`make -C scripts/e5/bpf`。
- **Windows 主機須關閉 Hyper-V／VBS。** 確認方式：開機後看 VM 目錄的 `vmware.log`，`Monitor Mode` 不可以是 `ULM`（ULM 代表 VMware 跑在 Windows Hypervisor Platform 上，結果會變慢且不穩定）。關閉方式：Windows 安全性關閉「記憶體完整性」、系統管理員執行 `bcdedit /set hypervisorlaunchtype off`、重開機。量完記得還原。

## 切換網卡類型

兩台 VM 都要從 Ubuntu 內關機（不要直接 Power Off，曾造成 git 損壞），再完全關閉 VMware，然後修改兩台 `.vmx` 中實驗網卡那一行：

```text
ethernet1.virtualDev = "e1000"      ← 或 "vmxnet3"
```

修改前先備份 `.vmx`，並確認 VM 目錄沒有 `.lck` 資料夾。腳本會自動找出實驗網卡（有實體裝置、且不是預設路由的那張），換網卡後介面名稱改變也不用改腳本。

## 量測步驟

每種網卡、每種模式重複一次（共 2 × 5 次）。`MODE` 依序為 `host`、`veth`、`netkit`、`veth-bpf`、`netkit-bpf`。每種模式都要先在 VM2 設定，再到 VM1 量測；兩台模式不同時仍然會通，不會報錯，要特別注意。

1. VM2（server）：

   ```bash
   sudo bash scripts/e5/setup_e5.sh 2 MODE
   sudo ip netns exec e5-srv netserver   # host 以外的模式都需要；host 使用開機時自動啟動的 netserver
   ```

2. VM1（client）：

   ```bash
   sudo bash scripts/e5/formal_mode.sh results/final/e5-<網卡> MODE
   ```

   會自動設定 VM1、檢查互通、各跑 `TCP_RR` 64 B 與 `TCP_STREAM` 16384 B 十次（每次 10 秒，與 E2 正式量測相同），非 host 模式再補一次 backlog 計數（`backlog-MODE.txt`）。已存在的檔案會略過，可用同一個資料夾補跑。開發時用的 `run_e5.sh OUT_DIR MODE [SECONDS]` 只做十次量測，預設每次 5 秒。

3. 第五種模式跑完、執行 `down` 之前，兩台各記錄一次環境（量測時的 offload／RSS 狀態）：

   ```bash
   sudo bash scripts/e5/record_env.sh results/final/e5-<網卡> 1   # VM1
   sudo bash scripts/e5/record_env.sh /tmp/e5env 2                # VM2，輸出再複製到 environment-vm2.txt
   ```

   Windows 端另外記錄 `environment-host.txt`：VMware 版本、兩台 VM 的 Monitor Mode（`vmware.log`）、電源模式、是否接電源、量測期間有無睡眠事件。

4. 兩張網卡都跑完後產生摘要與圖：

   ```bash
   python3 scripts/e2/report.py summary results/final/e5-e1000 > results/final/e5-e1000/summary.md
   python3 scripts/e2/report.py summary results/final/e5-vmxnet3 > results/final/e5-vmxnet3/summary.md
   python3 scripts/e5/plot_e5.py results/final/e5-e1000 results/final/e5-vmxnet3 \
       --data-label "Formal run YYYY-MM-DD, 10 s per run, VMware CPL0" \
       --output results/final/e5/e5-nic-bpf.png
   ```

每種模式約 4 分鐘，兩張網卡含切換約 1 小時。量測前 Windows 須接電源、停用睡眠與休眠，並關閉其他程式。

## backlog 計數（證明 BPF 跳過 backlog）

兩台設成同一模式、VM2 啟動 netserver 後，在 VM1：

```bash
sudo -v
sudo bpftrace scripts/e5/backlog_e5.bt > /tmp/bl.txt &
sleep 3
sudo ip netns exec e5-cli netperf -H 10.202.2.2 -t TCP_RR -l 5 -T 1,1 -P 0 -- -r 64,64
wait; cat /tmp/bl.txt
```

預期：netkit／veth 的 e5h、e5c 各約 13000；veth-bpf 只剩 e5h；netkit-bpf 兩者接近 0。BPF 模式下可用 `sudo bash scripts/e5/setup_e5.sh NODE stats` 看各路徑的封包數。

## 腳本自動套用的量測條件

這些條件是為了讓十次結果穩定（原因與對照資料見 e5-log）：

- e1000：關閉 TSO／GSO。
- vmxnet3：RSS 收包全導到佇列 0（`ethtool -X equal 1`）。vmxnet3 啟用網卡時會重設對照表，腳本先啟用網卡再設定，並檢查對照表是否全為 0。
- netperf 與遠端 netserver 都以 `-T 1,1` 綁在 CPU 1。
- NetworkManager 永久不管理實驗網卡（`/etc/NetworkManager/conf.d/99-e5-net.conf`），避免一直跳「連線失敗」。

IP 位址不會永久保存，VM 重開機後重新執行 `setup_e5.sh` 即可。用完可執行 `sudo bash scripts/e5/setup_e5.sh NODE down` 移除 namespace 與 BPF 程式。

## 已知限制

- e1000 的 STREAM 在經過 backlog 的模式（veth、netkit）反而比 host 與 BPF 模式高，原因未驗證（不是 GSO）。
- BPF 程式只轉送 IPv4、/24 網段，用於量測，不是完整的 CNI 資料路徑。
- 單一連線、綁單一 CPU，netkit-bpf 與 veth-bpf 的差距在雜訊範圍內。
