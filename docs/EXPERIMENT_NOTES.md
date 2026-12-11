# 實驗總整理（成員 B：E2、E5）

本文件整理成員 B 負責的 E2（單 VM netns 基準）與 E5（雙 VM 虛擬網卡 × BPF 轉送），內容包括環境、指令與腳本位置、結果檔與重點數字，以及遇到的問題和解法。詳細過程見 [e2-log.md](e2-log.md)、[e5-log.md](e5-log.md)；其他成員的實驗只列環境與文件位置，供對照。

數值皆為十次量測的中位數。「開發資料」為 B 在個人 VM 上的驗證，「正式資料」為正式量測（E2 由 A 量測，E5 由 B 量測）。

## 1. 環境

### 主機

| 項目 | B 的筆電（E2 開發、E5 開發與正式） | A 的量測機（E2–E4、E3.5 正式） |
| --- | --- | --- |
| CPU／記憶體 | Intel i7-13620H，16 執行緒，24 GB | 見 `results/final/*/environment.txt` |
| 作業系統 | Windows 11 Home 10.0.26300 | Windows |
| VMware | Workstation 26.0.1 build-25688693 | VMware Workstation |
| VMware Monitor Mode | 12/4 關閉 Hyper-V／VBS 前為 ULM；之後為 **CPL0**（12/4、12/7、12/11 的 `vmware.log` 皆確認） | **ULM** |

Monitor Mode 可在 VM 目錄的 `vmware.log` 中搜尋 `Monitor Mode` 確認。ULM 表示 VMware 跑在 Windows Hypervisor Platform 上。

### VM

| 項目 | 規格 |
| --- | --- |
| 作業系統 | Ubuntu 24.04 |
| 核心 | `6.8.0-151-generic`（所有正式資料） |
| CPU／記憶體 | 4 vCPU。E5 的兩台 VM 依 `/proc/meminfo` 為 4 GB；E2 開發時紀錄為 8 GB（未以 `/proc/meminfo` 驗證）；A 的 E2 正式 VM 為 8 GB |
| 工具 | netperf 2.7.0、iproute2 6.8.0（`/usr/local/bin/ip-netkit`，支援 netkit）、libbpf 1.3.0、clang 18.1.3、bpftrace 0.20.2 |
| 安裝 | [install.sh](../install.sh)，見 [vm-setup.md](vm-setup.md) |

### 網路

| 實驗 | 網卡 |
| --- | --- |
| E2 | 單 VM，只用 netns 內的虛擬裝置，不經過虛擬網卡 |
| E5 | 每台兩張網卡：`ethernet0` 為 NAT（上網用）；`ethernet1` 為實驗網卡，接 LAN Segment `e5-net`，型號在 **e1000** 與 **vmxnet3** 之間切換（`.vmx` 的 `ethernet1.virtualDev`） |
| E3（C、A） | 兩台 VM，e1000／NAT |

### Kubernetes／Cilium（E3、E3.5，B 未使用）

K3s `v1.37.2+k3s1`、Cilium `1.20.5`、Cilium CLI `0.20.3`。設定為 native routing、BPF host routing、kube-proxy replacement；`bpf.datapathMode` 為 `veth` 或 `netkit`。設定檔在 [configs/e3/](../configs/e3/)，建置步驟見 [e3-dual-node-setup.md](e3-dual-node-setup.md)。

## 2. 共用量測框架

- [run_bench.sh](../run_bench.sh)：每個條件跑 10 次，輸出一份 CSV。格式見 [benchmark.md](benchmark.md)，欄位為 `experiment,mode,workload,scenario,payload_bytes,connections,run,started_utc,hostname,kernel,metric,unit,value`。
- [scripts/e2/netperf_adapter.sh](../scripts/e2/netperf_adapter.sh)：執行一次 netperf，輸出 `throughput_mbps`、`rate_ops_s`、`latency_mean_us`、`latency_p99_us`、`cpu_pct`。E2 與 E5 共用。
- [scripts/e2/report.py](../scripts/e2/report.py)：`summary` 產生中位數表，`sweep` 畫折線圖。可用 `--exclude-run 檔名:次數` 排除特定一次量測（A 新增）。

## 3. E2：單 VM netns 基準

**目的**：在同一台 VM 內比較 loopback、veth、netkit（不掛 BPF）。只換裝置類型、不改資料路徑，作為 netkit 本身貢獻的 ablation。

