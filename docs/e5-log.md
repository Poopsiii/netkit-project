# 成員 B 作業紀錄（E5）

E5 比較 VMware 兩種虛擬網卡（e1000、vmxnet3）上，跨 VM 流量走 host、veth、netkit 三種路徑的效能。

## 2026-12-04｜E5-1 第一階段：不掛 BPF

環境：Windows 11 筆電上的 VMware Workstation，兩台 Ubuntu 24.04 VM（VM1 為原專題 VM，VM2 為 Full Clone），`6.8.0-151-generic`，各 4 vCPU／4 GB（原寫 8 GB 有誤，12/11 依 `/proc/meminfo` 更正）。兩台以 LAN Segment `e5-net` 的第二張網卡相連。以下皆為**開發資料**（每組 10 次、每次 5 秒）。正式數據因 A 的量測機為 ULM，改由 B 在同一台筆電（CPL0）於 12/11 量測，見[正式結果](../results/final/e5/README.md)。

### 拓撲

`scripts/e5/setup_e5.sh {1|2} {host|veth|netkit|down|status}`，量測用 `scripts/e5/run_e5.sh`（在 VM1 執行）。

```text
host：        [VM1 root ns] 192.168.50.1 ═ 實驗網卡 ═ 192.168.50.2 [VM2 root ns]
veth／netkit：[e5-cli] 10.202.1.2 ─ e5h ─[VM1 路由]═ 實驗網卡 ═[VM2 路由]─ e5h ─ 10.202.2.2 [e5-srv]
```

- veth 與 netkit 使用相同位址與路由，只換裝置類型；netkit 為預設 `mode l3`、`policy forward`，**不掛 BPF**。
- 工作負載：`TCP_RR` 64 B、`TCP_STREAM` 16384 B，1 條連線。scenario 依網卡寫成 `cross-vm-e1000`／`cross-vm-vmxnet3`。
- 切換網卡：兩台 VM 關機、關閉 VMware 後，修改 `.vmx` 的 `ethernet1.virtualDev`（步驟見 [scripts/e5/README.md](../scripts/e5/README.md)）。

### 讓量測可重現的四項調整

第一次量測的結果極不穩定（十次最大／最小達 68 倍），逐一排除後得到下列四項條件。每項都有對應的資料夾可對照：

| 資料夾 | Hyper-V | e1000 TSO／GSO | vmxnet3 RSS | CPU 綁定 | STREAM 最大／最小 |
| --- | --- | --- | --- | --- | ---: |
| `dev-e1000` | 開 | 開 | — | 無 | 67.85× |
| `dev-e1000-nohv` | 關 | 開 | — | 無 | 57.57× |
| `dev-e1000-v2` | 關 | 關 | — | 無 | 2.02× |
| `dev-e1000-v3` | 關 | 關 | — | `-T 1,1` | **1.05×** |
| `dev-vmxnet3` | 關 | — | 4 佇列（預設） | 無 | 3.46× |
| `dev-vmxnet3-v2` | 關 | — | 全導到佇列 0 | `-T 1,1` | **1.21×** |

1. **關閉 Windows 的 Hyper-V／VBS。** 開著時 `vmware.log` 顯示 VMware 以 ULM 模式跑在 Windows Hypervisor Platform 上。關閉後 RR 由約 1900 提升到約 2500–2650 ops/s，平均延遲由約 525 降到約 400 µs。單靠這項並未解決 STREAM 不穩定。
2. **e1000 關閉 TSO／GSO**（`ethtool -K tso off gso off`）。開著時 5 秒 STREAM 重傳 101 次，十次結果相差約 57 倍；關閉後最大／最小降到約 2 倍。推測是 VMware 模擬 e1000 TSO 的問題。
3. **vmxnet3 把 RSS 收包全導到佇列 0**（`ethtool -X equal 1`；6.8 的 vmxnet3 不支援 `ethtool -L`）。4 個佇列時 veth／netkit 的 STREAM 依連線落在哪個佇列（CPU）分成約 4 與 8–11 Gbit/s 兩群，`dev-vmxnet3` 的 netkit 比 veth 快 60% 只是分群造成的假象。
4. **netperf 與遠端 netserver 都綁 CPU 1**（`-T 1,1`）。不綁時處理收包與應用程式的 CPU 組合每次不同，造成剩下的變動。

