# 成員 B 作業紀錄（E2）

## 2026-12-02｜E2-1 netns 拓撲

環境：VMware Ubuntu 24.04 專題 VM，`6.8.0-151-generic`，4 vCPU／8 GB。以下為開發資料（單次 5 秒），非正式數據。

### 拓撲

`scripts/e2/setup_netns.sh {loopback|veth|netkit|down|status}`

```text
[e2-cli] e2c1 10.201.1.2 ── e2h1 10.201.1.1 [root ns 路由轉送] e2h2 10.201.2.1 ── e2c2 10.201.2.2 [e2-srv]
```

- veth 與 netkit 使用相同位址與路由，只換裝置類型。
- netkit 使用預設 `mode l3`、`policy forward`，**不掛 BPF 程式**。
- loopback 只建 `e2-srv`，client 與 server 都在其中走 `127.0.0.1`。

### 互通驗證

| 模式 | ping 10.201.2.2 | 裝置確認 |
| --- | --- | --- |
| veth | 3/3，avg 0.045 ms | — |
| netkit | 3/3，avg 0.055 ms | `e2h1`、`e2h2` 皆為 `netkit mode l3 type primary policy forward`（[截圖](../figures/e2-1-netkit-status.png)） |

### netperf 試跑（單次 5 秒，request/response 1 B，STREAM message 16384 B）

| 模式 | TCP_RR trans/s | TCP_STREAM Mbit/s |
| --- | --- | --- |
| veth | 32666.58 | 22616.76 |
| netkit（無 BPF） | 32973.47 | 22624.43 |

### backlog 路徑驗證

指令（另一終端機同時跑 `netperf -t TCP_RR -l 4`）：

```bash
sudo bpftrace -e 'tracepoint:net:netif_rx { @[str(args->name)] = count(); } interval:s:5 { exit(); }'
```

| 模式 | TCP_RR trans/s | e2h1 | e2c1 | e2h2 | e2c2 |
| --- | --- | --- | --- | --- | --- |
| veth | 31884.05 | 126882 | 126878 | 126879 | 126881 |
| netkit（無 BPF） | 31939.82 | 123750 | 123747 | 123747 | 123749 |

### 結論

- 兩種模式每個裝置每筆交易各觸發一次 `netif_rx`（≈ trans/s × 4 秒），一來一回共 4 次進入 per-CPU backlog，veth 與 netkit 相同。
- 原因（Linux 6.8 原始碼）：`netkit_xmit()` 在 `NETKIT_PASS`／預設 forward 時呼叫 `__netif_rx()`，與 veth 相同；只有 BPF 程式回傳 `NETKIT_REDIRECT` 才走 `skb_do_redirect()`。
- `bpf_redirect_peer()` 在 `skb_do_redirect()` 需通過 `skb_at_tc_ingress()`，netkit 程式位於發送路徑，無法使用；netkit 省下 backlog 的情況是 BPF 以 `bpf_redirect_neigh()` 直送實體（VM）網卡，以及網卡 tc ingress 用 `bpf_redirect_peer()` 送進 netns。此效果預計在 E5（跨 VM）量測。
- 對 E4（D）：在 E2 拓撲上 veth 與 netkit 的 backlog 計數相同是預期結果。

## 2026-12-02｜E2-2 測試矩陣（開發資料）

環境同 E2-1。以下為 B 在個人 VM 的開發資料，正式數據由 A 在量測機重跑。

### 執行方式

```bash
sudo bash scripts/e2/run_matrix.sh results/e2/dev-1202 5
python3 scripts/e2/report.py summary results/e2/dev-1202 > results/e2/dev-1202/summary.md
python3 scripts/e2/report.py sweep results/e2/dev-1202 --workload TCP_STREAM --metric throughput_mbps --by payload --output figures/e2-stream-throughput.png
python3 scripts/e2/report.py sweep results/e2/dev-1202 --workload TCP_RR --metric latency_mean_us --by payload --output figures/e2-rr-latency.png
python3 scripts/e2/report.py sweep results/e2/dev-1202 --workload TCP_CRR --metric rate_ops_s --by connections --output figures/e2-crr-rate-conns.png
```

