#!/usr/bin/env python3
"""HW5 Part 1 -- analysis of benchmark results (raw.csv from run_benchmark.py).

  analyze.py select <tune_dir>   rank serial compiler variants on the pilot run
                                 -> <tune_dir>/compiler_selection.csv, pilot_summary.csv
  analyze.py final <final_dir>   summary + plot from the final sweep
                                 -> <final_dir>/summary.csv, plots/plot-part1.pdf,
                                    plots/plot-part1-data.csv (template "Data" layout)

Everything is recomputed from raw.csv. Compatible with Python 3.9+ and pandas 2.x/3.x.
"""
from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
PLOTS = ROOT / "plots"
AUTOPAR_ID = "gcc_auto_parallel"
# Within 1% of the best geomean => prefer simpler flags. (A 3% band was tried
# first; on the ece000 pilot it was wide enough to select a variant slower than
# the -O1 baseline, because all serial variants lie within run-to-run noise.)
TIE_TOLERANCE = 0.01


def load_raw(run_dir: Path) -> pd.DataFrame:
    path = run_dir / "raw.csv"
    if not path.exists():
        sys.exit(f"error: {path} not found")
    df = pd.read_csv(path)
    if df.empty:
        sys.exit(f"error: {path} has no samples")
    bad = df[df["correct"] != 1]
    if not bad.empty:
        sys.exit(f"error: {len(bad)} sample(s) failed validation:\n{bad.head()}")
    fail = run_dir / "failures.csv"
    if fail.exists() and len(pd.read_csv(fail)) > 0:
        print(f"warning: {fail} lists failed jobs; they are absent from the analysis",
              file=sys.stderr)
    df["kernel_flags"] = df["kernel_flags"].fillna("")
    return df


def summarize(df: pd.DataFrame) -> pd.DataFrame:
    g = df.groupby(["series", "method", "variant", "kernel_flags", "threads", "n"],
                   sort=True, dropna=False)
    s = g.agg(samples=("bandwidth_gbps", "size"),
              median_time_s=("time_per_call_seconds", "median"),
              median_gbps=("bandwidth_gbps", "median"),
              min_gbps=("bandwidth_gbps", "min"),
              max_gbps=("bandwidth_gbps", "max"),
              q1_gbps=("bandwidth_gbps", lambda x: x.quantile(0.25)),
              q3_gbps=("bandwidth_gbps", lambda x: x.quantile(0.75)),
              batch_count=("batch_count", "max"),
              max_threads_observed=("max_threads_observed", "max")).reset_index()
    return s


def baseline_of(methods) -> str:
    return "gcc_o1" if "gcc_o1" in set(methods) else "local_o1"


# --------------------------------------------------------------------- select
def cmd_select(run_dir: Path) -> None:
    df = load_raw(run_dir)
    summ = summarize(df[df["series"] == "main"])
    summ.to_csv(run_dir / "pilot_summary.csv", index=False)
    base = baseline_of(summ["method"])
    pivot = summ.pivot_table(index="method", columns="n", values="median_gbps")
    if base not in pivot.index:
        sys.exit(f"error: baseline {base} missing from {run_dir}")
    pivot = pivot.dropna(axis=1, how="any")          # only sizes every method has
    speedup = pivot.div(pivot.loc[base], axis=1)
    flags = summ.drop_duplicates("method").set_index("method")["kernel_flags"]
    threads = summ.drop_duplicates("method").set_index("method")["threads"]

    rows = []
    for m in speedup.index:
        vals = speedup.loc[m]
        geo = math.exp(sum(math.log(v) for v in vals) / len(vals))
        kind = "library" if m.startswith("mkl") else (
            "parallel" if int(threads[m]) > 1 else "serial")
        row = {"variant": m, "kind": kind, "threads": int(threads[m]),
               "flags": flags.get(m, ""), "n_flags": len(str(flags.get(m, "")).split()),
               "geomean_speedup_vs_" + base: round(geo, 4)}
        for n, v in vals.items():
            row[f"speedup_n{n}"] = round(float(v), 4)
        rows.append(row)
    res = pd.DataFrame(rows)
    key = "geomean_speedup_vs_" + base

    # The baseline is the reference, not a candidate for "best compiler".
    serial = res[(res["kind"] == "serial") & (res["variant"] != base)].sort_values(key, ascending=False)
    best_score = serial[key].max()
    near = serial[serial[key] >= best_score * (1 - TIE_TOLERANCE)]
    chosen = near.sort_values(["n_flags", key], ascending=[True, False]).iloc[0]["variant"]
    res["selected"] = (res["variant"] == chosen).astype(int)
    res["rank_serial"] = res[key].where(res["variant"].isin(serial["variant"])).rank(ascending=False)
    res = res.sort_values(["kind", key], ascending=[False, False])
    res.to_csv(run_dir / "compiler_selection.csv", index=False)

    winners = speedup.loc[serial["variant"]].idxmax(axis=0)
    print(res.drop(columns=["n_flags"]).to_string(index=False))
    print(f"\nper-size serial winners (supplementary): "
          + ", ".join(f"N={n}: {w}" for n, w in winners.items()))
    print(f"\nselected best serial compiler variant: {chosen} "
          f"(geomean {serial.set_index('variant').loc[chosen, key]:.3f}x vs {base}; "
          f"ties within {TIE_TOLERANCE:.0%} go to fewer flags)")
    print(f"wrote {run_dir / 'compiler_selection.csv'}")


