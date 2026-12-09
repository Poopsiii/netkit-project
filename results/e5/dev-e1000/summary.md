# E5 / cross-vm-e1000 結果摘要

來源：`results/e5/dev-e1000`，主機 `ubuntu-VMware-Virtual-Platform`，核心 `6.8.0-151-generic`。數值為十次量測的中位數；「netkit vs veth」為 (netkit − veth) / veth；「最大／最小」為各模式十次中最大值除以最小值的最大者，數值越大代表越不穩定。

## throughput_mbps（Mbit/s）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_STREAM | 16384 | 1 | 1532.8 | 787.7 | 786.0 | -0.2% | 67.85× |

## rate_ops_s（ops/s）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 1905.8 | 1869.4 | 1902.6 | +1.8% | 1.11× |

## latency_mean_us（us）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 524.2 | 534.5 | 525.2 | -1.7% | 1.11× |

## latency_p99_us（us）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 5571.5 | 5725.0 | 4947.5 | -13.6% | 1.25× |

## cpu_pct（%）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 1.9 | 1.9 | 2.2 | +14.5% | 1.86× |
| TCP_STREAM | 16384 | 1 | 4.1 | 2.0 | 1.0 | -50.4% | 104.12× |

