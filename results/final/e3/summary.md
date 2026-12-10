# E3-4 正式量測摘要

每組十次。每格為十次重複的中位數／nearest-rank p99。十次時，p99 為最大觀測值。
延遲指標 `latency_p99_us` 是 netperf 單次量測的請求 p99，表格再彙整十次觀測。

跨節點 TCP_STREAM 的三種模式在原始與補跑中均有明顯波動。下表保留原始批次統計，跨節點吞吐的範圍與限制見 [補跑與驗收說明](README.md)。

## same-node

| 測試 | 指標 | 單位 | hostNetwork | veth | netkit |
| --- | --- | --- | ---: | ---: | ---: |
| TCP_STREAM | throughput_mbps | Mbit/s | 3695 / 3758 | 1058 / 1083 | 1032 / 1040 |
| TCP_STREAM | cpu_pct | % | 33.48 / 50.06 | 34.27 / 36.02 | 34.83 / 39.45 |
| TCP_RR | rate_ops_s | ops/s | 6481 / 7126 | 6250 / 6510 | 6693 / 6918 |
| TCP_RR | latency_mean_us | us | 154.1 / 169.4 | 159.8 / 188.2 | 149.2 / 150.3 |
| TCP_RR | latency_p99_us | us | 297.5 / 463 | 372.5 / 659 | 291.5 / 301 |
| TCP_RR | cpu_pct | % | 5.774 / 8.815 | 6.024 / 8.754 | 5.58 / 6.404 |
| TCP_CRR | rate_ops_s | ops/s | 4094 / 4272 | 1239 / 1264 | 1271 / 1277 |
| TCP_CRR | latency_mean_us | us | 244 / 271.4 | 806.6 / 915.7 | 786.8 / 795.7 |
| TCP_CRR | latency_p99_us | us | 477 / 658 | 1300 / 1922 | 1239 / 1283 |
| TCP_CRR | cpu_pct | % | 7.259 / 8.001 | 21.73 / 22.7 | 21.85 / 22.99 |

## cross-node

| 測試 | 指標 | 單位 | hostNetwork | veth | netkit |
| --- | --- | --- | ---: | ---: | ---: |
| TCP_STREAM | throughput_mbps | Mbit/s | 2288 / 2399 | 430.2 / 2477 | 2392 / 2456 |
| TCP_STREAM | cpu_pct | % | 37.76 / 38.16 | 28.15 / 32.46 | 37.6 / 38.22 |
| TCP_RR | rate_ops_s | ops/s | 1714 / 1742 | 1712 / 1723 | 1648 / 1657 |
| TCP_RR | latency_mean_us | us | 583 / 592 | 583.7 / 588.9 | 606.5 / 609.7 |
| TCP_RR | latency_p99_us | us | 2546 / 2654 | 2648 / 2746 | 2855 / 2968 |
| TCP_RR | cpu_pct | % | 3.938 / 4.706 | 3.629 / 4.696 | 2.17 / 2.929 |
| TCP_CRR | rate_ops_s | ops/s | 404.5 / 416.1 | 345.3 / 346.6 | 360.9 / 365.6 |
| TCP_CRR | latency_mean_us | us | 2471 / 2637 | 2895 / 2902 | 2769 / 2795 |
| TCP_CRR | latency_p99_us | us | 8245 / 8475 | 7670 / 8000 | 1.109e+04 / 1.192e+04 |
| TCP_CRR | cpu_pct | % | 4.524 / 11.43 | 10.37 / 10.76 | 8.603 / 9.093 |
