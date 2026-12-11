# E5 / cross-vm-e1000 結果摘要

來源：`results/final/e5-e1000`，主機 `ubuntu-VMware-Virtual-Platform`，核心 `6.8.0-151-generic`。數值為有效量測的中位數，未特別標示者皆有十次。「A vs B」為 (A − B) / B，「最大／最小」為各模式有效量測的最大值除以最小值的最大者。

## throughput_mbps（Mbit/s）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_STREAM | 16384 | 1 | 2476.1 | 3482.3 | 3456.1 | 2673.8 | 2462.5 | -0.8% | -7.9% | -28.7% | 35.58× |

## rate_ops_s（ops/s）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 2598.0 | 2530.6 | 2418.5 | 2455.9 | 2612.0 | -4.4% | +6.4% | +8.0% | 1.16× |

## latency_mean_us（us）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 384.8 | 395.1 | 413.2 | 407.0 | 382.7 | +4.6% | -6.0% | -7.4% | 1.16× |

## latency_p99_us（us）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 4767.0 | 4828.5 | 4744.5 | 4744.0 | 4766.0 | -1.7% | +0.5% | +0.5% | 1.05× |

## cpu_pct（%）

| workload | payload B | conns | host | veth | netkit | veth-bpf | netkit-bpf | netkit vs veth | netkit-bpf vs veth-bpf | netkit-bpf vs netkit | 最大／最小 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| TCP_RR | 64 | 1 | 1.8 | 1.9 | 1.8 | 1.8 | 1.8 | -4.1% | +0.2% | +0.9% | 1.25× |
| TCP_STREAM | 16384 | 1 | 13.2 | 21.4 | 21.1 | 15.3 | 13.7 | -1.6% | -10.8% | -35.2% | 35.79× |