### 拓撲與指令

```text
[e2-cli] e2c1 10.201.1.2 ── e2h1 10.201.1.1 [root ns 路由轉送] e2h2 10.201.2.1 ── e2c2 10.201.2.2 [e2-srv]
```

| 用途 | 指令 |
| --- | --- |
| 建立拓撲 | `sudo bash scripts/e2/setup_netns.sh {loopback\|veth\|netkit\|down\|status}` |
| 完整矩陣 | `sudo bash scripts/e2/run_matrix.sh OUT_DIR [SECONDS]` |
| 摘要與圖 | `python3 scripts/e2/report.py summary DIR`、`python3 scripts/e2/report.py sweep DIR --workload … --metric … --by payload\|connections --output …` |
| backlog 計數 | `sudo bpftrace -e 'tracepoint:net:netif_rx { @[str(args->name)] = count(); } interval:s:5 { exit(); }'` |

矩陣共 3 模式 × 3 測試（TCP_STREAM、TCP_RR、TCP_CRR）× 8 組條件 = 72 份 CSV。8 組條件為 64、256、1024、4096、16384、65536 B（單連線），以及 1024 B 的 4、8 條連線。交接說明見 [scripts/e2/README.md](../scripts/e2/README.md)。

### 結果

| 資料 | 路徑 | 條件 |
| --- | --- | --- |
| 開發（B） | [results/e2/dev-1202](../results/e2/dev-1202/summary.md) | 2026-12-02，每次 5 秒，B 的筆電（當時 Hyper-V 開啟，推測為 ULM；該次 `vmware.log` 已輪替，無法確認） |
| 正式（A） | [results/final/e2](../results/final/e2/README.md) | 2026-12-09，每次 10 秒，A 的量測機（ULM） |
| 補跑（A） | `results/e2/e14-repeat-4096-*`、`results/e2/e14-control-4096-*` | 2026-12-10，追查共同降速 |
| 圖 | [figures/e2-*.png](../figures/)（開發）、`results/final/e2/*.png`（正式） | |

**開發資料（netkit vs veth）**：

| 條件 | loopback | veth | netkit | netkit vs veth |
| --- | ---: | ---: | ---: | ---: |
| STREAM 16384 B，Mbit/s | 43199.2 | 23219.0 | 23149.2 | −0.3% |
| RR 64 B，trans/s | 34837.9 | 33351.1 | 33327.1 | −0.1% |
| CRR 1024 B 單連線，ops/s | 22767.8 | 20796.0 | 20854.8 | +0.3% |

**正式資料（A）**：

| 條件 | loopback | veth | netkit | netkit vs veth |
| --- | ---: | ---: | ---: | ---: |
| STREAM 16384 B，Mbit/s | 21494.3 | 9934.6 | 10610.3 | +6.8% |
| RR 64 B，trans/s | 7115.5 | 7263.5 | 7270.8 | +0.1% |
| CRR 1024 B 單連線，ops/s | 5452.6 | 5255.7 | 5342.4 | +1.7% |

**backlog**：每筆 RR 交易在 veth 與 netkit 都是 4 次 `netif_rx`（4 個裝置各一次）。D 的 E4 正規化後為 4.0009 與 4.0003。

**結論**：不掛 BPF 時，netkit 與 veth 走同一條 `__netif_rx()`（per-CPU backlog）路徑，效能沒有可分辨的差異。正式資料的絕對值約為開發資料的 1/2 到 1/5。兩者來自不同主機與 VM，不直接比較絕對值，只比較同一批內各模式的相對差異。

### 問題與解法

| 問題 | 原因 | 解法 |
| --- | --- | --- |
| RR 被回報成 Mbit/s | netperf 的 `-f m` 也會套用到 RR | 只有 STREAM 加 `-f m`，並檢查 `THROUGHPUT_UNITS` |
| loopback 模式 netperf 無法解析 127.0.0.1 | netperf 用 `AI_ADDRCONFIG`，只有 lo 的 netns 沒有非 loopback 的 IPv4 | loopback 模式加一張 dummy 裝置 `e2d0` 10.201.9.1/32 |
| 轉接器失敗時看不到原因（exit 255） | `set -e` 在印出 netperf 輸出前就結束 | 先印出原始輸出再判斷；矩陣中單組失敗時記到 `failed.txt` 並繼續 |
| 用一般使用者讀不到 CSV | `sudo` 產生的暫存檔為 root 0600 | 腳本結束時 chown 給 `SUDO_USER` |
| 正式補跑時三模式一起降速（A） | 未定位。loopback 也降約 9 倍、CPU 使用率沒有下降，判斷為主機端原因（降頻、電源或 ULM 資源競爭），不是 datapath | 原始批中與 Windows 待機重疊的那一次已排除；建議量測前先跑一組 loopback STREAM 當主機速度指標 |