> 更正：先前根據 `dev-vmxnet3` 判斷「vmxnet3 上 namespace 讓 RR 少 7–10%」，綁定 CPU 後差距消失（host 13227、veth 12992、netkit 13363 ops/s），該說法不成立。

### 結果（最終條件：`dev-e1000-v3`、`dev-vmxnet3-v2`）

![E5 網卡對照](../figures/e5-nic-comparison.png)

數值為十次中位數。「netkit vs veth」為 (netkit − veth) / veth。

| 網卡 | 指標 | host | veth | netkit | netkit vs veth |
| --- | --- | ---: | ---: | ---: | ---: |
| e1000 | TCP_RR ops/s | 2503.9 | 2401.5 | 2522.0 | +5.0% |
| e1000 | 平均延遲 µs | 399.2 | 416.3 | 396.2 | −4.8% |
| e1000 | p99 延遲 µs | 4805.5 | 4748.5 | 4851.0 | +2.2% |
| e1000 | TCP_STREAM Mbit/s | 2510.9 | 3394.7 | 3374.5 | −0.6% |
| vmxnet3 | TCP_RR ops/s | 13227.0 | 12991.9 | 13363.0 | +2.9% |
| vmxnet3 | 平均延遲 µs | 75.5 | 76.9 | 74.8 | −2.8% |
| vmxnet3 | p99 延遲 µs | 143.0 | 147.0 | 144.5 | −1.7% |
| vmxnet3 | TCP_STREAM Mbit/s | 3965.3 | 3554.9 | 3397.3 | −4.4% |

各組十次最大／最小皆在 1.27 倍以內。完整表格見各資料夾的 `summary.md`。

### 判讀

1. **網卡的影響遠大於 veth／netkit 的差異。** vmxnet3 的 RR 約為 e1000 的 5.3 倍（13227 vs 2504 ops/s），平均延遲 75 vs 399 µs，p99 143 µs vs 約 4.8 ms。e1000 的 p99 約 4.8 ms 在三種模式都一樣，來自虛擬網卡本身。
2. **不掛 BPF 時，netkit 與 veth 沒有明顯差異。** 兩張網卡上 netkit vs veth 都在 ±5% 內，方向也不一致（RR 略好、STREAM 略差），與 E2 的結論以及核心程式碼一致：不掛 BPF 時 netkit 跟 veth 一樣把封包交給 per-CPU backlog，再由 root ns 路由轉送。
3. **vmxnet3 上 namespace 讓 STREAM 少約 10–14%**（veth −10.3%、netkit −14.3%，相對 host）。這是多一次路由轉送的成本，也是第二階段 BPF 想要省下的部分。
4. **尚未解釋：e1000 的 host STREAM（2511）比 veth／netkit（約 3390）低。** 已驗證不是 GSO 造成：VM1 只開回 GSO（TSO 維持關閉）後，host 模式仍約 2476 Mbit/s。暫列為已知現象，建議請 D 在 e1000 host 與 veth 模式各錄一次 flamegraph 比對。

## 2026-12-05～12-07｜E5 第二階段：掛 BPF 直接轉送

環境與量測條件同第一階段（同兩台 VM、同四項調整）。五種模式在同一次開機中依序重跑，資料夾為 `dev-e1000-bpf`（12/5）與 `dev-vmxnet3-bpf`（12/7）。

### BPF 程式

`scripts/e5/bpf/e5_redirect.bpf.c`，由 `scripts/e5/bpf/e5_bpf`（libbpf 1.3）載入，`setup_e5.sh` 新增 `veth-bpf`、`netkit-bpf` 兩種模式：

| 方向 | netkit-bpf | veth-bpf（對照組） |
| --- | --- | --- |
| 收包：網卡 → namespace | 網卡 tcx ingress，`bpf_redirect_peer` 直接送進 namespace | 同左 |
| 發包：namespace → 網卡 | netkit peer 程式（`BPF_NETKIT_PEER`），`bpf_redirect_neigh` 直接交給網卡 | veth host 端 tcx ingress，`bpf_redirect_neigh`；封包須先經過 veth 的 backlog 才會到這裡 |

veth-bpf 等同 Cilium 在 veth 模式下開啟 BPF host routing 的做法。只轉送目的地為對方 namespace 網段的 IPv4 封包，其他封包（ARP、IPv6 鄰居探索）走原本的路徑。兩種模式都先在單次試跑中以 ping 與封包計數確認流量確實走 BPF。

