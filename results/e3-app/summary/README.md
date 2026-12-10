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

---

## Official Benchmark Instructions (Member A)

### 1. Purpose

The existing results were collected on Member E's
development machine for implementation verification.

Member A should repeat all four configurations on
the team's designated measurement machine to obtain
the official experimental results.

### 2. Environment

- VMware Workstation
- Ubuntu 24.04, Linux Kernel 6.8
- K3s and Cilium
- Same-node: 1 VM, 4 vCPU, 8 GB RAM
- Cross-node: 2 VMs, 4 vCPU and 4 GB RAM each
- Use the Kubernetes environment provided by Member C.
- Keep the host plugged in and close background applications.
- Use consistent VM and network settings when comparing
  veth and netkit within the same topology.

### 3. Download the Benchmark

```bash
cd ~/netkit-project
git fetch origin
git switch feature/e3-app-benchmark
git pull --ff-only origin feature/e3-app-benchmark
```

### 4. Verify the Environment

```bash
export KUBECONFIG="$HOME/.kube/config"

kubectl get nodes
cilium status
cilium config view | grep datapath-mode
```

Ensure all required nodes are Ready and Cilium is healthy.

Switch to the corresponding Cilium datapath mode using
Member C's environment setup or prepared snapshots
before each benchmark.

The benchmark script does not switch the datapath mode
automatically.

### 5. Run All Four Configurations

Execute all commands on node1.

#### Test 1: veth Same-node

```bash
bash scripts/e3/app-benchmark.sh veth node1 node1
```

#### Test 2: netkit Same-node

```bash
bash scripts/e3/app-benchmark.sh netkit node1 node1
```

#### Test 3: veth Cross-node

```bash
bash scripts/e3/app-benchmark.sh veth node1 node2
```

#### Test 4: netkit Cross-node

```bash
bash scripts/e3/app-benchmark.sh netkit node1 node2
```

Each configuration automatically performs:

- NGINX HTTP benchmark: 10 repetitions
- Redis SET benchmark: 10 repetitions
- Redis GET benchmark: 10 repetitions

Total: 4 configurations x 3 workloads x 10 repetitions
= 120 benchmark runs.

The script handles application deployment, warm-up,
benchmark execution, result collection and cleanup.

No manual NGINX or Redis deployment is required.

### 6. Verify Completion

Each benchmark should finish with a Completed message.

Check the generated result directories:

```bash
ls -lt results/e3-app/
```

Each completed directory must contain:

- wrk.csv
- redis-set.csv
- redis-get.csv
- COMPLETE

Keep all raw outputs and environment records.

Exclude incomplete and preliminary runs.

### 7. Deliverables to Member E

Provide the four newly generated completed directories:

- veth_same-node_*
- netkit_same-node_*
- veth_cross-node_*
- netkit_cross-node_*

Upload the new results to GitHub or send them directly
to Member E.

Do not overwrite the existing development results.

Member E will calculate the official statistics,
generate the figures and update the final presentation.