# ---------------------------------------------------------------------- final
def compiler_name(cmd: str) -> str:
    c = Path(str(cmd)).name
    if "clang" in c:
        return "Clang"
    if c.startswith("g++") or c.startswith("gcc"):
        return "GCC"
    if "icpx" in c:
        return "Intel icpx"
    return c


def pretty_label(row, best: str, base: str, comp: str) -> str:
    m, flags, t = row["method"], row["kernel_flags"], int(row["threads"])
    thr = f"{t} thread" + ("s" if t > 1 else "")
    if m == base and m == best:
        return f"Baseline = best compiler: {comp} {flags} ({thr})"
    if m == base:
        return f"Baseline: {comp} {flags} ({thr})"
    if m in ("mkl", "mkl_par"):
        return f"Intel MKL mkl_domatcopy ({thr})"
    if m == AUTOPAR_ID:
        return f"Compiler auto-parallel: {comp} {flags} ({thr})"
    if m == best:
        return f"Best compiler: {comp} {flags} ({thr})"
    return f"{m}: {comp} {flags} ({thr})"


def cmd_final(run_dir: Path, out_pdf: Path, logy: bool, title_cpu: str) -> None:
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    df = load_raw(run_dir)
    summ = summarize(df)
    summ.to_csv(run_dir / "summary.csv", index=False)
    main = summ[summ["series"] == "main"].copy()
    base = baseline_of(main["method"])
    best = ""
    meta = run_dir / "run_metadata.txt"
    if meta.exists():
        lines = meta.read_text().splitlines()
        for i, line in enumerate(lines):
            if line.strip() == "## best serial variant" and i + 1 < len(lines):
                best = lines[i + 1].strip()

    # Fixed legend order: baseline, best serial, MKL 1T, auto-parallel, MKL parallel.
    order = [base, best, "mkl", AUTOPAR_ID, "mkl_par"]
    methods = list(dict.fromkeys(m for m in order if m and m in set(main["method"])))
    methods += sorted(set(main["method"]) - set(methods))
    sizes = sorted(main["n"].unique())
    for m in methods:   # every plotted method must cover the same sizes
        have = set(main.loc[main["method"] == m, "n"])
        if have != set(sizes):
            print(f"warning: {m} lacks sizes {sorted(set(sizes) - have)}", file=sys.stderr)

    comp_of = df.drop_duplicates("method").set_index("method")["compiler"].map(compiler_name)
    labels = {m: pretty_label(main[main["method"] == m].iloc[0], best, base, comp_of[m])
              for m in methods}

    # Template "Data" sheet layout: title in A1, headers in row 3, data from row 4.
    data = main.pivot_table(index="n", columns="method", values="median_gbps")[methods]
    PLOTS.mkdir(parents=True, exist_ok=True)
    data_csv = out_pdf.with_name(out_pdf.stem + "-data.csv")
    with open(data_csv, "w") as fh:
        fh.write("HW5 Part 1: dense transpose, median effective bandwidth (GB/s = 1e9 B/s)\n\n")
        fh.write("N," + ",".join('"' + labels[m] + '"' for m in methods) + "\n")
        for n, r in data.iterrows():
            fh.write(f"{n}," + ",".join(f"{r[m]:.4f}" for m in methods) + "\n")

    # Plot mirroring the template chart: categorical x, lines, bold left title,
    # grey subtitle, horizontal gridlines, legend; min-max error bars.
    fig, ax = plt.subplots(figsize=(11, 7))
    x = list(range(len(sizes)))
    markers = ["o", "s", "^", "D", "v", "P", "X"]
    for k, m in enumerate(methods):
        d = main[main["method"] == m].set_index("n").reindex(sizes)
        yerr = [(d["median_gbps"] - d["min_gbps"]).values, (d["max_gbps"] - d["median_gbps"]).values]
        dashed = int(d["threads"].dropna().iloc[0]) > 1
        ax.errorbar(x, d["median_gbps"], yerr=yerr, label=labels[m], marker=markers[k % 7],
                    linewidth=2, markersize=6, capsize=3,
                    linestyle="--" if dashed else "-")
    ax.set_xticks(x)
    ax.set_xticklabels([str(n) for n in sizes])
    ax.set_xlabel("Matrix dimension N (N x N doubles)", fontsize=13)
    ax.set_ylabel("Effective bandwidth (GB/s, 1 GB = 1e9 B)", fontsize=13)
    if logy:
        # Values span ~0.7-60 GB/s; a log axis keeps the ~1 GB/s baseline readable.
        from matplotlib.ticker import FixedLocator, FuncFormatter, NullLocator
        ax.set_yscale("log")
        ax.yaxis.set_major_locator(FixedLocator([0.5, 1, 2, 5, 10, 20, 50, 100]))
        ax.yaxis.set_minor_locator(NullLocator())
        ax.yaxis.set_major_formatter(FuncFormatter(lambda v, _: f"{v:g}"))
    ax.yaxis.grid(True, color="#d9d9d9")
    ax.set_axisbelow(True)
    for side in ("top", "right"):
        ax.spines[side].set_visible(False)
    fig.text(0.01, 0.97, "Dense Matrix Transpose (out-of-place, double)",
             fontsize=20, fontweight="bold", ha="left", va="top")
    nsamp = int(main["samples"].min())
    fig.text(0.01, 0.915, f"Median of {nsamp} samples, min-max bars. {title_cpu}. "
             "Bandwidth = 16*N^2 bytes / time.", fontsize=12, color="#7f7f7f",
             ha="left", va="top")
    # Legend below the plot area, as in the template chart (legendPos = bottom).
    ax.legend(loc="upper center", bbox_to_anchor=(0.5, -0.12), ncol=2, fontsize=10,
              frameon=False)
    fig.tight_layout(rect=(0, 0, 1, 0.88))
    fig.savefig(out_pdf)
    print(summ.to_string(index=False))
    print(f"\nwrote {run_dir / 'summary.csv'}\nwrote {out_pdf}\nwrote {data_csv}")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("select")
    s.add_argument("run_dir", type=Path)
    f = sub.add_parser("final")
    f.add_argument("run_dir", type=Path)
    f.add_argument("--out", type=Path, default=PLOTS / "plot-part1.pdf")
    f.add_argument("--linear", action="store_true",
                   help="linear bandwidth axis (default: log scale)")
    f.add_argument("--cpu-label", default="Intel Xeon E5-2620 v3 (Haswell-EP, 2x6 cores), ece000")
    a = ap.parse_args()
    if a.cmd == "select":
        cmd_select(a.run_dir)
    else:
        cmd_final(a.run_dir, a.out, not a.linear, a.cpu_label)


if __name__ == "__main__":
    main()