- 矩陣：3 模式（loopback、veth、netkit 無 BPF）× 3 測試（TCP_STREAM、TCP_RR、TCP_CRR）× 8 組條件，共 72 批、每批 10 次、每次 5 秒，全部成功。
- 8 組條件：封包大小 64／256／1024／4096／16384／65536 B（1 條連線），以及 1024 B 下 4、8 條連線。沒有跑完整的 size × conns 組合，以控制時間。
- `payload_bytes`：STREAM 為每次 send 的大小（`-m`），RR／CRR 為 request＝response 大小（`-r`）。
- `cpu_pct`：量測期間整台 VM（4 vCPU）的 CPU 使用率，包含 client、server 與 softirq。
- 多連線時：吞吐與交易數為各連線加總，平均延遲取平均，`latency_p99_us` 取各連線 p99 的最大值（近似值）。
- 完整中位數表見 [summary.md](../results/e2/dev-1202/summary.md)。

### 圖

- [STREAM 吞吐對封包大小](../figures/e2-stream-throughput.png)
- [RR 平均延遲對封包大小](../figures/e2-rr-latency.png)
- [CRR 每秒連線數對並行連線數](../figures/e2-crr-rate-conns.png)

### 主要數字（十次中位數）

| 條件 | loopback | veth | netkit | netkit vs veth |
| --- | ---: | ---: | ---: | ---: |
| STREAM 1024 B，Mbit/s | 9028.7 | 2627.5 | 2555.8 | −2.7% |
| STREAM 16384 B，Mbit/s | 43199.2 | 23219.0 | 23149.2 | −0.3% |
| STREAM 65536 B，Mbit/s | 58599.1 | 49885.7 | 49757.2 | −0.3% |
| RR 64 B，trans/s | 34837.9 | 33351.1 | 33327.1 | −0.1% |
| RR 64 B，平均延遲 us | 28.7 | 29.9 | 30.0 | +0.1% |
| CRR 1024 B，1 連線，ops/s | 22767.8 | 20796.0 | 20854.8 | +0.3% |
| CRR 1024 B，4 連線，ops/s | 133546.4 | 106972.1 | 108896.8 | +1.8% |

### 判讀

1. **netkit（無 BPF）與 veth 沒有可分辨的差異。** 吞吐、交易數、平均延遲與 CPU 的中位數差距幾乎都在 ±3% 內，最大為 STREAM 256 B 的 −8.3%；min–max 帶狀範圍互相重疊。這與 E2-1 的 backlog 計數一致：沒掛 BPF 時兩者走同一條 `__netif_rx()` 路徑。
2. **跨 namespace 的成本在 STREAM 最明顯。** 同為 1 條連線，loopback 在 1024 B 為 veth／netkit 的約 3.4 倍，4096 B 約 3.3 倍，16384 B 約 1.9 倍，65536 B 縮小到約 1.2 倍。RR 與 CRR 的差距較小（RR 平均延遲多約 1–2 us，CRR 1 連線少約 9%）。
3. **4、8 條連線時 CPU 為 100%。** client 與 server 在同一台 4 vCPU 的 VM 內搶 CPU，這兩組量到的是 CPU 上限，不是資料路徑差異；8 條連線的 CRR／RR 低於 4 條也是同一原因。報告須註明。
4. **p99 波動較大。** `latency_p99_us` 的 netkit vs veth 在 ±8% 內來回，正負方向不一致，視為雜訊；結論以中位數為主。
5. **小封包 STREAM 的異常。** 64 B 時 loopback（416.5）低於 veth（479.2），單連線小封包主要受 system call 與 TCP 合併影響，差距小，正式量測時再確認。

### 對後續實驗的意義

- E2 的結果本身就是 ablation：只把 veth 換成 netkit、不改資料路徑，效能不會變；netkit 的好處必須搭配 BPF 轉送才會出現。
- E5 在兩台 VM 間掛 BPF（netkit `bpf_redirect_neigh()` 直送網卡、網卡 tc ingress `bpf_redirect_peer()`），才是驗證 netkit 跳過 backlog 的實驗。
- 若時間允許，可在 E2 加一個「veth＋tc BPF」與「netkit＋BPF」模式，但兩者在同一台 VM 內都只省下一次 backlog，預期差異仍小。
