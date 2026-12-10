# E3-5 Application Benchmark

## Objective

Evaluate whether Netkit's network-layer optimization
improves real-world application performance.

## Experimental Environment

- VMware Workstation
- Ubuntu 24.04
- Linux Kernel 6.8
- K3s v1.37.2+k3s1
- Cilium v1.20.5
- Network modes: veth and netkit
- Topologies: same-node and cross-node

## Methodology

Applications:
- NGINX: HTTP requests using wrk
- Redis: GET and SET using redis-benchmark

Each workload was repeated 10 times under each
network configuration, resulting in 120 benchmark runs.

Metrics:
- Throughput
- Mean latency
- P99 latency

Results are summarized using the median, minimum,
maximum, standard deviation and coefficient of variation.

## Results

### Throughput (requests or operations per second)

| Workload | veth Same | Netkit Same | veth Cross | Netkit Cross |
|---|---:|---:|---:|---:|
| NGINX | 37401.92 | 38537.04 | 12936.69 | 11506.22 |
| Redis SET | 54398.57 | 53621.00 | 9942.83 | 8936.81 |
| Redis GET | 49542.61 | 61881.29 | 10301.32 | 8079.57 |

### Performance Figures

![Throughput](throughput.png)

![Mean Latency](mean_latency.png)

![P99 Latency](p99_latency.png)

Points represent medians. Horizontal lines represent
minimum-to-maximum ranges, not confidence intervals.

## Key Findings

- Same-node NGINX throughput improved by approximately 3.03%.
- Same-node Redis GET throughput improved by approximately 24.91%.
- Same-node Redis SET throughput decreased by approximately 1.43%.
- Cross-node throughput decreased by approximately 10-22%
  with netkit across all three workloads.
- Application-level benefits depend on workload and environment.

## Limitations

The benchmarks were performed inside virtual machines.
Virtual networking overhead, CPU scheduling, background
workloads and resource contention may affect the results.

The same-node and cross-node experiments used different
VM memory configurations. Comparisons should therefore
focus on veth versus netkit within each topology.

The two network modes were tested at different times.
The observed differences are descriptive results and
do not establish statistical significance or causality.

## Reproduction

Run the benchmark on the corresponding Cilium datapath mode:

    bash scripts/e3/app-benchmark.sh veth node1 node1
    bash scripts/e3/app-benchmark.sh netkit node1 node1
    bash scripts/e3/app-benchmark.sh veth node1 node2
    bash scripts/e3/app-benchmark.sh netkit node1 node2

Generate figures from statistics.csv:

    python3 scripts/e3/plot-app-results.py

Only completed formal benchmark runs are included.
Interrupted runs and preliminary tests are excluded.