## 4. E5：雙 VM 虛擬網卡 × BPF 轉送

**目的**：比較 e1000 與 vmxnet3 上，跨 VM 流量經 host、veth、netkit 的效能，以及掛上 BPF 直接轉送後是否跳過 backlog、能否追上 host。

### 拓撲

```text
host：            [VM1 root ns] 192.168.50.1 ═ 實驗網卡 ═ 192.168.50.2 [VM2 root ns]
veth／netkit：     [e5-cli] e5c 10.202.1.2 ─ e5h ─[VM1 路由]═ 實驗網卡 ═[VM2 路由]─ e5h ─ e5c 10.202.2.2 [e5-srv]
veth-bpf／netkit-bpf：拓撲同上，另外掛 BPF
```

| 方向 | netkit-bpf | veth-bpf |
| --- | --- | --- |
| 收包：網卡 → namespace | 網卡 tcx ingress，`bpf_redirect_peer` | 同左 |
| 發包：namespace → 網卡 | netkit peer 程式（`BPF_NETKIT_PEER`），`bpf_redirect_neigh` | veth host 端 tcx ingress，`bpf_redirect_neigh`（封包要先經過 veth 的 backlog） |

### 腳本與指令

| 檔案 | 用途 | 指令 |
| --- | --- | --- |
| [scripts/e5/setup_e5.sh](../scripts/e5/setup_e5.sh) | 建拓撲、調整網卡、掛 BPF | `sudo bash scripts/e5/setup_e5.sh {1\|2} {host\|veth\|netkit\|veth-bpf\|netkit-bpf\|down\|status\|stats}` |
| [scripts/e5/bpf/](../scripts/e5/bpf/) | BPF 程式 `e5_redirect.bpf.c` 與 libbpf 載入程式 `e5_bpf.c` | `make -C scripts/e5/bpf`（一般使用者，不加 sudo） |
| [scripts/e5/run_e5.sh](../scripts/e5/run_e5.sh) | 一種模式十次量測（開發用，預設每次 5 秒） | `sudo bash scripts/e5/run_e5.sh OUT_DIR MODE [SECONDS]` |
| [scripts/e5/formal_mode.sh](../scripts/e5/formal_mode.sh) | 正式量測：十次（每次 10 秒），並補一次 backlog 計數 | `sudo bash scripts/e5/formal_mode.sh OUT_DIR MODE` |
| [scripts/e5/backlog_e5.bt](../scripts/e5/backlog_e5.bt) | e5h／e5c 的 `netif_rx` 計數（改寫自 D 的 E4 腳本） | `sudo bpftrace scripts/e5/backlog_e5.bt` |
| [scripts/e5/record_env.sh](../scripts/e5/record_env.sh) | 記錄 VM 環境（offload、RSS、工具版本） | `sudo bash scripts/e5/record_env.sh OUT_DIR NODE` |
| [scripts/e5/plot_e5.py](../scripts/e5/plot_e5.py) | 兩張網卡的對照圖 | `python3 scripts/e5/plot_e5.py DIR_E1000 DIR_VMXNET3 --output …` |

每種模式都要先在 VM2 設定（非 host 模式另外執行 `sudo ip netns exec e5-srv netserver`），再到 VM1 量測。切換網卡時兩台都要從 Ubuntu 內關機、關閉 VMware，再修改 `.vmx`。完整步驟見 [scripts/e5/README.md](../scripts/e5/README.md)。

工作負載為 TCP_RR 64 B 與 TCP_STREAM 16384 B，單連線，`-T 1,1`。

### 結果檔

