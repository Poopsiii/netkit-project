# E5 / cross-vm-e1000 結果摘要

來源：`results/e5/dev-e1000-v2`，主機 `ubuntu-VMware-Virtual-Platform`，核心 `6.8.0-151-generic`。數值為十次量測的中位數；「netkit vs veth」為 (netkit − veth) / veth；「最大／最小」為各模式十次中最大值除以最小值的最大者，數值越大代表越不穩定。

## throughput_mbps（Mbit/s）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_STREAM | 16384 | 1 | 2003.1 | 1947.8 | 1953.5 | +0.3% | 2.02× |

## rate_ops_s（ops/s）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 2502.8 | 2413.6 | 2403.8 | -0.4% | 1.20× |

## latency_mean_us（us）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 399.4 | 414.0 | 415.8 | +0.5% | 1.20× |

## latency_p99_us（us）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 4770.0 | 4780.5 | 4764.0 | -0.3% | 1.06× |

## cpu_pct（%）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 1.7 | 1.9 | 1.9 | +0.1% | 1.46× |
| TCP_STREAM | 16384 | 1 | 23.8 | 24.7 | 24.8 | +0.3% | 5.45× |

