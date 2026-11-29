#!/usr/bin/env python3
"""HW5 Part 2 -- experiment driver for the sparse CSR transpose benchmark.

Same workflow as part1/scripts/run_benchmark.py; machine topology, CPU choice
and metadata helpers are reused from it. Additionally verifies that every
method saw the same generated input (input_hash) and produced the same
canonical transpose (output_hash) for each (n, density, matrix seed).

Modes:
  smoke    quick pipeline check (n=64,256 at 1%)
  pilot    compiler selection: all variants + MKL, n=128,512,1024,2048 at 1%
  final    baseline, selected best serial compiler, MKL, GCC auto-parallel
           (+ 6-thread MKL with --parallel), n=128..4096 at 1%
  density  sensitivity: 0.1% and 5% at n=256,512,1024 (baseline, best, MKL)

Examples (ece000, after `source setup_env.sh`):
  python part2/scripts/run_benchmark.py --mode smoke
  python part2/scripts/run_benchmark.py --mode pilot
  python part2/scripts/analyze.py select $(ls -d part2/results/pilot_* | tail -1)
  python part2/scripts/run_benchmark.py --mode final --parallel --stage-dir /tmp/$USER/hw5
  python part2/scripts/analyze.py final $(ls -d part2/results/final_* | tail -1)
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import importlib.util
import os
import random
import resource
import shutil
import socket
import subprocess
import sys
import time
from pathlib import Path
from typing import Dict, List, Optional, Tuple

ROOT = Path(__file__).resolve().parents[2]
RESULTS = ROOT / "part2" / "results"

# Reuse Part 1 helpers (topology, CPU selection, metadata) without copying them.
_spec = importlib.util.spec_from_file_location("part1_run_benchmark",
                                               ROOT / "part1" / "scripts" / "run_benchmark.py")
p1 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(p1)  # type: ignore[union-attr]
log, sh, is_linux = p1.log, p1.sh, p1.is_linux

VARIANTS_TARGET = "part2-variants"
AUTOPAR_ID = "gcc_auto_parallel"
PRIMARY_DENSITY = 0.01

MODE_DEFAULTS = {
    #          sizes                              densities          rounds repeats target warmup
    "smoke":   ([64, 256],                        [0.01],            1,     2,      5.0,   1),
    "pilot":   ([128, 512, 1024, 2048],           [0.01],            2,     3,      20.0,  1),
    # final/density: 8 rounds x 2 samples, so each configuration is measured in 8
    # separate processes (earlier runs showed per-process 2x shifts; see cpu_share).
    "final":   ([128, 256, 512, 1024, 2048, 4096], [0.01],           8,     2,      20.0,  2),
    "density": ([256, 512, 1024],                 [0.001, 0.05],     8,     2,      20.0,  2),
}

CPP_COLUMNS = ["method", "n", "density_requested", "nnz", "density_actual", "seed", "input_hash",
               "threads", "warmup", "sample", "batch_count", "elapsed_seconds",
               "time_per_call_seconds", "effective_bytes", "bandwidth_gbps", "correct", "output_hash", "cpu_share"]
RAW_COLUMNS = (["run_id", "host", "phase", "round", "order_seed", "series", "variant", "compiler",
                "kernel_flags", "cpu_affinity", "max_threads_observed", "sibling_busy", "invol_ctx_switches"] + CPP_COLUMNS)
COL = {name: i for i, name in enumerate(CPP_COLUMNS)}


class Job:
    def __init__(self, variant, n: int, density: float, threads: int, cpus: List[int],
                 label: str, series: str):
        self.variant, self.n, self.density, self.threads = variant, n, density, threads
        self.cpus, self.label, self.series = cpus, label, series


def _sibling_map() -> Dict[int, List[int]]:
    """cpu -> other logical CPUs on the same physical core (all CPUs, not only allowed)."""
    if not is_linux():
        return {}
    cores: Dict[Tuple[int, int], List[int]] = {}
    for line in sh("lscpu -p=CPU,CORE,SOCKET").splitlines():
        if line and not line.startswith("#"):
            cpu, core, sock = (int(x) for x in line.split(",")[:3])
            cores.setdefault((sock, core), []).append(cpu)
    return {c: [o for o in cs if o != c] for cs in cores.values() for c in cs}


SIBLINGS = _sibling_map()


def _cpu_times() -> Dict[int, Tuple[int, int]]:
    """cpu -> (idle+iowait jiffies, total jiffies) from /proc/stat."""
    out: Dict[int, Tuple[int, int]] = {}
    try:
        with open("/proc/stat") as fh:
            for line in fh:
                if line.startswith("cpu") and line[3].isdigit():
                    f = line.split()
                    vals = [int(x) for x in f[1:]]
                    out[int(f[0][3:])] = (vals[3] + vals[4], sum(vals[:8]))
    except OSError:
        pass
    return out


def sibling_busy(cpus: List[int], before, after) -> str:
    """Busy fraction of the SMT siblings of `cpus` (other users' load sharing our
    physical cores) while the job ran; '' if unknown or too short to measure."""
    sib = sorted({s for c in cpus for s in SIBLINGS.get(c, []) if s not in cpus})
    fr = []
    for s in sib:
        if s in before and s in after:
            d_idle, d_tot = after[s][0] - before[s][0], after[s][1] - before[s][1]
            if d_tot > 0:
                fr.append(1.0 - d_idle / d_tot)
    return f"{sum(fr) / len(fr):.3f}" if fr else ""


def run_job(job: Job, args) -> Tuple[List[List[str]], int, str, int, str, str]:
    cmd = [str(job.variant.binary), "--size", str(job.n), "--density", repr(job.density),
           "--seed", str(args.matrix_seed), "--warmup", str(args.warmup),
           "--repeats", str(args.repeats), "--target-ms", str(args.target_ms),
           "--threads", str(job.threads), "--method", job.label]
    if job.cpus and is_linux():
        cmd = ["taskset", "-c", ",".join(map(str, job.cpus))] + cmd
    env = dict(os.environ)
    env.update({"OMP_NUM_THREADS": str(job.threads), "MKL_NUM_THREADS": str(job.threads),
                "MKL_DYNAMIC": "FALSE"})
    if job.threads > 1:
        env.update({"OMP_PROC_BIND": "close", "OMP_PLACES": "cores"})
    stat_before = _cpu_times() if is_linux() else {}
    ru0 = resource.getrusage(resource.RUSAGE_CHILDREN)
    proc = subprocess.Popen(cmd, cwd=ROOT, env=env, stdout=subprocess.PIPE,
                            stderr=subprocess.PIPE, universal_newlines=True)
    max_threads = 0
    status = Path(f"/proc/{proc.pid}/status")
    deadline = time.time() + args.timeout
    while proc.poll() is None:          # poll thread count: evidence of parallel execution
        if time.time() > deadline:
            proc.kill()
            break
        if is_linux():
            try:
                for line in status.read_text().splitlines():
                    if line.startswith("Threads:"):
                        max_threads = max(max_threads, int(line.split()[1]))
            except (OSError, ValueError):
                pass
        time.sleep(0.02)
    out, err = proc.communicate()
    busy = sibling_busy(job.cpus, stat_before, _cpu_times()) if is_linux() else ""
    # Involuntary context switches of the child: preemption by other processes.
    # (Per-sample CPU share is measured inside the harness: column cpu_share.)
    ru1 = resource.getrusage(resource.RUSAGE_CHILDREN)
    nivcsw = str(ru1.ru_nivcsw - ru0.ru_nivcsw)
    rows = [r for r in csv.reader(out.splitlines())
            if len(r) == len(CPP_COLUMNS) and r[0] != "method"]
    code = proc.returncode if proc.returncode is not None else -9
    return rows, code, err, max_threads, busy, nivcsw


def latest_selection() -> Optional[Path]:
    cands = sorted(RESULTS.glob("pilot_*/compiler_selection.csv"))
    return cands[-1] if cands else None


def read_selected(path: Path) -> str:
    with open(path) as fh:
        for row in csv.DictReader(fh):
            if row.get("selected") == "1":
                return row["variant"]
    raise SystemExit(f"error: no selected variant in {path}")


def plan_jobs(args, variants, serial_cpu, par_cpus) -> Tuple[List[Job], Dict[str, str]]:
    base = p1.baseline_id(variants)
    serial = [serial_cpu] if serial_cpu is not None else []
    have_mkl = "mkl" in variants and variants["mkl"].binary.exists()
    extra: Dict[str, str] = {}
    jobs: List[Job] = []

    def add(vid, threads=1, cpus=None, label=None, series="main"):
        for d in args.densities:
            for n in args.sizes:
                jobs.append(Job(variants[vid], n, d, threads, serial if cpus is None else cpus,
                                label or vid, series))

    def resolve_best() -> str:
        if args.best:
            best = args.best
        else:
            sel = Path(args.selection) if args.selection else latest_selection()
            if sel is None:
                raise SystemExit("error: no part2 compiler_selection.csv; run pilot + "
                                 "`analyze.py select` first or pass --best <variant>")
            best = read_selected(sel)
            extra["selection file"] = str(sel)
        if best not in variants:
            raise SystemExit(f"error: selected variant {best!r} was not built")
        extra["best serial variant"] = best
        return best

    if args.mode in ("smoke", "pilot"):
        for vid, v in variants.items():
            if vid == "mkl":
                continue
            if vid == AUTOPAR_ID:
                add(vid, v.threads, par_cpus)
            else:
                add(vid)
        if have_mkl:
            add("mkl")
    elif args.mode == "final":
        best = resolve_best()
        add(base)
        if best != base:
            add(best)
        if have_mkl:
            add("mkl")
        if AUTOPAR_ID in variants:
            add(AUTOPAR_ID, variants[AUTOPAR_ID].threads, par_cpus)
        if args.parallel and have_mkl:
            add("mkl", len(par_cpus) or 6, par_cpus, label="mkl_par")
    elif args.mode == "density":
        best = resolve_best()
        for vid in [base, best] + (["mkl"] if have_mkl else []):
            if vid == best and best == base:
                continue
            add(vid, series="density")
    return jobs, extra


def hash_check(raw_path: Path) -> List[str]:
    """Every (n, density, seed) must have exactly one input and one output hash."""
    groups: Dict[Tuple[str, str, str], Tuple[set, set, set]] = {}
    with open(raw_path) as fh:
        for r in csv.DictReader(fh):
            key = (r["n"], r["density_requested"], r["seed"])
            g = groups.setdefault(key, (set(), set(), set()))
            g[0].add(r["input_hash"])
            g[1].add(r["output_hash"])
            g[2].add(r["method"])
    problems = []
    for key, (ih, oh, methods) in sorted(groups.items()):
        if len(ih) != 1 or len(oh) != 1:
            problems.append(f"n={key[0]} density={key[1]} seed={key[2]}: input_hashes={sorted(ih)} "
                            f"output_hashes={sorted(oh)} methods={sorted(methods)}")
    return problems


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--mode", choices=sorted(MODE_DEFAULTS), required=True)
    ap.add_argument("--sizes", type=lambda s: [int(x) for x in s.split(",")])
    ap.add_argument("--densities", type=lambda s: [float(x) for x in s.split(",")])
    ap.add_argument("--rounds", type=int)
    ap.add_argument("--repeats", type=int, help="samples per job (per round)")
    ap.add_argument("--warmup", type=int)
    ap.add_argument("--target-ms", type=float)
    ap.add_argument("--matrix-seed", type=int, default=42, help="CSR generator seed (default 42)")
    ap.add_argument("--seed", type=int, default=None, help="job-order shuffle seed (default: time)")
    ap.add_argument("--cpu", type=int)
    ap.add_argument("--par-cpus", type=lambda s: [int(x) for x in s.split(",")])
    ap.add_argument("--par-threads", type=int, default=6)
    ap.add_argument("--best", help="final/density: best serial variant id (overrides selection)")
    ap.add_argument("--selection", help="final/density: path to compiler_selection.csv")
    ap.add_argument("--parallel", action="store_true", help="final: add 6-thread MKL")
    ap.add_argument("--include-8192", action="store_true", help="final: add n=8192")
    ap.add_argument("--outdir")
    ap.add_argument("--stage-dir", help="write here first, copy to outdir at the end")
    ap.add_argument("--timeout", type=float, default=900.0, help="seconds per job")
    ap.add_argument("--no-build", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    sizes, dens, rounds, repeats, target, warmup = MODE_DEFAULTS[args.mode]
    args.sizes = args.sizes or list(sizes)
    if args.mode == "final" and args.include_8192 and 8192 not in args.sizes:
        args.sizes.append(8192)
    args.densities = args.densities or list(dens)
    args.rounds = args.rounds or rounds
    args.repeats = args.repeats or repeats
    args.target_ms = args.target_ms or target
    args.warmup = warmup if args.warmup is None else args.warmup
    if args.seed is None:
        args.seed = int(time.time()) % 1000000

    if not args.no_build:
        target_list = ["part2-all"] if is_linux() else ["part2-compiler"]
        log(f"building: make {' '.join(target_list)}")
        subprocess.run(["make", "-s"] + target_list, cwd=ROOT, check=True)
    variants = p1.load_variants(VARIANTS_TARGET)

    topo = p1.topology()
    serial_cpu, par_cpus, _ = p1.choose_cpus(topo, args.par_threads)
    if args.cpu is not None:
        serial_cpu = args.cpu
    if args.par_cpus:
        par_cpus = args.par_cpus
    if is_linux() and serial_cpu is None:
        raise SystemExit("error: could not determine an allowed CPU (use --cpu)")

    jobs, extra = plan_jobs(args, variants, serial_cpu, par_cpus)
    extra["matrix seed"] = str(args.matrix_seed)
    extra["densities"] = ",".join(map(str, args.densities))
    extra["timing policy"] = (f"warmup={args.warmup}, repeats={args.repeats}/round, rounds={args.rounds}, "
                              f"target {args.target_ms} ms per sample; per-call intervals summed; "
                              "MKL output handle destroyed between calls outside timing")
    stamp = dt.datetime.now().strftime("%Y%m%d_%H%M%S")
    outdir = Path(args.outdir) if args.outdir else RESULTS / f"{args.mode}_{stamp}"
    if outdir.exists() and any(outdir.iterdir()):
        raise SystemExit(f"error: {outdir} exists and is not empty; refusing to overwrite")
    workdir = Path(args.stage_dir) / outdir.name if args.stage_dir else outdir

    log(f"mode={args.mode} order_seed={args.seed} matrix_seed={args.matrix_seed} "
        f"serial_cpu={serial_cpu} par_cpus={par_cpus}")
    log(f"{len(jobs)} jobs x {args.rounds} round(s), {args.repeats} samples each -> {outdir}")
    if args.dry_run:
        for j in jobs:
            print(f"  {j.label:20s} n={j.n:<6d} d={j.density:<6g} threads={j.threads} cpus={j.cpus} {j.series}")
        return 0
    workdir.mkdir(parents=True, exist_ok=True)

    if "mkl" in variants and variants["mkl"].binary.exists():
        extra["mkl --info (1 thread)"] = sh(f"{variants['mkl'].binary} --info --threads 1 2>&1")
    p1.write_metadata(workdir / "run_metadata.txt", args, variants, serial_cpu, par_cpus, extra,
                      variants_target=VARIANTS_TARGET)

    raw_path = workdir / "raw.csv"
    host = socket.gethostname().split(".")[0]
    failures = 0
    with open(raw_path, "w", newline="") as raw_fh, open(workdir / "failures.csv", "w", newline="") as fail_fh, \
            open(workdir / "load_log.txt", "w") as load_fh, open(workdir / "stderr.log", "w") as err_fh:
        raw, fail = csv.writer(raw_fh), csv.writer(fail_fh)
        raw.writerow(RAW_COLUMNS)
        fail.writerow(["round", "method", "n", "density", "threads", "cpu_affinity", "exit_code", "stderr_tail"])
        for rnd in range(args.rounds):
            order = list(jobs)
            random.Random(args.seed + rnd).shuffle(order)
            load_fh.write(f"round {rnd} start: {sh('uptime')}\n")
            for k, job in enumerate(order):
                aff = ",".join(map(str, job.cpus)) or "unpinned"
                t0 = time.time()
                rows, code, err, maxthr, busy, nivcsw = run_job(job, args)
                err_fh.write(f"### round={rnd} {job.label} n={job.n} d={job.density} cpus={aff} exit={code}\n{err}\n")
                ok = (code == 0 and len(rows) == args.repeats
                      and all(r[COL["correct"]] == "1" for r in rows))
                for r in rows:
                    raw.writerow([stamp, host, args.mode, rnd, args.seed, job.series, job.variant.id,
                                  job.variant.compiler, job.variant.kflags, aff,
                                  maxthr if is_linux() else "", busy, nivcsw] + r)
                raw_fh.flush()
                if not ok:
                    failures += 1
                    tail = " | ".join(err.strip().splitlines()[-3:])
                    fail.writerow([rnd, job.label, job.n, job.density, job.threads, aff, code, tail])
                    fail_fh.flush()
                times = sorted(float(r[COL["time_per_call_seconds"]]) for r in rows)
                med_t = times[len(times) // 2] if times else float("nan")
                med_bw = sorted(float(r[COL["bandwidth_gbps"]]) for r in rows)[len(rows) // 2] if rows else float("nan")
                log(f"r{rnd} [{k + 1}/{len(order)}] {job.label:18s} n={job.n:<5d} d={job.density:<6g} "
                    f"{'OK ' if ok else 'FAIL'} {med_t * 1e3:10.4f} ms/call {med_bw:10.5f} GB/s "
                    f"({time.time() - t0:5.1f}s, max threads {maxthr}, cpu share {min((float(r[COL['cpu_share']]) for r in rows), default=float('nan')):.2f}, invol cs {nivcsw})")
            load_fh.write(f"round {rnd} end:   {sh('uptime')}\n")

    problems = hash_check(raw_path)
    with open(workdir / "hash_check.txt", "w") as fh:
        fh.write("OK: one input and one output hash per (n, density, seed)\n" if not problems
                 else "MISMATCH\n" + "\n".join(problems) + "\n")
    for p in problems:
        log(f"HASH MISMATCH: {p}")

    if workdir != outdir:
        if outdir.exists():
            outdir.rmdir()
        shutil.copytree(str(workdir), str(outdir))
        log(f"copied results to {outdir}")
    log(f"done: {failures} failed job(s), {len(problems)} hash mismatch group(s); results in {outdir}")
    return 1 if (failures or problems) else 0


if __name__ == "__main__":
    sys.exit(main())
