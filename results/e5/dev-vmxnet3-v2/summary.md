# E5 / cross-vm-vmxnet3 結果摘要

來源：`results/e5/dev-vmxnet3-v2`，主機 `ubuntu-VMware-Virtual-Platform`，核心 `6.8.0-151-generic`。數值為十次量測的中位數；「netkit vs veth」為 (netkit − veth) / veth；「最大／最小」為各模式十次中最大值除以最小值的最大者，數值越大代表越不穩定。

## throughput_mbps（Mbit/s）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_STREAM | 16384 | 1 | 3965.3 | 3554.9 | 3397.3 | -4.4% | 1.21× |

## rate_ops_s（ops/s）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 13227.0 | 12991.9 | 13363.0 | +2.9% | 1.14× |

## latency_mean_us（us）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 75.5 | 76.9 | 74.8 | -2.8% | 1.14× |

## latency_p99_us（us）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 143.0 | 147.0 | 144.5 | -1.7% | 1.27× |

## cpu_pct（%）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 9.0 | 9.1 | 8.0 | -11.6% | 1.38× |
| TCP_STREAM | 16384 | 1 | 27.2 | 26.9 | 26.9 | +0.1% | 1.09× |