### 證據：backlog 計數（e1000）

`scripts/e5/backlog_e5.bt`（改寫自 D 的 E4 腳本）在 VM1 統計 10 秒內 e5h／e5c 進入 per-CPU backlog（`netif_rx`）的次數，期間跑一次 5 秒 TCP_RR。原始輸出見 [backlog.md](../results/e5/dev-e1000-bpf/backlog.md)。

| 模式 | e5h（發包） | e5c（收包） | 合計 |
| --- | ---: | ---: | ---: |
| netkit | 13037 | 13035 | 26072 |
| veth | 13363 | 13362 | 26725 |
| veth-bpf | 13051 | 35 | 13086 |
| netkit-bpf | 22 | 24 | 46 |

不掛 BPF 時兩者收、發各進一次 backlog；veth-bpf 只省下收包方向；netkit-bpf 兩個方向都跳過（−99.8%）。這是論文「netkit 跳過 backlog」的直接證據，在跨 VM 的情境下同樣成立。

### 結果

![E5 BPF 對照](../figures/e5-nic-bpf-comparison.png)

十次中位數，括號內為相對 host：

| 網卡 | 指標 | host | veth | netkit | veth-bpf | netkit-bpf |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| e1000 | TCP_RR ops/s | 2611.7 | 2456.2（−6.0%） | 2491.0（−4.6%） | 2435.7（−6.7%） | 2518.6（−3.6%） |
| e1000 | TCP_STREAM Mbit/s | 2454.6 | 3463.8（+41.1%） | 3435.6（+40.0%） | 2635.9（+7.4%） | 2476.7（+0.9%） |
| vmxnet3 | TCP_RR ops/s | 13909.0 | 13224.1（−4.9%） | 13827.5（−0.6%） | 13956.8（+0.3%） | 13996.1（+0.6%） |
| vmxnet3 | TCP_STREAM Mbit/s | 3917.3 | 3408.7（−13.0%） | 3467.1（−11.5%） | 3788.7（−3.3%） | 3829.7（−2.2%） |

完整表格（含延遲、p99、CPU）見兩個資料夾的 `summary.md`。e1000 的 STREAM 有兩次異常低值（netkit 第 6 次 194.69、veth 第 5 次 1998.6），保留未重跑，中位數不受影響，但使該列的「最大／最小」達 17.91 倍。

### 判讀

1. **vmxnet3：BPF 幾乎消除 namespace 的成本。** STREAM 與 host 的差距由 11–13% 縮小到 2–3%，RR 回到 host 水準。這重現了論文「netkit 讓容器網路追上 host」的主張。
2. **但這個改善主要來自 BPF 直接轉送，不是 netkit 本身。** veth-bpf 與 netkit-bpf 都接近 host：vmxnet3 上 netkit-bpf vs veth-bpf 為 STREAM +1.1%、RR +0.3%；e1000 上為 STREAM −6.0%、RR +3.4%，都在雜訊範圍內。backlog 計數顯示 netkit-bpf 比 veth-bpf 少進一半的 backlog，但在 VM 中單一連線的速度被虛擬網卡限制，這一半省下的時間量不出來。這回答了 proposal 的問題「虛擬網卡的成本是否蓋過 netkit 省下的時間」：在本實驗規模下，大致是。
3. **e1000：掛 BPF 後 STREAM 也與 host 相同（+0.9%），但 host 本身比轉送路徑慢。** STREAM 的高低與經過 backlog 的次數同步：兩個方向都經過（veth、netkit）約 3450，只有發包經過（veth-bpf）2636，都不經過（netkit-bpf、host）約 2470。推測經過 backlog 讓 e1000 的送出延到 softirq 批次處理，降低模擬網卡的成本；尚未驗證，可請 D 以 flamegraph 比對 netkit 與 netkit-bpf。
4. **網卡仍是最大的因素**：vmxnet3 的 RR 約為 e1000 的 5.3–5.7 倍，與第一階段相同。

### 限制

- 單一連線、綁單一 CPU；論文在 100G 實體網卡與多連線下量到的差距，在 VM 的虛擬網卡下無法重現其規模。
- BPF 程式只處理 IPv4、/24 網段，用於量測，不是完整的 CNI 資料路徑。
- 以上皆為開發資料（每次 5 秒）。正式數據（每次 10 秒、CPL0）見 [results/final/e5](../results/final/e5/README.md)，結論與開發資料一致。