| 階段 | 路徑 | 說明 |
| --- | --- | --- |
| 第一階段開發 | `results/e5/dev-e1000`、`dev-e1000-nohv`、`dev-e1000-v2`、`dev-e1000-v3`、`dev-vmxnet3`、`dev-vmxnet3-v2` | 逐步加入四項調整的過程，最終條件為 `-v3`／`-v2` |
| 第二階段開發 | `results/e5/dev-e1000-bpf`、`dev-vmxnet3-bpf` | 五種模式，e1000 另含 `backlog.md` |
| D 的火焰圖 | [results/e5/flame-e1000](../results/e5/flame-e1000/README.md) | e1000 STREAM，netkit vs netkit-bpf |
| 正式 | [results/final/e5](../results/final/e5/README.md)、`results/final/e5-e1000`、`results/final/e5-vmxnet3` | 2026-12-11，每次 10 秒，CPL0，含 backlog 與環境紀錄 |
| 圖 | `figures/e5-nic-comparison.png`、`figures/e5-nic-bpf-comparison.png`（開發）、`results/final/e5/e5-nic-bpf.png`（正式） | |

### 重點數字（正式資料，括號為相對 host）

| 網卡 | 指標 | host | veth | netkit | veth-bpf | netkit-bpf |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| e1000 | TCP_RR ops/s | 2598.0 | 2530.6（−2.6%） | 2418.5（−6.9%） | 2455.9（−5.5%） | 2612.0（+0.5%） |
| e1000 | TCP_STREAM Mbit/s | 2476.1 | 3482.3（+40.6%） | 3456.1（+39.6%） | 2673.8（+8.0%） | 2462.5（−0.6%） |
| vmxnet3 | TCP_RR ops/s | 14092.0 | 13230.1（−6.1%） | 13670.0（−3.0%） | 13965.1（−0.9%） | 14160.5（+0.5%） |
| vmxnet3 | TCP_STREAM Mbit/s | 3893.1 | 3395.4（−12.8%） | 3396.4（−12.8%） | 3743.0（−3.9%） | 3681.6（−5.4%） |

**backlog 計數（正式，5 秒 TCP_RR，e5h 發包／e5c 收包）**：

| 模式 | e1000 | vmxnet3 |
| --- | --- | --- |
| veth | 13064／13060 | 69229／69225 |
| netkit | 14059／14055 | 69973／69969 |
| veth-bpf | 15185／0 | 71257／0 |
| netkit-bpf | 0／0 | 0／0 |

**結論**：

1. 不掛 BPF 時，netkit 和 veth 差不多（第一階段兩張網卡都在 ±5% 內），收、發都進 backlog。
2. 掛 BPF 後，netkit-bpf 收、發兩個方向都跳過 backlog；veth-bpf 只跳過收包。
3. vmxnet3 上，BPF 讓 STREAM 和 host 的差距從 12.8% 縮到 4–5%，RR 回到 host 水準。
4. netkit-bpf 和 veth-bpf 的差距在雜訊範圍內。改善主要來自 BPF 直接轉送；在 VM 裡，虛擬網卡的成本蓋過了 netkit 多省下的那一次 backlog。
5. 網卡是最大的因素：vmxnet3 的 RR 約為 e1000 的 5.4 倍。
6. e1000 的 STREAM 在經過 backlog 的模式反而較高（約 +40%）。D 的火焰圖顯示 netkit-bpf 的 `net_rx_action` 比例從 27.22% 降到 4.03%，但仍不能證明是批次處理造成的，報告中寫成推測。

### 問題與解法

