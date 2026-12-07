# E5 / cross-vm-vmxnet3 結果摘要

來源：`results/e5/dev-vmxnet3-bpf`，主機 `ubuntu-VMware-Virtual-Platform`，核心 `6.8.0-151-generic`。數值為十次量測的中位數；「A vs B」為 (A − B) / B；「最大／最小」為各模式十次中最大值除以最小值的最大者，數值越大代表越不穩定。

## throughput_mbps（Mbit/s）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_STREAM | 16384 | 1 | 3917.3 | 3408.7 | 3467.1 | 3788.7 | 3829.7 | +1.7% | +1.1% | +10.5% | 1.31× |

## rate_ops_s（ops/s）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 13909.0 | 13224.1 | 13827.5 | 13956.8 | 13996.1 | +4.6% | +0.3% | +1.2% | 1.30× |

## latency_mean_us（us）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 71.8 | 75.5 | 72.2 | 71.6 | 71.4 | -4.4% | -0.3% | -1.2% | 1.30× |

## latency_p99_us（us）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 164.5 | 154.5 | 143.5 | 137.0 | 134.0 | -7.1% | -2.2% | -6.6% | 2.25× |

## cpu_pct（%）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 8.7 | 8.9 | 8.6 | 8.6 | 8.6 | -2.6% | -0.6% | -0.7% | 1.45× |
| TCP_STREAM | 16384 | 1 | 40.0 | 26.8 | 26.9 | 26.0 | 26.9 | +0.1% | +3.7% | +0.3% | 2.09× |

