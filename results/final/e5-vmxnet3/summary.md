# E5 / cross-vm-vmxnet3 結果摘要

來源：`results/final/e5-vmxnet3`，主機 `ubuntu-VMware-Virtual-Platform`，核心 `6.8.0-151-generic`。數值為有效量測的中位數，未特別標示者皆有十次。「A vs B」為 (A − B) / B，「最大／最小」為各模式有效量測的最大值除以最小值的最大者。

## throughput_mbps（Mbit/s）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_STREAM | 16384 | 1 | 3893.1 | 3395.4 | 3396.4 | 3743.0 | 3681.6 | +0.0% | -1.6% | +8.4% | 1.33× |

## rate_ops_s（ops/s）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 14092.0 | 13230.1 | 13670.0 | 13965.1 | 14160.5 | +3.3% | +1.4% | +3.6% | 1.08× |

## latency_mean_us（us）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 70.9 | 75.5 | 73.1 | 71.5 | 70.5 | -3.2% | -1.4% | -3.5% | 1.08× |

## latency_p99_us（us）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 154.5 | 149.0 | 148.0 | 140.5 | 136.5 | -0.7% | -2.8% | -7.8% | 1.43× |

## cpu_pct（%）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 8.6 | 8.9 | 8.9 | 8.9 | 8.9 | -0.4% | +0.1% | -0.1% | 1.97× |
| TCP_STREAM | 16384 | 1 | 26.9 | 26.8 | 26.8 | 26.9 | 27.0 | +0.0% | +0.5% | +0.7% | 1.09× |
