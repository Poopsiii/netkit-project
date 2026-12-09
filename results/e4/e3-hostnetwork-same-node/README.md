# E3 hostNetwork same-node observation

- Node: netkit-e3-vm1
- Target: 192.168.229.138:22065
- Both test Pods use hostNetwork on the same node.
- Route to target: local route through lo.
- Workload: TCP_STREAM, 1024-byte messages, 10 seconds.
- Profiling: whole-VM cpu-clock, 99 Hz, call stacks enabled.
- Throughput during profiling: 4351.720 Mbit/s.
- Adapter-reported CPU: 69.907%.
- Perf samples: 2030.

## Selected Children / Self percentages

| Function | Children | Self |
|---|---:|---:|
| __dev_queue_xmit | 14.29% | 0.05% |
| net_rx_action | 13.65% | 0.20% |
| process_backlog | 12.96% | 0.05% |
| loopback_xmit | 0.30% | 0.00% |

## Limits

This is one development observation, not a repeated formal benchmark.
Cilium remains installed; this is not a clean host without Cilium.
Perf covers the entire VM, including background activity and idle time.
Children percentages overlap and must not be added together.
These percentages do not measure packet counts or queue latency.
Raw perf data and intermediate stack files are kept locally.
