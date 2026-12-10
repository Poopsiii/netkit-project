# E2 單 VM 正式量測

成員 A 於 2026-12-09 在 VMware 的 Ubuntu 24.04、Linux 6.8、4 vCPU、8 GB RAM、ULM 環境量測 loopback、veth 與 netkit。原始批共 72 份 CSV，每個條件量測 10 次，每次 10 秒。完整環境見 [環境紀錄](environment.txt)。

報告以原始批為主。Windows 在台北時間 20:42:58 至 20:43:00 進入待機，與 [veth／TCP_STREAM／4096 B／單連線](veth_TCP_STREAM_4096B_1c.csv)的第 1 次量測重疊。原始 CSV 保留全部 10 次，摘要排除該次的所有指標，圖表也排除該次，該組有效樣本為 9 次。veth 吞吐中位數由 2867.63 更新為 2875.27 Mbit/s；同條件 netkit 中位數為 3073.94 Mbit/s，約高 6.9%。其餘各組採用原始 10 次。

12/10 的[單組補跑](../../e2/e14-repeat-4096-qrAVHd/veth_TCP_STREAM_4096B_1c.csv)吞吐中位數為 496.74 Mbit/s。[同條件三模式對照](../../e2/e14-control-4096-61idQP/)的 loopback、veth、netkit 中位數分別為 1120.99、505.22、496.69 Mbit/s，三者都低於原始批，且期間無新的 Windows 待機事件。共同降速原因尚未定位，這兩批保留供追查，正式摘要僅使用原始批的有效樣本。

- [統計摘要](summary.md)
- [TCP_STREAM 吞吐量](e2-stream-throughput.png)
- [TCP_RR 平均延遲](e2-rr-latency.png)
- [TCP_CRR 交易速率](e2-crr-rate-conns.png)

在專題 Ubuntu VM 的 repo 根目錄執行下列指令可重建摘要與圖表。

```bash
data=results/final/e2
exclude=veth_TCP_STREAM_4096B_1c.csv:1
python3 scripts/e2/report.py summary "$data" --exclude-run "$exclude" > "$data/summary.md"
python3 scripts/e2/report.py sweep "$data" --exclude-run "$exclude" --workload TCP_STREAM --metric throughput_mbps --by payload --output "$data/e2-stream-throughput.png"
python3 scripts/e2/report.py sweep "$data" --exclude-run "$exclude" --workload TCP_RR --metric latency_mean_us --by payload --output "$data/e2-rr-latency.png"
python3 scripts/e2/report.py sweep "$data" --exclude-run "$exclude" --workload TCP_CRR --metric rate_ops_s --by connections --output "$data/e2-crr-rate-conns.png"
```
