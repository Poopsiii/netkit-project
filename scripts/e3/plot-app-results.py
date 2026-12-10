import csv
from pathlib import Path
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

root = Path(__file__).resolve().parents[2]
folder = root / "results/e3-app/summary"

with (folder / "statistics.csv").open() as f:
    data = {
        (r["mode"], r["topology"], r["benchmark"], r["metric"]): r
        for r in csv.DictReader(f)
    }

colors = {"veth": "#999999", "netkit": "#B9852C"}
benchmarks = ["wrk", "redis-set", "redis-get"]
labels = ["NGINX", "Redis SET", "Redis GET"]

metrics = [
    ("rate_ops_s", "Throughput", "Operations / sec", "throughput", 1),
    ("latency_mean_us", "Mean Latency", "Latency (ms)", "mean_latency", 1000),
    ("latency_p99_us", "P99 Latency", "Latency (ms)", "p99_latency", 1000)
]

for metric, title, xlabel, filename, scale in metrics:
    fig, axes = plt.subplots(1, 2, figsize=(12, 5))
    fig.patch.set_facecolor("#FFFBF3")

    for ax, topology in zip(axes, ["same-node", "cross-node"]):
        ax.set_facecolor("#FFFBF3")

        for mode, offset in [("veth", -0.13), ("netkit", 0.13)]:
            for i, benchmark in enumerate(benchmarks):
                row = data[(mode, topology, benchmark, metric)]

                median = float(row["median"]) / scale
                low = float(row["min"]) / scale
                high = float(row["max"]) / scale

                ax.errorbar(
                    median, i + offset,
                    xerr=[[median - low], [high - median]],
                    fmt="o",
                    color=colors[mode],
                    capsize=4,
                    markersize=7,
                    label=mode if i == 0 else None
                )

        ax.set_yticks(range(3))
        ax.set_yticklabels(labels)
        ax.invert_yaxis()
        ax.set_xlim(left=0)
        ax.set_title(topology.upper(), fontweight="bold")
        ax.set_xlabel(xlabel)
        ax.grid(axis="x", alpha=0.2)
        ax.set_axisbelow(True)

        for spine in ["top", "right", "left"]:
            ax.spines[spine].set_visible(False)

        ax.legend(frameon=False)

    fig.suptitle(title, fontsize=19, fontweight="bold")
    fig.text(
        0.5, 0.025,
        "Median and min-max range | 10 repetitions per configuration",
        ha="center", fontsize=10
    )

    plt.tight_layout(rect=[0, 0.07, 1, 0.92])

    for ext in ["png", "svg"]:
        output = folder / f"{filename}.{ext}"
        fig.savefig(output, dpi=300, bbox_inches="tight")
        print(f"Saved: {output.name}")

    plt.close(fig)
