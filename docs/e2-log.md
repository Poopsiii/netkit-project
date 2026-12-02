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
