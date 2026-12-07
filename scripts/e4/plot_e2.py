import re
from pathlib import Path
import matplotlib.pyplot as plt

source = Path("results/e4/dev")
output = Path("figures/e4")
output.mkdir(parents=True, exist_ok=True)

modes = ["veth", "netkit"]
devices = ["e2h1", "e2c1", "e2h2", "e2c2"]
normalized = {}
histograms = {}

for mode in modes:
    text = (source / f"{mode}-backlog.txt").read_text()
    counts = dict(re.findall(r"@by_device\[([^]]+)\]:\s*(\d+)", text))

    raw = (source / f"{mode}-backlog-netperf.txt").read_text()
    rows = [
        line.split() for line in raw.splitlines()
        if len(line.split()) == 6
        and all(re.fullmatch(r"\d+(?:\.\d+)?", x) for x in line.split())
    ]
    if len(rows) != 1:
        raise ValueError(f"{mode}: cannot identify netperf result")

    seconds, rate = map(float, rows[0][-2:])
    transactions = seconds * rate
    normalized[mode] = [
        int(counts[device]) / transactions for device in devices
    ]

    latency = (source / f"{mode}-latency.txt").read_text()
    buckets = {}

    for line in latency.splitlines():
        match = re.match(r"\s*(\[[^|]+?[\])])\s+(\d+)\s+\|", line)
        if match:
            buckets[match.group(1)] = int(match.group(2))

    samples = {int(x) for x in re.findall(r"@samples:\s*(\d+)", latency)}
    if len(samples) != 1 or sum(buckets.values()) != next(iter(samples)):
        raise ValueError(f"{mode}: histogram sample count mismatch")
    histograms[mode] = buckets

fig, ax = plt.subplots(figsize=(7, 4))
x = list(range(len(devices)))
for offset, mode in zip([-0.18, 0.18], modes):
    ax.bar(
        [i + offset for i in x], normalized[mode],
        width=0.36, label=mode
    )
ax.set_xticks(x, devices)
ax.set_ylabel("netif_rx events / TCP_RR transaction")
ax.set_title("E2 development baseline: no BPF redirect")
ax.legend()
fig.tight_layout()
fig.savefig(output / "e2-backlog-normalized.png", dpi=180)
plt.close(fig)

labels = list(histograms["veth"])
if set(labels) != set(histograms["netkit"]):
    raise ValueError("Histogram buckets differ")

fig, ax = plt.subplots(figsize=(10, 4))
for offset, mode in zip([-0.18, 0.18], modes):
    counts = histograms[mode]
    total = sum(counts.values())
    percentages = [100 * counts[label] / total for label in labels]
    ax.bar(
        [i + offset for i in range(len(labels))],
        percentages, width=0.36, label=mode
    )
ax.set_xticks(range(len(labels)), labels, rotation=45, ha="right")
ax.set_yscale("symlog", linthresh=0.001)
ax.set_ylabel("Samples (%) — symlog scale")
ax.set_xlabel("Hook interval bucket (integer microseconds)")
ax.set_title("E2 exploratory hook intervals — not validated queue latency")
ax.legend()
fig.tight_layout()
fig.savefig(output / "e2-hook-interval.png", dpi=180)
plt.close(fig)

for mode in modes:
    print(f"{mode}: total netif_rx/transaction = {sum(normalized[mode]):.4f}")
print(f"Saved plots to {output}")
