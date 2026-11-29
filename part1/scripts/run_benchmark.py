#!/usr/bin/env python3
"""HW5 Part 1 -- experiment driver for the dense transpose benchmark.

Builds the executables (via make), records machine/run metadata, pins each
process with taskset, runs (variant, size) jobs in a seeded random order and
appends every measured sample to raw.csv. Standard library only; compatible
with Python 3.9+ (macOS) and 3.11 (ece000).

Modes:
  smoke  quick end-to-end check (few sizes, short samples)
  tune   compiler pilot: all variants on the pilot sizes (5 samples)
  final  final sweep: baseline, selected best serial compiler, MKL
         (+ auto-parallel and 6-thread MKL with --parallel)
  numa   serial gcc_o1 / mkl at N=4096 on a node-0 vs a node-1 CPU

Examples (ece000, after `source setup_env.sh`):
  python part1/scripts/run_benchmark.py --mode smoke
  python part1/scripts/run_benchmark.py --mode tune
  python part1/scripts/analyze.py select part1/results/tune_<stamp>
  python part1/scripts/run_benchmark.py --mode final --parallel
  python part1/scripts/analyze.py final part1/results/final_<stamp>
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import os
import platform
import random
import shutil
import socket
import subprocess
import sys
import time
from pathlib import Path
from typing import Dict, List, Optional, Tuple

ROOT = Path(__file__).resolve().parents[2]
RESULTS = ROOT / "part1" / "results"

MODE_DEFAULTS = {
    #        sizes                                              rounds repeats target_ms
    "smoke": ([32, 256, 1024],                                       1, 2, 5.0),
    "tune":  ([64, 256, 1024, 4096, 8192],                           1, 5, 20.0),
    "final": ([32, 64, 128, 256, 512, 1024, 2048, 4096, 8192],       2, 5, 20.0),
    "numa":  ([4096],                                                1, 5, 20.0),
}
SUPPLEMENTARY_SIZES = [1000, 3000, 6000]
AUTOPAR_ID = "gcc_auto_parallel"

CPP_COLUMNS = ["method", "n", "threads", "warmup", "sample", "batch_count",
               "elapsed_seconds", "time_per_call_seconds", "effective_bytes",
               "bandwidth_gbps", "correct", "checksum"]
RAW_COLUMNS = (["run_id", "host", "phase", "round", "seed", "series", "variant",
                "compiler", "kernel_flags", "cpu_affinity", "max_threads_observed"]
               + CPP_COLUMNS)


# --------------------------------------------------------------------------- utils
def log(msg: str) -> None:
    print(f"[{dt.datetime.now().strftime('%H:%M:%S')}] {msg}", flush=True)


def sh(cmd: str) -> str:
    """Run a shell command for metadata; never raises."""
    try:
        out = subprocess.run(cmd, shell=True, cwd=ROOT, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, universal_newlines=True, timeout=60)
        return out.stdout.strip()
    except Exception as exc:  # metadata must never abort a run
        return f"<failed: {exc}>"


def is_linux() -> bool:
    return platform.system() == "Linux"


# ------------------------------------------------------------------------ variants
class Variant:
    def __init__(self, vid: str, compiler: str, kflags: str, lflags: str,
                 threads: int, binary: str):
        self.id, self.compiler, self.kflags, self.lflags = vid, compiler, kflags, lflags
        self.threads, self.binary = threads, ROOT / binary


def load_variants(target: str = "part1-variants") -> Dict[str, Variant]:
    out = subprocess.run(["make", "-s", target], cwd=ROOT, check=True,
                         stdout=subprocess.PIPE, universal_newlines=True).stdout
    variants = {}
    for line in out.splitlines():
        parts = line.split("|")
        if len(parts) != 6:
            continue
        vid, comp, kf, lf, thr, binary = parts
        variants[vid] = Variant(vid, comp, kf.strip(), lf.strip(), int(thr), binary)
    if not variants:
        raise SystemExit(f"error: `make {target}` returned no variants")
    return variants


def baseline_id(variants: Dict[str, Variant]) -> str:
    return "gcc_o1" if "gcc_o1" in variants else "local_o1"


# ------------------------------------------------------------------------ topology
def topology() -> List[Tuple[int, int, int, int]]:
    """(cpu, core, socket, node) for every online, *allowed* logical CPU."""
    if not is_linux():
        return []
    allowed = os.sched_getaffinity(0)
    rows = []
    for line in sh("lscpu -p=CPU,CORE,SOCKET,NODE").splitlines():
        if not line or line.startswith("#"):
            continue
        f = line.split(",")
        cpu, core, sock = int(f[0]), int(f[1]), int(f[2])
        node = int(f[3]) if len(f) > 3 and f[3] != "" else sock
        if cpu in allowed:
            rows.append((cpu, core, sock, node))
    return rows


def cores_on_node(topo, node: int) -> List[int]:
    """One logical CPU (the lowest id) per physical core on `node`, sorted by core."""
    first: Dict[int, int] = {}
    for cpu, core, _sock, nd in topo:
        if nd == node and (core not in first or cpu < first[core]):
            first[core] = cpu
    return [first[c] for c in sorted(first)]


def choose_cpus(topo, n_par: int) -> Tuple[Optional[int], List[int], Dict[int, List[int]]]:
    """Serial CPU (avoids core 0, which handles most interrupts), n_par CPUs on
    distinct physical cores of the same NUMA node, and per-node CPU lists."""
    if not topo:
        return None, [], {}
    nodes = sorted({t[3] for t in topo})
    per_node = {nd: cores_on_node(topo, nd) for nd in nodes}
    node = nodes[0]
    cpus = per_node[node]
    serial = cpus[1] if len(cpus) > 1 else cpus[0]
    par = cpus[:n_par]
    return serial, par, per_node


# ------------------------------------------------------------------------ metadata
def write_metadata(path: Path, args, variants, serial_cpu, par_cpus, extra: Dict[str, str],
                   variants_target: str = "part1-variants"):
    sections = [
        ("date (UTC)", dt.datetime.utcnow().isoformat() + "Z"),
        ("command", " ".join(sys.argv)),
        ("git", sh("git rev-parse HEAD") + ("  (DIRTY working tree)" if sh("git status --porcelain") else "")),
        ("host", socket.gethostname()),
        ("uname", sh("uname -a")),
        ("python", sys.version.replace("\n", " ")),
        ("seed", str(args.seed)),
        ("serial cpu", str(serial_cpu)),
        ("parallel cpus", ",".join(map(str, par_cpus)) or "n/a"),
        ("env", "\n".join(f"{k}={os.environ.get(k, '')}" for k in
                          ["MKLROOT", "OMP_NUM_THREADS", "MKL_NUM_THREADS", "MKL_DYNAMIC",
                           "OMP_PROC_BIND", "OMP_PLACES", "LD_LIBRARY_PATH"])),
        ("variants", sh(f"make -s {variants_target}")),
        ("g++ --version", sh("g++ --version | head -1")),
        ("clang++ --version", sh("clang++ --version | head -1")),
    ]
    if is_linux():
        sections += [
            ("lscpu", sh("lscpu")),
            ("lscpu -e", sh("lscpu -e=CPU,CORE,SOCKET,NODE,ONLINE")),
            ("taskset -pc (driver)", sh(f"taskset -pc {os.getpid()}")),
            ("transparent_hugepage", sh("cat /sys/kernel/mm/transparent_hugepage/enabled")),
            ("cpufreq governor", sh("cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null || echo unavailable")),
            ("free -h", sh("free -h")),
            ("uptime", sh("uptime")),
            ("vmstat 1 5", sh("vmstat 1 5")),
            ("note", "Turbo/frequency scaling cannot be controlled on the shared node; "
                     "the node is not exclusively reserved."),
        ]
    sections += list(extra.items())
    with open(path, "w") as fh:
        for title, body in sections:
            fh.write(f"## {title}\n{body}\n\n")


# ----------------------------------------------------------------------------- run
class Job:
    def __init__(self, variant: Variant, n: int, threads: int, cpus: List[int],
                 label: str, series: str):
        self.variant, self.n, self.threads, self.cpus = variant, n, threads, cpus
        self.label, self.series = label, series   # label = method name in the CSV


def run_job(job: Job, args) -> Tuple[List[List[str]], int, str, int]:
    """Returns (csv rows, exit code, stderr, max threads observed)."""
    cmd = [str(job.variant.binary), "--size", str(job.n), "--warmup", str(args.warmup),
           "--repeats", str(args.repeats), "--target-ms", str(args.target_ms),
           "--threads", str(job.threads), "--method", job.label]
    if job.cpus and is_linux():
        cmd = ["taskset", "-c", ",".join(map(str, job.cpus))] + cmd
    env = dict(os.environ)
    env.update({"OMP_NUM_THREADS": str(job.threads), "MKL_NUM_THREADS": str(job.threads),
                "MKL_DYNAMIC": "FALSE"})
    if job.threads > 1:
        env.update({"OMP_PROC_BIND": "close", "OMP_PLACES": "cores"})
    proc = subprocess.Popen(cmd, cwd=ROOT, env=env, stdout=subprocess.PIPE,
                            stderr=subprocess.PIPE, universal_newlines=True)
    max_threads = 0
    status = Path(f"/proc/{proc.pid}/status")
    deadline = time.time() + args.timeout
    # Poll the thread count while running: evidence of (auto-)parallel execution.
    while proc.poll() is None:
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
    rows = [r for r in csv.reader(out.splitlines()) if len(r) == len(CPP_COLUMNS)]
    code = proc.returncode if proc.returncode is not None else -9
    return rows, code, err, max_threads


def build(args) -> None:
    target = ["part1-all"] if is_linux() else ["part1-compiler"]
    log(f"building: make {' '.join(target)}")
    subprocess.run(["make", "-s"] + target, cwd=ROOT, check=True)


def latest_selection() -> Optional[Path]:
    cands = sorted(RESULTS.glob("tune_*/compiler_selection.csv"))
    return cands[-1] if cands else None


def read_selected(path: Path) -> str:
    with open(path) as fh:
        for row in csv.DictReader(fh):
            if row.get("selected") == "1":
                return row["variant"]
    raise SystemExit(f"error: no selected variant in {path}")


def plan_jobs(args, variants, serial_cpu, par_cpus, per_node) -> Tuple[List[Job], Dict[str, str]]:
    base = baseline_id(variants)
    serial = [serial_cpu] if serial_cpu is not None else []
    have_mkl = "mkl" in variants and variants["mkl"].binary.exists()
    extra: Dict[str, str] = {}
    jobs: List[Job] = []

    def add(vid: str, sizes, threads=1, cpus=None, label=None, series="main"):
        v = variants[vid]
        for n in sizes:
            jobs.append(Job(v, n, threads, serial if cpus is None else cpus,
                            label or vid, series))

    if args.mode in ("smoke", "tune"):
        for vid, v in variants.items():
            if vid == "mkl":
                continue
            if vid == AUTOPAR_ID:
                add(vid, args.sizes, v.threads, par_cpus)
            else:
                add(vid, args.sizes)
        if have_mkl:
            add("mkl", args.sizes)
    elif args.mode == "final":
        if args.best:
            best = args.best
        else:
            sel = Path(args.selection) if args.selection else latest_selection()
            if sel is None:
                raise SystemExit("error: no compiler_selection.csv found; run tune + "
                                 "`analyze.py select` first or pass --best <variant>")
            best = read_selected(sel)
            extra["selection file"] = str(sel)
        if best not in variants:
            raise SystemExit(f"error: selected variant {best!r} was not built")
        extra["best serial variant"] = best
        sizes = list(args.sizes)
        add(base, sizes)
        if best != base:
            add(best, sizes)
        if have_mkl:
            add("mkl", sizes)
        if args.parallel:
            if AUTOPAR_ID in variants:
                add(AUTOPAR_ID, sizes, variants[AUTOPAR_ID].threads, par_cpus)
            if have_mkl:
                add("mkl", sizes, len(par_cpus) or 6, par_cpus, label="mkl_par")
        if args.supplementary:
            for vid in [base, best] + (["mkl"] if have_mkl else []):
                if vid in variants:
                    add(vid, SUPPLEMENTARY_SIZES, series="supplementary")
    elif args.mode == "numa":
        if len(per_node) < 2:
            raise SystemExit("error: numa mode needs CPUs on two NUMA nodes")
        for nd, cpus in sorted(per_node.items())[:2]:
            cpu = cpus[1] if len(cpus) > 1 else cpus[0]
            for vid in [base] + (["mkl"] if have_mkl else []):
                add(vid, args.sizes, cpus=[cpu], label=f"{vid}_node{nd}")
    return jobs, extra


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--mode", choices=sorted(MODE_DEFAULTS), required=True)
    ap.add_argument("--sizes", type=lambda s: [int(x) for x in s.split(",")])
    ap.add_argument("--rounds", type=int)
    ap.add_argument("--repeats", type=int, help="samples per job (per round)")
    ap.add_argument("--warmup", type=int, default=3)
    ap.add_argument("--target-ms", type=float)
    ap.add_argument("--seed", type=int, default=None, help="default: derived from time")
    ap.add_argument("--cpu", type=int, help="serial CPU id (default: auto from topology)")
    ap.add_argument("--par-cpus", type=lambda s: [int(x) for x in s.split(",")])
    ap.add_argument("--par-threads", type=int, default=6)
    ap.add_argument("--best", help="final mode: best serial variant id (overrides selection)")
    ap.add_argument("--selection", help="final mode: path to compiler_selection.csv")
    ap.add_argument("--parallel", action="store_true",
                    help="final mode: add auto-parallel GCC and 6-thread MKL")
    ap.add_argument("--supplementary", action="store_true",
                    help="final mode: add non-power-of-two sizes 1000,3000,6000")
    ap.add_argument("--include-16384", action="store_true", help="final mode: add N=16384")
    ap.add_argument("--outdir", help="default: part1/results/<mode>_<timestamp>")
    ap.add_argument("--stage-dir", help="write here first (e.g. /tmp/$USER/hw5), copy to outdir at end")
    ap.add_argument("--timeout", type=float, default=1800.0, help="seconds per job")
    ap.add_argument("--no-build", action="store_true")
    ap.add_argument("--dry-run", action="store_true", help="print the job list and exit")
    args = ap.parse_args()

    sizes, rounds, repeats, target = MODE_DEFAULTS[args.mode]
    args.sizes = args.sizes or list(sizes)
    if args.mode == "final" and args.include_16384 and 16384 not in args.sizes:
        args.sizes.append(16384)
    args.rounds = args.rounds or rounds
    args.repeats = args.repeats or repeats
    args.target_ms = args.target_ms or target
    if args.seed is None:
        args.seed = int(time.time()) % 1000000

    if not args.no_build:
        build(args)
    variants = load_variants()

    topo = topology()
    serial_cpu, par_cpus, per_node = choose_cpus(topo, args.par_threads)
    if args.cpu is not None:
        serial_cpu = args.cpu
    if args.par_cpus:
        par_cpus = args.par_cpus
    if is_linux() and serial_cpu is None:
        raise SystemExit("error: could not determine an allowed CPU (use --cpu)")

    jobs, extra = plan_jobs(args, variants, serial_cpu, par_cpus, per_node)
    stamp = dt.datetime.now().strftime("%Y%m%d_%H%M%S")
    outdir = Path(args.outdir) if args.outdir else RESULTS / f"{args.mode}_{stamp}"
    if outdir.exists() and any(outdir.iterdir()):
        raise SystemExit(f"error: {outdir} exists and is not empty; refusing to overwrite")
    workdir = Path(args.stage_dir) / outdir.name if args.stage_dir else outdir
    workdir.mkdir(parents=True, exist_ok=False if workdir != outdir else True)

    log(f"mode={args.mode} seed={args.seed} serial_cpu={serial_cpu} par_cpus={par_cpus}")
    log(f"{len(jobs)} jobs x {args.rounds} round(s), {args.repeats} samples each -> {workdir}")
    if args.dry_run:
        for j in jobs:
            print(f"  {j.label:22s} n={j.n:<6d} threads={j.threads} cpus={j.cpus} {j.series}")
        return 0

    if "mkl" in variants and variants["mkl"].binary.exists():
        extra["mkl --info (1 thread)"] = sh(f"{variants['mkl'].binary} --info --threads 1 2>&1")
    write_metadata(workdir / "run_metadata.txt", args, variants, serial_cpu, par_cpus, extra)

    raw_path, fail_path = workdir / "raw.csv", workdir / "failures.csv"
    host = socket.gethostname().split(".")[0]
    failures = 0
    with open(raw_path, "w", newline="") as raw_fh, open(fail_path, "w", newline="") as fail_fh, \
            open(workdir / "load_log.txt", "w") as load_fh, open(workdir / "stderr.log", "w") as err_fh:
        raw, fail = csv.writer(raw_fh), csv.writer(fail_fh)
        raw.writerow(RAW_COLUMNS)
        fail.writerow(["round", "method", "n", "threads", "cpu_affinity", "exit_code", "stderr_tail"])
        for rnd in range(args.rounds):
            order = list(jobs)
            random.Random(args.seed + rnd).shuffle(order)
            load_fh.write(f"round {rnd} start: {sh('uptime')}\n")
            for k, job in enumerate(order):
                aff = ",".join(map(str, job.cpus)) or "unpinned"
                t0 = time.time()
                rows, code, err, maxthr = run_job(job, args)
                err_fh.write(f"### round={rnd} {job.label} n={job.n} cpus={aff} exit={code}\n{err}\n")
                ok = code == 0 and len(rows) == args.repeats and all(r[10] == "1" for r in rows)
                for r in rows:
                    raw.writerow([f"{stamp}", host, args.mode, rnd, args.seed, job.series,
                                  job.variant.id, job.variant.compiler, job.variant.kflags,
                                  aff, maxthr if is_linux() else ""] + r)
                raw_fh.flush()
                if not ok:
                    failures += 1
                    tail = " | ".join(err.strip().splitlines()[-3:])
                    fail.writerow([rnd, job.label, job.n, job.threads, aff, code, tail])
                    fail_fh.flush()
                med = sorted(float(r[9]) for r in rows)[len(rows) // 2] if rows else float("nan")
                log(f"r{rnd} [{k + 1}/{len(order)}] {job.label:20s} n={job.n:<6d} "
                    f"{'OK ' if ok else 'FAIL'} median {med:8.3f} GB/s  "
                    f"({time.time() - t0:5.1f}s, max threads {maxthr})")
            load_fh.write(f"round {rnd} end:   {sh('uptime')}\n")

    if workdir != outdir:
        if outdir.exists():
            outdir.rmdir()   # verified empty above
        shutil.copytree(str(workdir), str(outdir))
        log(f"copied results to {outdir}")
    log(f"done: {failures} failed job(s); results in {outdir}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
