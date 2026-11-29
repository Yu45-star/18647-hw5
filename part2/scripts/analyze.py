#!/usr/bin/env python3
"""HW5 Part 2 -- analysis of sparse CSR transpose results (raw.csv).

  analyze.py select <pilot_dir>   rank serial compiler variants (1% density)
                                  -> compiler_selection.csv, pilot_summary.csv
  analyze.py final <final_dir>    summary (+ speedup vs baseline) and plot
                                  -> summary.csv, plots/plot-part2.pdf,
                                     plots/plot-part2-data.csv (template layout)
  analyze.py density <dir>        summary of the density-sensitivity run

All numbers are recomputed from raw.csv. Python 3.9+ / pandas 2.x-3.x.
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
PRIMARY_DENSITY = 0.01
TIE_TOLERANCE = 0.01   # same rule as Part 1: within 1% => fewer flags; baseline excluded
# Pre-declared contention rule (docs/development_plan_part2.md, amendment 11):
# a serial process whose CPU time / wall time < MIN_CPU_SHARE was time-sliced with
# another process on its pinned CPU, so its wall-clock samples include waiting.
# Such samples are excluded from the plotted medians (kept in raw.csv and in
# summary_all.csv). A configuration keeps all its samples if fewer than
# MIN_KEPT_SAMPLES would remain.
MIN_CPU_SHARE = 0.9
MIN_KEPT_SAMPLES = 4


def load_raw(run_dir: Path) -> pd.DataFrame:
    path = run_dir / "raw.csv"
    if not path.exists():
        sys.exit(f"error: {path} not found")
    df = pd.read_csv(path, dtype={"input_hash": str, "output_hash": str})
    if df.empty:
        sys.exit(f"error: {path} has no samples")
    bad = df[df["correct"] != 1]
    if not bad.empty:
        sys.exit(f"error: {len(bad)} sample(s) failed validation")
    if not ((df["time_per_call_seconds"] > 0) & df["bandwidth_gbps"].map(math.isfinite)).all():
        sys.exit("error: non-positive time or non-finite bandwidth in raw.csv")
    # Recompute the metric from its definition as a consistency check.
    expect_bytes = 2 * (12 * df["nnz"] + 4 * (df["n"] + 1))
    if not (expect_bytes == df["effective_bytes"]).all():
        sys.exit("error: effective_bytes inconsistent with 2*(12*nnz + 4*(n+1))")
    recomputed = df["effective_bytes"] / df["time_per_call_seconds"] / 1e9
    if not ((recomputed - df["bandwidth_gbps"]).abs() <= 1e-6 * recomputed.abs() + 1e-12).all():
        sys.exit("error: bandwidth_gbps inconsistent with effective_bytes / time")
    # One input and one output fingerprint per (n, density, seed) across all methods.
    g = df.groupby(["n", "density_requested", "seed"])
    if (g["input_hash"].nunique() != 1).any() or (g["output_hash"].nunique() != 1).any():
        sys.exit("error: input/output hash mismatch across methods (see hash_check.txt)")
    fail = run_dir / "failures.csv"
    if fail.exists() and len(pd.read_csv(fail)) > 0:
        print(f"warning: {fail} lists failed jobs; they are absent from the analysis", file=sys.stderr)
    df["kernel_flags"] = df["kernel_flags"].fillna("")
    return df


def summarize(df: pd.DataFrame) -> pd.DataFrame:
    keys = ["series", "method", "variant", "compiler", "kernel_flags", "threads", "n",
            "density_requested", "nnz", "density_actual"]
    extra = {}
    if "sibling_busy" in df.columns:   # recorded since the second final run
        extra["mean_sibling_busy"] = ("sibling_busy", "mean")
    if "cpu_share" in df.columns:      # recorded since the third final run
        extra["min_cpu_share"] = ("cpu_share", "min")
    s = df.groupby(keys, sort=True, dropna=False).agg(**extra,
        samples=("bandwidth_gbps", "size"),
        median_time_s=("time_per_call_seconds", "median"),
        median_gbps=("bandwidth_gbps", "median"),
        min_gbps=("bandwidth_gbps", "min"),
        max_gbps=("bandwidth_gbps", "max"),
        q1_gbps=("bandwidth_gbps", lambda x: x.quantile(0.25)),
        q3_gbps=("bandwidth_gbps", lambda x: x.quantile(0.75)),
        batch_count=("batch_count", "max"),
        max_threads_observed=("max_threads_observed", "max")).reset_index()
    base = baseline_of(s["method"])
    bt = s[s["method"] == base].set_index(["n", "density_requested"])["median_time_s"]
    s["speedup_vs_" + base] = [
        bt.get((n, d), float("nan")) / t for n, d, t in
        zip(s["n"], s["density_requested"], s["median_time_s"])]
    return s


def baseline_of(methods) -> str:
    return "gcc_o1" if "gcc_o1" in set(methods) else "local_o1"


def compiler_name(cmd: str) -> str:
    c = Path(str(cmd)).name
    if "clang" in c:
        return "Clang"
    if c.startswith("g++") or c.startswith("gcc"):
        return "GCC"
    return c


# -------------------------------------------------------------------- select
def cmd_select(run_dir: Path) -> None:
    df = load_raw(run_dir)
    df = df[(df["series"] == "main") & (df["density_requested"] == PRIMARY_DENSITY)]
    summ = summarize(df)
    summ.to_csv(run_dir / "pilot_summary.csv", index=False)
    base = baseline_of(summ["method"])
    pivot = summ.pivot_table(index="method", columns="n", values="median_time_s")
    if base not in pivot.index:
        sys.exit(f"error: baseline {base} missing")
    complete = pivot.dropna(axis=0, how="any")           # candidates need full coverage
    excluded = sorted(set(pivot.index) - set(complete.index))
    speedup = complete.rdiv(complete.loc[base], axis=1)   # base_time / time
    meta = summ.drop_duplicates("method").set_index("method")

    rows = []
    for m in speedup.index:
        vals = speedup.loc[m]
        geo = math.exp(sum(math.log(v) for v in vals) / len(vals))
        thr = int(meta.loc[m, "threads"])
        obs = meta.loc[m, "max_threads_observed"]
        kind = "library" if m.startswith("mkl") else ("parallel" if thr > 1 else "serial")
        flags = str(meta.loc[m, "kernel_flags"])
        row = {"variant": m, "kind": kind, "threads_requested": thr,
               "max_threads_observed": obs, "flags": flags, "n_flags": len(flags.split()),
               "geomean_speedup_vs_" + base: round(geo, 4)}
        for n, v in vals.items():
            row[f"speedup_n{n}"] = round(float(v), 4)
        rows.append(row)
    res = pd.DataFrame(rows)
    key = "geomean_speedup_vs_" + base
    serial = res[(res["kind"] == "serial") & (res["variant"] != base)].sort_values(key, ascending=False)
    if serial.empty:
        sys.exit("error: no serial candidates with complete pilot coverage")
    near = serial[serial[key] >= serial[key].max() * (1 - TIE_TOLERANCE)]
    chosen = near.sort_values(["n_flags", key], ascending=[True, False]).iloc[0]["variant"]
    res["selected"] = (res["variant"] == chosen).astype(int)
    res["rank_serial"] = res[key].where(res["variant"].isin(serial["variant"])).rank(ascending=False)
    res = res.sort_values(["kind", key], ascending=[False, False])
    res.to_csv(run_dir / "compiler_selection.csv", index=False)

    winners = speedup.loc[serial["variant"]].idxmax(axis=0)
    print(res.drop(columns=["n_flags"]).to_string(index=False))
    if excluded:
        print(f"\nexcluded (incomplete pilot coverage): {', '.join(excluded)}")
    print("\nper-size serial winners (supplementary): "
          + ", ".join(f"N={n}: {w}" for n, w in winners.items()))
    print(f"\nselected best serial compiler variant: {chosen} "
          f"({serial.set_index('variant').loc[chosen, key]:.3f}x geomean vs {base}; "
          f"baseline excluded; ties within {TIE_TOLERANCE:.0%} go to fewer flags)")
    print(f"wrote {run_dir / 'compiler_selection.csv'}")


# --------------------------------------------------------------------- final
def label_for(row, best: str, base: str) -> str:
    m, flags, t = row["method"], row["kernel_flags"], int(row["threads"])
    comp = compiler_name(row["compiler"])
    thr = f"{t} thread" + ("s" if t > 1 else "")
    if m == base:
        return f"Baseline: {comp} {flags} ({thr})"
    if m in ("mkl", "mkl_par"):
        return f"Intel MKL sparse convert_csr ({thr})"
    if m == AUTOPAR_ID:
        obs = row.get("max_threads_observed")
        note = f"{int(obs)} observed" if obs == obs and obs is not None else "not observed"
        return f"Auto-parallel attempt: {comp} -O3 -march=native -ftree-parallelize-loops ({t} requested, {note})"
    if m == best:
        return f"Best compiler: {comp} {flags} ({thr})"
    return f"{m}: {comp} {flags} ({thr})"


def read_best(run_dir: Path) -> str:
    meta = run_dir / "run_metadata.txt"
    if meta.exists():
        lines = meta.read_text().splitlines()
        for i, line in enumerate(lines):
            if line.strip() == "## best serial variant" and i + 1 < len(lines):
                return lines[i + 1].strip()
    return ""


def cmd_final(run_dir: Path, out_pdf: Path, logy: bool, cpu_label: str) -> None:
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from matplotlib.ticker import FixedLocator, FuncFormatter, NullLocator

    df_all = load_raw(run_dir)
    summarize(df_all).to_csv(run_dir / "summary_all.csv", index=False)
    df = apply_contention_rule(df_all, run_dir)
    summ = summarize(df)
    summ.to_csv(run_dir / "summary.csv", index=False)
    main = summ[(summ["series"] == "main") & (summ["density_requested"] == PRIMARY_DENSITY)].copy()
    base, best = baseline_of(main["method"]), read_best(run_dir)
    order = [base, best, "mkl", AUTOPAR_ID, "mkl_par"]
    present = set(main["method"])
    methods = list(dict.fromkeys(m for m in order if m and m in present))
    methods += sorted(present - set(methods))
    sizes = sorted(main["n"].unique())
    for m in methods:
        missing = set(sizes) - set(main.loc[main["method"] == m, "n"])
        if missing:
            print(f"warning: {m} lacks sizes {sorted(missing)} (omitted, not zero)", file=sys.stderr)
    labels = {m: label_for(main[main["method"] == m].iloc[0], best, base) for m in methods}

    data = main.pivot_table(index="n", columns="method", values="median_gbps")[methods]
    PLOTS.mkdir(parents=True, exist_ok=True)
    data_csv = out_pdf.with_name(out_pdf.stem + "-data.csv")
    with open(data_csv, "w") as fh:
        fh.write("HW5 Part 2: sparse CSR transpose (density 1%), median effective bandwidth "
                 "(GB/s = 1e9 B/s, bytes = 2*(12*nnz + 4*(n+1)))\n\n")
        fh.write("N," + ",".join('"' + labels[m] + '"' for m in methods) + "\n")
        for n, r in data.iterrows():
            fh.write(f"{n}," + ",".join("" if pd.isna(r[m]) else f"{r[m]:.6g}" for m in methods) + "\n")

    fig, ax = plt.subplots(figsize=(11, 7.5))
    x = list(range(len(sizes)))
    markers = ["o", "s", "^", "D", "v", "P", "X"]
    for k, m in enumerate(methods):
        d = main[main["method"] == m].set_index("n").reindex(sizes)
        yerr = [(d["median_gbps"] - d["min_gbps"]).values, (d["max_gbps"] - d["median_gbps"]).values]
        dashed = int(d["threads"].dropna().iloc[0]) > 1
        ax.errorbar(x, d["median_gbps"], yerr=yerr, label=labels[m], marker=markers[k % 7],
                    linewidth=2, markersize=6, capsize=3, linestyle="--" if dashed else "-")
    ax.set_xticks(x)
    ax.set_xticklabels([str(n) for n in sizes])
    ax.set_xlabel("Matrix dimension N (N x N, 1% nonzeros)", fontsize=13)
    ax.set_ylabel("Effective bandwidth (GB/s, 1 GB = 1e9 B)", fontsize=13)
    if logy:
        ax.set_yscale("log")
        ticks = [m * 10.0 ** e for e in range(-6, 4) for m in (1, 2, 5)]
        ax.yaxis.set_major_locator(FixedLocator(ticks))
        ax.yaxis.set_minor_locator(NullLocator())
        ax.yaxis.set_major_formatter(FuncFormatter(lambda v, _: f"{v:g}"))
    ax.yaxis.grid(True, color="#d9d9d9")
    ax.set_axisbelow(True)
    for side in ("top", "right"):
        ax.spines[side].set_visible(False)
    nsamp = int(main["samples"].min())
    rule = "cpu_share" in df_all.columns and not df_all["cpu_share"].isna().all()
    fig.text(0.01, 0.97, "Sparse Matrix Transpose (CSR, double, 32-bit indices)",
             fontsize=20, fontweight="bold", ha="left", va="top")
    excl = "; time-sliced serial samples excluded" if rule else ""
    fig.text(0.01, 0.92, f"Median of >= {nsamp} samples per point, min-max bars{excl}.\n"
             f"{cpu_label}. Bytes per transpose = 2 x (12 nnz + 4 (N+1)): one CSR read + one written.",
             fontsize=11.5, color="#7f7f7f", ha="left", va="top", linespacing=1.4)
    # Legend below the axes (as in the template); fixed margins so long labels
    # never shrink the plot area.
    fig.subplots_adjust(left=0.08, right=0.98, top=0.83, bottom=0.27)
    handles, lbls = ax.get_legend_handles_labels()
    fig.legend(handles, lbls, loc="lower center", ncol=1, fontsize=10.5, frameon=False,
               bbox_to_anchor=(0.5, 0.0))
    fig.savefig(out_pdf)
    contention_table(df_all, run_dir)
    cols = ["method", "n", "nnz", "samples", "median_time_s", "median_gbps", "min_gbps", "max_gbps",
            "speedup_vs_" + base, "max_threads_observed"]
    print(main[cols].to_string(index=False))
    print(f"\nwrote {run_dir / 'summary.csv'}\nwrote {out_pdf}\nwrote {data_csv}")


def apply_contention_rule(df: pd.DataFrame, run_dir: Path) -> pd.DataFrame:
    """Drop serial samples from time-sliced processes (see MIN_CPU_SHARE)."""
    if "cpu_share" not in df.columns or df["cpu_share"].isna().all():
        print("(no cpu_share data: contention rule not applied)")
        return df
    keys = ["series", "method", "n", "density_requested"]
    contended = (df["threads"] == 1) & (df["cpu_share"] < MIN_CPU_SHARE)
    kept_per_group = (~contended).groupby([df[k] for k in keys]).transform("sum")
    fallback = kept_per_group < MIN_KEPT_SAMPLES
    keep = ~contended | fallback
    rep = df.assign(contended=contended, fallback=fallback).groupby(keys).agg(
        samples=("contended", "size"), contended_samples=("contended", "sum"),
        fallback_all_samples=("fallback", "any"), min_cpu_share=("cpu_share", "min"),
        max_cpu_share=("cpu_share", "max")).reset_index()
    rep.to_csv(run_dir / "contention_rule.csv", index=False)
    total = int(contended.sum())
    print(f"contention rule: cpu_share < {MIN_CPU_SHARE} on {total} of {int((df['threads'] == 1).sum())} "
          f"serial samples -> excluded from plotted medians; wrote {run_dir / 'contention_rule.csv'}")
    for _, r in rep[rep["fallback_all_samples"]].iterrows():
        print(f"warning: {r['method']} n={r['n']} d={r['density_requested']}: fewer than "
              f"{MIN_KEPT_SAMPLES} uncontended samples; all samples kept", file=sys.stderr)
    return df[keep].copy()


def contention_table(df: pd.DataFrame, run_dir: Path, threshold: float = 0.25) -> None:
    """Serial samples split by SMT-sibling load (other users sharing our core).
    Diagnostic only: no sample is excluded from the summary or the plot."""
    if "sibling_busy" not in df.columns or df["sibling_busy"].isna().all():
        print("(no sibling_busy data in this run)")
        return
    d = df[(df["threads"] == 1) & df["sibling_busy"].notna()].copy()
    d["sibling"] = (d["sibling_busy"] >= threshold).map({True: "busy", False: "idle"})
    t = d.pivot_table(index=["method", "n"], columns="sibling", values="time_per_call_seconds",
                      aggfunc=["median", "count"])
    t.columns = [f"{a}_time_s_sibling_{b}" if a == "median" else f"samples_sibling_{b}" for a, b in t.columns]
    if "median_time_s_sibling_busy" in t and "median_time_s_sibling_idle" in t:
        t["busy_over_idle"] = t["median_time_s_sibling_busy"] / t["median_time_s_sibling_idle"]
    t.to_csv(run_dir / "contention.csv")
    print(f"\nSMT-sibling contention (serial jobs; busy = sibling >= {threshold:.0%} busy):")
    print(t.round(6).to_string())
    print(f"wrote {run_dir / 'contention.csv'}")


def cmd_density(run_dir: Path) -> None:
    df_all = load_raw(run_dir)
    summarize(df_all).to_csv(run_dir / "summary_all.csv", index=False)
    summ = summarize(apply_contention_rule(df_all, run_dir))
    summ.to_csv(run_dir / "summary.csv", index=False)
    base = baseline_of(summ["method"])
    cols = ["method", "density_requested", "n", "nnz", "median_time_s", "median_gbps", "speedup_vs_" + base]
    print(summ.sort_values(["density_requested", "n", "method"])[cols].to_string(index=False))
    print(f"\nwrote {run_dir / 'summary.csv'}")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("select")
    s.add_argument("run_dir", type=Path)
    f = sub.add_parser("final")
    f.add_argument("run_dir", type=Path)
    f.add_argument("--out", type=Path, default=PLOTS / "plot-part2.pdf")
    f.add_argument("--linear", action="store_true", help="linear y axis (default: log)")
    f.add_argument("--cpu-label", default="Intel Xeon E5-2620 v3 (Haswell-EP, 2x6 cores), ece000")
    d = sub.add_parser("density")
    d.add_argument("run_dir", type=Path)
    a = ap.parse_args()
    if a.cmd == "select":
        cmd_select(a.run_dir)
    elif a.cmd == "final":
        cmd_final(a.run_dir, a.out, not a.linear, a.cpu_label)
    else:
        cmd_density(a.run_dir)


if __name__ == "__main__":
    main()