| 問題 | 原因 | 解法 |
| --- | --- | --- |
| e1000 結果極不穩定，十次最大／最小達 68 倍 | 綜合下列四項 | 四項調整，見下面四列；對照資料夾見 e5-log |
| 1. 整體偏慢、不穩定 | Windows 開著 Hyper-V／VBS，VMware 以 ULM 模式執行 | 關閉記憶體完整性、`bcdedit /set hypervisorlaunchtype off`、`EnableVirtualizationBasedSecurity=0`，重開機；以 `vmware.log` 確認為 CPL0 |
| 2. e1000 STREAM 大量重傳（5 秒 101 次） | VMware 模擬 e1000 的 TSO | `ethtool -K tso off gso off`（腳本自動套用） |
| 3. vmxnet3 STREAM 分成約 4 與 8–11 Gbit/s 兩群 | 4 個 RSS 佇列，連線落在哪個 CPU 不固定 | `ethtool -X equal 1` 把收包導到佇列 0（6.8 的 vmxnet3 不支援 `ethtool -L`） |
| 4. 剩餘的變動 | netperf 和 netserver 的 CPU 每次不同 | `-T 1,1` 綁在 CPU 1 |
| vmxnet3 RSS 設定沒生效（正式量測當天開機後第一次） | vmxnet3 啟用網卡時會重設 RSS 對照表，腳本當時先設 RSS 才啟用 | 改成先啟用網卡再設定，並檢查對照表是否全為 0。每種模式量測前重新設定，批次結束時確認兩台對照表全為 0 |
| VM2 一直跳出「連線失敗」通知 | NetworkManager 對沒有 DHCP 的 LAN Segment 網卡要 IP | 寫入 `/etc/NetworkManager/conf.d/99-e5-net.conf`，以 MAC 指定不管理 |
| VM 的 git 損壞（`failed to resolve HEAD`） | 從 VMware 直接 Power Off | 重新 clone；之後一律在 Ubuntu 內關機 |
| 兩台模式不一致卻沒有報錯 | 不同模式之間仍然互通 | 固定順序：每種模式先設 VM2，再在 VM1 量測 |
| 在錯的 VM 上執行（量到約 53 Gbit/s 的本機流量） | 兩台終端機外觀相同 | 看提示字元確認（VM1 `ubuntu-VMware-Virtual-Platform`、VM2 `netkit-vm2`） |
| 修改 `.vmx` 後換行格式被改成 LF | 在 Windows 的 Git Bash 用一般 `sed -i` 修改 | 改用 `sed -b -i`；修改前先備份、確認 VMware 已關閉且沒有 `.lck` |
| `report.py` 讀 E5 資料時報錯 | 程式只接受 experiment 為 e2 | 改為接受任何實驗，只要求同一資料夾只有一種 experiment 和 scenario |
| 腳本最後一行 `[[ … ]] && echo` 使 exit code 為 1 | node 2 時條件不成立 | 改成 `if` 敘述 |
| 量測中途可能休眠（正式量測前發現） | 筆電接電源時 15 分鐘後休眠，電源模式為「最佳電源效率」 | 量測期間暫時改為不休眠、最佳效能，事後還原；以 Windows 系統紀錄確認量測期間沒有睡眠事件 |
| host 模式和其他模式的 LRO 不同 | 開啟 IP 轉送時核心會自動關閉 LRO | 無法避免，寫進正式結果的條件說明 |
| e1000 STREAM 偶發極低值（正式量測中最低一次 70 Mbit/s） | 未知，開發時也發生過，出現在不同模式 | 沒有已知原因，全部保留；中位數不受影響 |
| 被推翻的推論 | 「vmxnet3 的 namespace 讓 RR 少 7–10%」：綁 CPU 後消失；「e1000 的 host STREAM 偏低是 GSO 造成」：開回 GSO 後結果不變 | 已在 e5-log 中更正 |

## 5. 其他成員的實驗（環境與文件）

| 實驗 | 負責 | 環境 | 文件與結果 |
| --- | --- | --- | --- |
| E3 Cilium veth／netkit | C 建置、A 正式量測 | 兩台 VM，4 vCPU／4 GB，e1000／NAT，ULM，K3s v1.37.2+k3s1，Cilium 1.20.5 | [e3-dual-node-setup.md](e3-dual-node-setup.md)、[results/final/e3](../results/final/e3/README.md) |
| E3.5 NGINX／Redis | E 建置、A 正式量測 | 同 E3 | [results/final/e3-app](../results/final/e3-app/README.md) |
| E4 eBPF 觀測 | D 開發、A 正式追蹤 | E2 單 VM、E3 叢集 | [results/final/e4](../results/final/e4/README.md)、[results/e4/dev](../results/e4/dev/README.md) |

## 6. 尚未解決

- E2 正式補跑時三模式一起降速的原因（A 追查中）。
- e1000 的 STREAM 在經過 backlog 時反而較高的原因（推測與批次處理有關，尚未證實）。
- B 的筆電目前仍關閉 Hyper-V／VBS。demo 錄影完成後要還原：執行 `bcdedit /set hypervisorlaunchtype auto`、把 `EnableVirtualizationBasedSecurity` 設回 1，並開啟記憶體完整性。
