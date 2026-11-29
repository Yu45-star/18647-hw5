#!/usr/bin/env python3
"""HW5 Part 3 -- analysis of autotuning and final results.

  analyze.py tune <tune_dir>    per-stage tables (1-level sweep, 2-level B1 x B2
                                grid, unrolling, OpenMP schedule x threads) and a
                                supplementary figure <tune_dir>/tuning.pdf
  analyze.py final <final_dir>  summary.csv, plots/plot-part3.pdf and
                                plots/plot-part3-data.csv (template "Data" layout)

Everything is recomputed from raw.csv. Python 3.9+ / pandas 2.x-3.x.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
PLOTS = ROOT / "plots"
GEN_DIR = ROOT / "part3" / "src" / "generated"


def load_raw(run_dir: Path) -> pd.DataFrame:
    path = run_dir / "raw.csv"
    if not path.exists():
        sys.exit(f"error: {path} not found")
    df = pd.read_csv(path)
    if df.empty:
        sys.exit("error: raw.csv has no samples")
    if (df["correct"] != 1).any():
        sys.exit("error: some samples failed validation")
    fail = run_dir / "failures.csv"
    if fail.exists() and len(pd.read_csv(fail)) > 0:
        print(f"warning: {fail} lists failed jobs", file=sys.stderr)
    return df


def geomean(xs) -> float:
    xs = list(xs)
    return math.exp(sum(math.log(x) for x in xs) / len(xs))


def stage_table(df: pd.DataFrame, stage: str) -> pd.DataFrame:
    d = df[df["stage"] == stage]
    t = d.pivot_table(index="kernel_id", columns="n", values="bandwidth_gbps", aggfunc="median")
    t.columns = [f"GB/s n={c}" for c in t.columns]
    t["geomean GB/s"] = t.apply(geomean, axis=1)
    return t.sort_values("geomean GB/s", ascending=False)


# ----------------------------------------------------------------------- tune
def cmd_tune(run_dir: Path) -> None:
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    df = load_raw(run_dir)
    sel = json.loads((run_dir / "selection.json").read_text())
    pd.set_option("display.width", 200)
    out = []
    for stage, title in [("A", "Stage A: 1-level tiling (4 loops), plus untiled baseline"),
                         ("B", "Stage B: 2-level tiling (6 loops)"),
                         ("C", "Stage C: unrolling of the innermost loop"),
                         ("D", "Stage D: OpenMP schedule x threads")]:
        if (df["stage"] == stage).any():
            t = stage_table(df, stage)
            print(f"\n== {title}\n{t.round(3).to_string()}")
            t.insert(0, "stage", stage)
            out.append(t)
    pd.concat(out).to_csv(run_dir / "tune_summary.csv")

    b = df[df["stage"] == "B"]
    grid = b.groupby(["b1", "b2", "n"])["bandwidth_gbps"].median().groupby(["b1", "b2"]).apply(geomean).unstack("b2")
    print("\n== 2-level grid: geomean of median GB/s (rows B1, columns B2)\n" + grid.round(2).to_string())
    a = df[(df["stage"] == "A") & (df["levels"] == 1)]
    l1 = a.groupby(["b1", "n"])["bandwidth_gbps"].median().groupby("b1").apply(geomean)
    base = sel.get("baseline_score")
    print(f"\nbaseline (untiled) geomean {base:.3f} GB/s; best 1-level {l1.max():.3f} (B1={l1.idxmax()}); "
          f"best 2-level {grid.max().max():.3f}")

    fig, axes = plt.subplots(1, 3, figsize=(16, 5))
    ax = axes[0]
    ax.plot(range(len(l1)), l1.values, marker="o", label="1-level tiling")
    ax.axhline(base, color="gray", linestyle=":", label="untiled baseline")
    ax.set_xticks(range(len(l1)))
    ax.set_xticklabels([str(x) for x in l1.index])
    ax.set_xlabel("Block size B1")
    ax.set_ylabel("Geomean of median GB/s over tuning sizes")
    ax.set_title("1-level tiling")
    ax.legend(frameon=False)
    ax = axes[1]
    im = ax.imshow(grid.values, cmap="viridis", aspect="auto")
    ax.set_xticks(range(len(grid.columns)))
    ax.set_xticklabels([str(int(c)) for c in grid.columns])
    ax.set_yticks(range(len(grid.index)))
    ax.set_yticklabels([str(int(i)) for i in grid.index])
    ax.set_xlabel("Inner block B2")
    ax.set_ylabel("Outer block B1")
    ax.set_title("2-level tiling: geomean GB/s")
    for i in range(grid.shape[0]):
        for j in range(grid.shape[1]):
            v = grid.values[i, j]
            if v == v:
                ax.text(j, i, f"{v:.1f}", ha="center", va="center", color="white", fontsize=9)
    fig.colorbar(im, ax=ax)
    ax = axes[2]
    d = df[df["stage"] == "D"]
    if not d.empty:
        d = d.assign(sched=d["omp"])
        sc = d.groupby(["sched", "threads", "n"])["bandwidth_gbps"].median().groupby(["sched", "threads"]).apply(geomean)
        for s in sc.index.get_level_values(0).unique():
            ax.plot(sc[s].index, sc[s].values, marker="o", label=s)
        ax.set_xlabel("OpenMP threads (one socket)")
        ax.set_ylabel("Geomean of median GB/s")
        ax.set_title("OpenMP schedule scaling")
        ax.legend(frameon=False)
    fig.suptitle(f"Part 3 autotuning (sizes {sel['tuning_sizes']}); supplementary figure", fontsize=13)
    fig.tight_layout()
    fig.savefig(run_dir / "tuning.pdf")
    print(f"\nwrote {run_dir / 'tune_summary.csv'}\nwrote {run_dir / 'tuning.pdf'}")


# ---------------------------------------------------------------------- final
def describe(d: dict) -> str:
    if d["levels"] == 1:
        s = f"1-level tiling B={d['b1']}"
    else:
        s = f"2-level tiling {d['b1']}/{d['b2']}"
    if int(d["unroll"]) > 1:
        s += f", unroll {d['unroll']}" + (" (pragma)" if d["unroll_mode"] == "pragma" else "")
    return s


def cmd_final(run_dir: Path, out_pdf: Path, gen_dir: Path, cpu_label: str) -> None:
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from matplotlib.ticker import FixedLocator, FuncFormatter, NullLocator

    df = load_raw(run_dir)
    sel = json.loads((gen_dir / "selection.json").read_text())
    summ = df.groupby(["kernel_id", "threads", "n"]).agg(
        samples=("bandwidth_gbps", "size"), median_time_s=("time_per_call_seconds", "median"),
        median_gbps=("bandwidth_gbps", "median"), min_gbps=("bandwidth_gbps", "min"),
        max_gbps=("bandwidth_gbps", "max"), max_threads_observed=("max_threads_observed", "max")).reset_index()
    bt = summ[summ["kernel_id"] == "baseline_naive"].set_index("n")["median_time_s"]
    summ["speedup_vs_baseline"] = [bt.get(n, float("nan")) / t for n, t in zip(summ["n"], summ["median_time_s"])]
    summ.to_csv(run_dir / "summary.csv", index=False)

    labels = {"baseline_naive": "Baseline: naive double loop, GCC -O3 -march=native (1 thread)",
              "best_1level": f"Best {describe(sel['best_1level'])} (1 thread)",
              "best_2level": f"Best {describe(sel['best_2level'])} (1 thread)",
              "best_serial": f"Best serial: {describe(sel['best_serial'])} (1 thread)",
              "mkl": "Intel MKL mkl_domatcopy (1 thread)"}
    for k in summ["kernel_id"].unique():
        if k.startswith("best_omp"):
            t = k.rsplit("_t", 1)[-1]
            labels[k] = f"OpenMP {sel['best_omp']['omp']}: {describe(sel['best_omp'])} ({t} threads)"
        if k == "mkl_par":
            t = int(summ.loc[summ["kernel_id"] == k, "threads"].iloc[0])
            labels[k] = f"Intel MKL mkl_domatcopy ({t} threads)"
    order = ["baseline_naive", "best_1level", "best_2level", "best_serial"] + \
            sorted(k for k in summ["kernel_id"].unique() if k.startswith("best_omp")) + ["mkl", "mkl_par"]
    methods = [m for m in order if m in set(summ["kernel_id"])]
    sizes = sorted(summ["n"].unique())

    data = summ.pivot_table(index="n", columns="kernel_id", values="median_gbps")[methods]
    data_csv = out_pdf.with_name(out_pdf.stem + "-data.csv")
    PLOTS.mkdir(parents=True, exist_ok=True)
    with open(data_csv, "w") as fh:
        fh.write("HW5 Part 3: autotuned dense transpose, median effective bandwidth (GB/s = 1e9 B/s)\n\n")
        fh.write("N," + ",".join('"' + labels.get(m, m) + '"' for m in methods) + "\n")
        for n, r in data.iterrows():
            fh.write(f"{n}," + ",".join("" if pd.isna(r[m]) else f"{r[m]:.4f}" for m in methods) + "\n")

    fig, ax = plt.subplots(figsize=(11, 8))
    x = list(range(len(sizes)))
    style = {"mkl": ":", "mkl_par": ":"}
    markers = ["o", "s", "^", "D", "v", "P", "X", "*"]
    for k, m in enumerate(methods):
        d = summ[summ["kernel_id"] == m].set_index("n").reindex(sizes)
        yerr = [(d["median_gbps"] - d["min_gbps"]).values, (d["max_gbps"] - d["median_gbps"]).values]
        ls = style.get(m, "--" if int(d["threads"].dropna().iloc[0]) > 1 else "-")
        ax.errorbar(x, d["median_gbps"], yerr=yerr, label=labels.get(m, m), marker=markers[k % 8],
                    linewidth=2, markersize=6, capsize=3, linestyle=ls)
    ax.set_xticks(x)
    ax.set_xticklabels([str(n) for n in sizes])
    ax.set_xlabel("Matrix dimension N (N x N doubles)", fontsize=13)
    ax.set_ylabel("Effective bandwidth (GB/s, 1 GB = 1e9 B)", fontsize=13)
    ax.set_yscale("log")
    ax.yaxis.set_major_locator(FixedLocator([m * 10.0 ** e for e in range(-2, 4) for m in (1, 2, 5)]))
    ax.yaxis.set_minor_locator(NullLocator())
    ax.yaxis.set_major_formatter(FuncFormatter(lambda v, _: f"{v:g}"))
    ax.yaxis.grid(True, color="#d9d9d9")
    ax.set_axisbelow(True)
    for side in ("top", "right"):
        ax.spines[side].set_visible(False)
    nsamp = int(summ["samples"].min())
    fig.text(0.01, 0.97, "Dense Transpose: Automatic Performance Tuning", fontsize=20,
             fontweight="bold", ha="left", va="top")
    fig.text(0.01, 0.92, f"Median of >= {nsamp} samples per point, min-max bars; block sizes tuned at "
             f"N={sel['tuning_sizes']}.\n{cpu_label}. Bandwidth = 16 N^2 bytes / time.",
             fontsize=11.5, color="#7f7f7f", ha="left", va="top", linespacing=1.4)
    fig.subplots_adjust(left=0.08, right=0.98, top=0.84, bottom=0.30)
    h, l = ax.get_legend_handles_labels()
    fig.legend(h, l, loc="lower center", ncol=1, fontsize=10.5, frameon=False, bbox_to_anchor=(0.5, 0.0))
    fig.savefig(out_pdf)
    cols = ["kernel_id", "threads", "n", "samples", "median_gbps", "min_gbps", "max_gbps", "speedup_vs_baseline",
            "max_threads_observed"]
    print(summ[cols].round(3).to_string(index=False))
    print(f"\nwrote {run_dir / 'summary.csv'}\nwrote {out_pdf}\nwrote {data_csv}")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    t = sub.add_parser("tune")
    t.add_argument("run_dir", type=Path)
    f = sub.add_parser("final")
    f.add_argument("run_dir", type=Path)
    f.add_argument("--out", type=Path, default=PLOTS / "plot-part3.pdf")
    f.add_argument("--export-dir", type=Path, default=GEN_DIR)
    f.add_argument("--cpu-label", default="Intel Xeon E5-2620 v3 (Haswell-EP, 2x6 cores), ece000")
    a = ap.parse_args()
    if a.cmd == "tune":
        cmd_tune(a.run_dir)
    else:
        cmd_final(a.run_dir, a.out, a.export_dir, a.cpu_label)


if __name__ == "__main__":
    main()
