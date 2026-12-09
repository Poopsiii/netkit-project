# E5 / cross-vm-e1000 結果摘要

來源：`results/e5/dev-e1000-bpf`，主機 `ubuntu-VMware-Virtual-Platform`，核心 `6.8.0-151-generic`。數值為十次量測的中位數；「A vs B」為 (A − B) / B；「最大／最小」為各模式十次中最大值除以最小值的最大者，數值越大代表越不穩定。

## throughput_mbps（Mbit/s）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_STREAM | 16384 | 1 | 2454.6 | 3463.8 | 3435.6 | 2635.9 | 2476.7 | -0.8% | -6.0% | -27.9% | 17.91× |

## rate_ops_s（ops/s）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 2611.7 | 2456.2 | 2491.0 | 2435.7 | 2518.6 | +1.4% | +3.4% | +1.1% | 1.33× |

## latency_mean_us（us）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 382.5 | 407.0 | 401.5 | 410.2 | 396.9 | -1.4% | -3.2% | -1.1% | 1.33× |

## latency_p99_us（us）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 4856.0 | 4901.5 | 4873.0 | 4843.5 | 4889.0 | -0.6% | +0.9% | +0.3% | 1.07× |

## cpu_pct（%）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 1.9 | 1.9 | 1.8 | 1.9 | 1.9 | -1.5% | +0.0% | +1.5% | 1.35× |
| TCP_STREAM | 16384 | 1 | 13.4 | 21.5 | 21.4 | 15.2 | 13.6 | -0.8% | -10.2% | -36.3% | 21.36× |

