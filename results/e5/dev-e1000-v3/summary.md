# E5 / cross-vm-e1000 結果摘要

來源：`results/e5/dev-e1000-v3`，主機 `ubuntu-VMware-Virtual-Platform`，核心 `6.8.0-151-generic`。數值為十次量測的中位數；「netkit vs veth」為 (netkit − veth) / veth；「最大／最小」為各模式十次中最大值除以最小值的最大者，數值越大代表越不穩定。

## throughput_mbps（Mbit/s）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_STREAM | 16384 | 1 | 2510.9 | 3394.7 | 3374.5 | -0.6% | 1.05× |

## rate_ops_s（ops/s）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 2503.9 | 2401.5 | 2522.0 | +5.0% | 1.19× |

## latency_mean_us（us）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 399.2 | 416.3 | 396.2 | -4.8% | 1.19× |

## latency_p99_us（us）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 4805.5 | 4748.5 | 4851.0 | +2.2% | 1.06× |

## cpu_pct（%）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 1.8 | 1.8 | 1.8 | -2.8% | 1.27× |
| TCP_STREAM | 16384 | 1 | 14.5 | 22.5 | 22.2 | -1.0% | 1.05× |

