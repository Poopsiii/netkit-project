# F2/F3：E3 netperf，veth 第二輪（5 次）

**結論：第二輪 veth 和第一輪的差距在 1–3% 以內，hostNetwork 也在 2.5% 以內。補做期間沒有隨時間漂移，veth 和 netkit 的比較成立。**

三批的比較與判讀見 [補做實驗結果報告](../README.md#f2f3e3-netperf-在乾淨叢集重跑)。

- 時間：2026-12-16 15:37–16:10 UTC，git `2b73c8f`。兩台 VM 都從快照 `k3s-no-cni` 重新安裝 Cilium veth。主機環境見 `environment-host.txt`（CPL0）。
- 指令：
  ```bash
  script -q -f -T $out/logs/run.timing -c "sudo REPS=5 bash scripts/followup/f23_e3_netperf.sh $out veth" $out/logs/run.log
  ```

| 測試 | hostNetwork | veth | 差距 | veth 第一輪 |
| --- | ---: | ---: | ---: | ---: |
| 跨節點 STREAM 1024 B（Mbit/s） | 2047.5 | 2200.5 | +7.5% | 2184.4 |
| 跨節點 RR 64 B（次/秒） | 2476.4 | 2625.5 | +6.0% | 2596.7 |
| 跨節點 CRR 64 B（次/秒） | 642.5 | 613.4 | −4.5% | 633.6 |
| 同節點 RR 64 B（次/秒） | 26188.6 | 27491.0 | +5.0% | 27365.7 |
| 同節點 CRR 64 B（次/秒） | 13844.1 | 9023.1 | −34.8% | 8987.2 |

veth 跨節點 STREAM 每次有 20–181 次本機重傳，和第一輪相同；hostNetwork 都是 0。
