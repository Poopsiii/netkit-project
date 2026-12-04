# E5 backlog 計數（e1000，2026-12-05）

在 VM1（client）執行 `scripts/e5/backlog_e5.bt`，統計 10 秒內 e5h／e5c 呼叫 `netif_rx`（進入 per-CPU backlog）的次數。統計期間跑一次 5 秒的 `TCP_RR` 64 B（`-T 1,1`）。兩台 VM 皆設定為同一模式。

| 模式 | netperf trans/s | e5h（發包：namespace → 外） | e5c（收包：外 → namespace） | 合計 |
| --- | ---: | ---: | ---: | ---: |
| netkit | 2600.36 | 13037 | 13035 | 26072 |
| veth | 2663.09 | 13363 | 13362 | 26725 |
| netkit-bpf | 2678.27 | 22 | 24 | 46 |
| veth-bpf | 2600.74 | 13051 | 35 | 13086 |

- 不掛 BPF 時，netkit 與 veth 每個封包在收、發兩個方向各進一次 backlog（約 2600 trans/s × 5 秒 ≈ 13000）。
- veth-bpf：收包被網卡上的 `bpf_redirect_peer` 直接送進 namespace，e5c 降到 35；發包仍須經過 veth，e5h 不變。
- netkit-bpf：收、發都由 BPF 直接轉送，合計由 26072 降到 46（−99.8%）。剩下的少量計數為不符合轉送條件、走一般路徑的封包。
