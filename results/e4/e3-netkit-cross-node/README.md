# E3 netkit cross-node: VM1 sender observation

## Setup
- Client node: netkit-e3-vm1, 192.168.229.138.
- Server node: netkit-e3-vm2, 192.168.229.139.
- Client Pod: 10.42.0.42; server Pod: 10.42.1.131.
- TCP_STREAM, 1024-byte messages, 10 seconds.
- Perf: whole VM1, cpu-clock, 99 Hz, call stacks.
- Kernel: 6.8.0-151-generic.

## Perf observation
- Throughput during profiling: 1292.180 Mbit/s.
- Adapter-reported CPU: 78.509%.
- Samples: 2016.
- __dev_queue_xmit Children: 31.70%.
- netkit_xmit Children: 29.12%.
- __bpf_redirect_neigh Children: 27.63%.
- e1000_xmit_frame Children / Self: 26.88% / 25.50%.
- net_rx_action Children: 20.39%.
- process_backlog Children: 0.15%.

## netif_rx observation
Idle and loaded traces count all VM1 netif_rx events by device name.
They include background traffic and possibly identical names in different
network namespaces. They are not flow-specific packet counts.

The selected client endpoint is 1050, interface lxcc796af741d22.
No matching device entry appeared in these trace windows.
Its recorded link counters did not change during the verification run;
therefore those counters do not independently validate the test flow.

A separate ens33 counter check recorded TX increasing from 4398094992
to 4760657094 bytes, while netperf reported 276.670 Mbit/s.
This supports cross-VM traffic during that separate check, but does not
validate skb-by-skb pairing or prove all test packets bypassed backlog.

## Limits
Single-run development observations, not formal performance statistics.
Throughput varied substantially across runs.
Perf and tracing were performed in separate runs.
Children percentages overlap and cannot be added.
Whole-VM samples include idle time and unrelated activity.
This captures only VM1; VM2 receive-side profiling is not included.
No queue latency was measured.
Raw perf.data, perf.script and folded.txt remain local.
