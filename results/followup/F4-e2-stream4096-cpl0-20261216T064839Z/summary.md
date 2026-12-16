# E2 / same-vm 結果摘要

來源：`results/followup/F4-e2-stream4096-cpl0-20261216T064839Z`，主機 `ubuntu-VMware-Virtual-Platform`，核心 `6.8.0-151-generic`。數值為有效量測的中位數，未特別標示者皆有十次。「A vs B」為 (A − B) / B，「最大／最小」為各模式有效量測的最大值除以最小值的最大者。

## throughput_mbps（Mbit/s）

| workload | payload B | conns | loopback | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_STREAM | 4096 | 1 | 50937.0 | 9419.4 | 9553.2 | +1.4% | 1.06× |

## cpu_pct（%）

| workload | payload B | conns | loopback | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_STREAM | 4096 | 1 | 29.1 | 34.8 | 34.9 | +0.3% | 1.10× |
