# E5 / cross-vm-e1000 結果摘要

來源：`results/e5/dev-e1000-nohv`，主機 `ubuntu-VMware-Virtual-Platform`，核心 `6.8.0-151-generic`。數值為十次量測的中位數；「netkit vs veth」為 (netkit − veth) / veth；「最大／最小」為各模式十次中最大值除以最小值的最大者，數值越大代表越不穩定。

## throughput_mbps（Mbit/s）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_STREAM | 16384 | 1 | 1068.7 | 1718.6 | 1530.6 | -10.9% | 57.57× |

## rate_ops_s（ops/s）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 2661.2 | 2517.4 | 2631.6 | +4.5% | 1.27× |

## latency_mean_us（us）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 375.4 | 397.1 | 380.0 | -4.3% | 1.27× |

## latency_p99_us（us）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 4848.0 | 4791.5 | 4844.5 | +1.1% | 1.07× |

## cpu_pct（%）

| workload | payload B | conns | host | veth | netkit | netkit vs veth | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 2.1 | 1.9 | 2.0 | +1.4% | 3.48× |
| TCP_STREAM | 16384 | 1 | 2.3 | 1.3 | 3.1 | +131.1% | 57.56× |

