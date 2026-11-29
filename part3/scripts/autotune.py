#!/usr/bin/env python3
"""HW5 Part 3 -- automatic performance tuning of the dense transpose.

Generates kernels with gen_kernel.py, compiles each with ONE fixed compiler
configuration (GCC -O3 -march=native on ece000; -fopenmp for OpenMP kernels),
links them with the unchanged Part 1 harness and measures them with the Part 1
driver helpers (taskset pinning, seeded order, separate processes per round).

Subcommands
  selftest   build a representative set of kernels and run the exact
             correctness suite (divisible and non-divisible n, OpenMP)
  tune       staged search (results in part3/results/tune_<stamp>/):
               A  1-level tiling (4 loops):  B1 in {8..512}
               B  2-level tiling (6 loops):  B1 in {64..1024} x B2 in {4..64}, B2 < B1
               C  unrolling of the innermost loop, explicit (generated basic
                  block) or `#pragma GCC unroll`, U in {2..16}, on the best
                  A and B configurations
               D  OpenMP on the outermost tile loop of the best serial kernel:
                  schedule static / static,1 / collapse(2) x threads {1,2,4,6}
             Score = geometric mean over the tuning sizes of the median GB/s.
             Selected kernels are exported to part3/src/generated/.
  final      sweep of baseline (Part 1 naive kernel, same flags), the exported
             kernels and Intel MKL (1 and 6 threads) -> part3/results/final_<stamp>/

Examples (ece000, after `source setup_env.sh`):
  python part3/scripts/autotune.py selftest
  python part3/scripts/autotune.py tune --stage-dir /tmp/$USER/hw5
  python part3/scripts/autotune.py final --stage-dir /tmp/$USER/hw5
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import importlib.util
import json
import math
import os
import platform
import random
import shutil
import socket
import statistics
import subprocess
import sys
import time
from pathlib import Path
from typing import Dict, List, Optional, Tuple

ROOT = Path(__file__).resolve().parents[2]
RESULTS = ROOT / "part3" / "results"
GEN_DIR = ROOT / "part3" / "src" / "generated"
ASM_DIR = ROOT / "part3" / "assembly"
BUILD = ROOT / "build" / "part3"

_spec = importlib.util.spec_from_file_location("part1_run_benchmark", ROOT / "part1" / "scripts" / "run_benchmark.py")
p1 = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(p1)  # type: ignore[union-attr]
_gspec = importlib.util.spec_from_file_location("gen_kernel", ROOT / "part3" / "scripts" / "gen_kernel.py")
gen = importlib.util.module_from_spec(_gspec)
_gspec.loader.exec_module(gen)  # type: ignore[union-attr]
log, sh, is_linux = p1.log, p1.sh, p1.is_linux

LINUX = platform.system() == "Linux"
CXX = os.environ.get("CXX_PART3", "g++" if LINUX else "c++")
OPT = "-O3 -march=native"
COMMON = "-std=c++17 -Wall -Wextra -fno-lto"
HARNESS_OPT = "-O2"
if LINUX:
    OMP_CFLAGS, OMP_LDFLAGS = "-fopenmp", "-fopenmp"
else:  # macOS development: Apple clang + Homebrew libomp, if present
    _lo = Path("/opt/homebrew/opt/libomp")
    OMP_CFLAGS = f"-Xpreprocessor -fopenmp -I{_lo}/include" if _lo.exists() else ""
    OMP_LDFLAGS = f"-L{_lo}/lib -lomp" if _lo.exists() else ""

CPP_COLUMNS = p1.CPP_COLUMNS
RAW_EXTRA = ["run_id", "host", "phase", "stage", "round", "order_seed", "kernel_id", "levels", "b1", "b2",
             "unroll", "unroll_mode", "omp", "compile_flags", "cpu_affinity", "max_threads_observed"]


# ---------------------------------------------------------------- configs
class Config:
    def __init__(self, levels=0, b1=0, b2=0, unroll=1, mode="explicit", omp="none", kind="generated"):
        self.levels, self.b1, self.b2, self.unroll, self.mode, self.omp = levels, b1, b2, unroll, mode, omp
        self.kind = kind   # "generated", "baseline" (part1 naive kernel), "mkl", "file"
        self.path: Optional[Path] = None

    @property
    def id(self) -> str:
        if self.kind == "baseline":
            return "baseline_naive"
        if self.kind == "mkl":
            return "mkl"
        return gen.kernel_id(self.levels, self.b1, self.b2, self.unroll, self.mode, self.omp)

    def as_dict(self) -> Dict:
        return {"kernel_id": self.id, "levels": self.levels, "b1": self.b1, "b2": self.b2,
                "unroll": self.unroll, "unroll_mode": self.mode, "omp": self.omp, "kind": self.kind}

    @staticmethod
    def from_dict(d: Dict) -> "Config":
        return Config(int(d["levels"]), int(d["b1"]), int(d["b2"]), int(d["unroll"]), d["unroll_mode"],
                      d["omp"], d.get("kind", "generated"))


def compile_flags(cfg: Config) -> str:
    omp = cfg.omp != "none"
    return f"{CXX} {COMMON} {OPT}" + (f" {OMP_CFLAGS}" if omp else "")


def run(cmd: str) -> None:
    r = subprocess.run(cmd, shell=True, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                       universal_newlines=True)
    if r.returncode != 0:
        raise SystemExit(f"error: command failed:\n{cmd}\n{r.stdout}")
    if "warning" in r.stdout.lower():
        print(r.stdout, file=sys.stderr)


_BUILT: set = set()   # objects (re)built in this invocation, so sources never go stale


def harness_objects(omp: bool) -> Tuple[Path, Path]:
    """Part 1 harness (fixed -O2) and the Part 3 backend, built once per invocation."""
    obj = BUILD / "obj"
    obj.mkdir(parents=True, exist_ok=True)
    bench = obj / "benchmark.o"
    if bench not in _BUILT:
        run(f"{CXX} {COMMON} {HARNESS_OPT} -c part1/src/benchmark.cpp -o {bench}")
        _BUILT.add(bench)
    backend = obj / ("backend_omp.o" if omp else "backend.o")
    if backend not in _BUILT:
        run(f"{CXX} {COMMON} {HARNESS_OPT} {OMP_CFLAGS if omp else ''} -Ipart1/src "
            f"-c part3/src/backend_part3.cpp -o {backend}")
        _BUILT.add(backend)
    return bench, backend


def build(cfg: Config, src_dir: Path) -> Path:
    """Generate (if needed) and compile one kernel; returns the executable path."""
    if cfg.kind == "baseline":
        exe = BUILD / "bin" / "baseline_naive"
        if exe not in _BUILT:
            exe.parent.mkdir(parents=True, exist_ok=True)
            bench, _ = harness_objects(False)
            obj = BUILD / "obj" / "baseline_transpose.o"
            native = BUILD / "obj" / "backend_native.o"
            run(f"{CXX} {COMMON} {OPT} -c part1/src/transpose.cpp -o {obj}")   # Part 1 kernel, unchanged
            run(f"{CXX} {COMMON} {HARNESS_OPT} -c part1/src/backend_native.cpp -o {native}")
            run(f"{CXX} {obj} {bench} {native} -o {exe}")
            _BUILT.add(exe)
        return exe
    if cfg.kind == "mkl":
        exe = ROOT / "build" / "part1" / "mkl"
        if not exe.exists():
            run("make -s part1-mkl")
        return exe
    omp = cfg.omp != "none"
    if omp and not OMP_CFLAGS:
        raise SystemExit("error: OpenMP flags unavailable on this platform")
    src = cfg.path if cfg.path else src_dir / f"{cfg.id}.cpp"
    if not cfg.path:
        src.parent.mkdir(parents=True, exist_ok=True)
        src.write_text(gen.generate(cfg.levels, cfg.b1, cfg.b2, cfg.unroll, cfg.mode, cfg.omp))
    bench, backend = harness_objects(omp)
    obj = BUILD / "obj" / f"{cfg.id}.o"
    exe = BUILD / "bin" / cfg.id
    exe.parent.mkdir(parents=True, exist_ok=True)
    run(f"{compile_flags(cfg)} -Ipart1/src -c {src} -o {obj}")
    run(f"{CXX} {obj} {bench} {backend} {OMP_LDFLAGS if omp else ''} -o {exe}")
    return exe


# ---------------------------------------------------------------- running
class Runner:
    """Runs (config, n, threads) jobs through the Part 1 driver and logs raw rows."""

    def __init__(self, args, phase: str, workdir: Path):
        self.args, self.phase = args, phase
        topo = p1.topology()
        self.serial_cpu, self.par_cpus, _ = p1.choose_cpus(topo, 6)
        if args.cpu is not None:
            self.serial_cpu = args.cpu
        if args.par_cpus:
            self.par_cpus = args.par_cpus
        self.stamp = workdir.name.split("_", 1)[-1]
        self.host = socket.gethostname().split(".")[0]
        self.raw_fh = open(workdir / "raw.csv", "w", newline="")
        self.raw = csv.writer(self.raw_fh)
        self.raw.writerow(RAW_EXTRA + CPP_COLUMNS)
        self.fail_fh = open(workdir / "failures.csv", "w", newline="")
        self.fail = csv.writer(self.fail_fh)
        self.fail.writerow(["stage", "round", "kernel_id", "n", "threads", "exit_code", "stderr_tail"])
        self.err_fh = open(workdir / "stderr.log", "w")
        self.failures = 0
        self.rows: List[Dict] = []

    def cpus_for(self, threads: int) -> List[int]:
        if not LINUX:
            return []
        return [self.serial_cpu] if threads == 1 else self.par_cpus[:threads]

    def run_set(self, stage: str, jobs: List[Tuple[Config, Path, int, int, str]], rounds: int) -> None:
        """jobs: (config, exe, n, threads, label). Each round shuffles all jobs."""
        for rnd in range(rounds):
            order = list(jobs)
            random.Random(self.args.seed + 1000 * sum(map(ord, stage)) + rnd).shuffle(order)
            for k, (cfg, exe, n, threads, label) in enumerate(order):
                cpus = self.cpus_for(threads)
                variant = p1.Variant(label, CXX, compile_flags(cfg) if cfg.kind == "generated" else
                                     ("baseline " + OPT if cfg.kind == "baseline" else "mkl"), "", threads,
                                     str(exe))   # absolute path; ROOT / abs == abs
                job = p1.Job(variant, n, threads, cpus, label, "main")
                rows, code, err, maxthr = p1.run_job(job, self.args)
                self.err_fh.write(f"### {stage} r{rnd} {label} n={n} t={threads} exit={code}\n{err}\n")
                ok = code == 0 and len(rows) == self.args.repeats and all(r[10] == "1" for r in rows)
                d = cfg.as_dict()
                aff = ",".join(map(str, cpus)) or "unpinned"
                for r in rows:
                    rec = [self.stamp, self.host, self.phase, stage, rnd, self.args.seed, label, d["levels"],
                           d["b1"], d["b2"], d["unroll"], d["unroll_mode"], d["omp"], variant.kflags, aff,
                           maxthr if LINUX else ""] + r
                    self.raw.writerow(rec)
                    self.rows.append(dict(zip(RAW_EXTRA + CPP_COLUMNS, rec)))
                self.raw_fh.flush()
                if not ok:
                    self.failures += 1
                    self.fail.writerow([stage, rnd, label, n, threads, code,
                                        " | ".join(err.strip().splitlines()[-3:])])
                    self.fail_fh.flush()
                med = statistics.median(float(r[9]) for r in rows) if rows else float("nan")
                log(f"{stage} r{rnd} [{k + 1}/{len(order)}] {label:32s} n={n:<5d} t={threads} "
                    f"{'OK ' if ok else 'FAIL'} {med:8.3f} GB/s")

    def score(self, stage: str, label: str, sizes: List[int]) -> float:
        """Geometric mean over sizes of the median GB/s (all rounds) of one label."""
        vals = []
        for n in sizes:
            xs = [float(r["bandwidth_gbps"]) for r in self.rows
                  if r["stage"] == stage and r["kernel_id"] == label and int(r["n"]) == n]
            if not xs:
                return float("nan")
            vals.append(statistics.median(xs))
        return math.exp(sum(math.log(v) for v in vals) / len(vals))

    def close(self) -> None:
        for fh in (self.raw_fh, self.fail_fh, self.err_fh):
            fh.close()


# ---------------------------------------------------------------- helpers
def make_workdir(args, phase: str) -> Tuple[Path, Path]:
    stamp = dt.datetime.now().strftime("%Y%m%d_%H%M%S")
    outdir = Path(args.outdir) if args.outdir else RESULTS / f"{phase}_{stamp}"
    if outdir.exists() and any(outdir.iterdir()):
        raise SystemExit(f"error: {outdir} exists and is not empty; refusing to overwrite")
    workdir = Path(args.stage_dir) / outdir.name if args.stage_dir else outdir
    workdir.mkdir(parents=True, exist_ok=True)
    return outdir, workdir


def finish(outdir: Path, workdir: Path) -> None:
    if workdir != outdir:
        if outdir.exists():
            outdir.rmdir()
        shutil.copytree(str(workdir), str(outdir))
        log(f"copied results to {outdir}")


def metadata(path: Path, args, runner: Runner, extra: Dict[str, str]) -> None:
    extra = dict(extra)
    extra["compiler"] = sh(f"{CXX} --version | head -1")
    extra["kernel flags"] = f"{COMMON} {OPT} (+ {OMP_CFLAGS} for OpenMP kernels); harness {HARNESS_OPT}"
    p1.write_metadata(path, args, {}, runner.serial_cpu, runner.par_cpus, extra, variants_target="part3-variants")


# ---------------------------------------------------------------- commands
def cmd_selftest(args) -> int:
    cases = [Config(1, 32), Config(1, 512, unroll=16), Config(2, 64, 8, 4), Config(2, 1024, 64, 8, "pragma"),
             Config(2, 128, 16, 2, omp="collapse"), Config(1, 64, unroll=8, omp="static1"),
             Config(2, 256, 32, 4, omp="static")]
    src_dir = BUILD / "selftest"
    failed = 0
    for c in cases:
        if c.omp != "none" and not OMP_CFLAGS:
            print(f"SKIP {c.id} (no OpenMP on this platform)")
            continue
        exe = build(c, src_dir)
        threads = 4 if c.omp != "none" else 1
        r = subprocess.run([str(exe), "--test", "--threads", str(threads),
                            "--test-sizes", "1,2,3,7,32,65,257,1000,1024,2048"],
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
        last = r.stdout.strip().splitlines()[-1] if r.stdout.strip() else "(no output)"
        print(f"{'PASS' if r.returncode == 0 else 'FAIL'} {c.id:30s} {last}")
        failed += r.returncode != 0
    print("ALL PASSED" if failed == 0 else f"FAILED: {failed} kernel(s)")
    return 1 if failed else 0


def cmd_tune(args) -> int:
    outdir, workdir = make_workdir(args, "tune")
    src_dir = workdir / "gen"
    runner = Runner(args, "tune", workdir)
    sizes = args.sizes
    log(f"tuning sizes={sizes} rounds={args.rounds} repeats={args.repeats} serial_cpu={runner.serial_cpu} "
        f"par_cpus={runner.par_cpus} order_seed={args.seed}")

    def jobs_for(cfgs: List[Config], threads=(1,)) -> List:
        out = []
        for c in cfgs:
            exe = build(c, src_dir)
            for t in threads:
                lab = c.id if len(threads) == 1 else f"{c.id}_t{t}"
                out.extend((c, exe, n, t, lab) for n in sizes)
        return out

    def best_of(stage: str, cfgs: List[Config]) -> Tuple[Config, Dict[str, float]]:
        scores = {c.id: runner.score(stage, c.id, sizes) for c in cfgs}
        best = max(cfgs, key=lambda c: scores[c.id])
        log(f"stage {stage}: best {best.id} ({scores[best.id]:.3f} GB/s geomean)")
        return best, scores

    base = Config(kind="baseline")
    stage_a = [Config(1, b) for b in args.l1_blocks]
    runner.run_set("A", jobs_for([base] + stage_a), args.rounds)
    best_a, sc_a = best_of("A", stage_a)

    stage_b = [Config(2, b1, b2) for b1 in args.l2_outer for b2 in args.l2_inner if b2 < b1]
    runner.run_set("B", jobs_for(stage_b), args.rounds)
    best_b, sc_b = best_of("B", stage_b)

    stage_c = []
    for t in (best_a, best_b):
        inner = t.b2 if t.levels == 2 else t.b1
        for u in args.unrolls:
            if u <= inner:
                for mode in ("explicit", "pragma"):
                    stage_c.append(Config(t.levels, t.b1, t.b2, u, mode))
        stage_c.append(Config(t.levels, t.b1, t.b2, 1))   # re-measured reference without unrolling
    runner.run_set("C", jobs_for(stage_c), args.rounds)
    best_c, sc_c = best_of("C", stage_c)

    stage_d = [Config(best_c.levels, best_c.b1, best_c.b2, best_c.unroll, best_c.mode, omp)
               for omp in ("static", "static1", "collapse")] if OMP_CFLAGS else []
    sc_d: Dict[str, float] = {}
    best_d = None
    if stage_d:
        runner.run_set("D", jobs_for(stage_d, threads=tuple(args.threads)), args.rounds)
        tmax = max(args.threads)
        sc_d = {f"{c.id}_t{t}": runner.score("D", f"{c.id}_t{t}", sizes) for c in stage_d for t in args.threads}
        best_d = max(stage_d, key=lambda c: sc_d[f"{c.id}_t{tmax}"])
        log(f"stage D: best schedule at {tmax} threads: {best_d.id}")
    runner.close()

    sel = {"tuning_sizes": sizes, "score": "geometric mean over sizes of median GB/s",
           "best_1level": best_a.as_dict(), "best_2level": best_b.as_dict(), "best_serial": best_c.as_dict(),
           "best_omp": best_d.as_dict() if best_d else None,
           "baseline_score": runner.score("A", base.id, sizes),
           "scores": {"A": sc_a, "B": sc_b, "C": sc_c, "D": sc_d}}
    (workdir / "selection.json").write_text(json.dumps(sel, indent=2))
    metadata(workdir / "run_metadata.txt", args, runner, {"stages": "A 1-level, B 2-level, C unroll, D OpenMP"})

    # Export the selected kernels (source + assembly) for the submission and the final sweep.
    gen_dir, asm_dir = Path(args.export_dir), Path(args.asm_dir)
    gen_dir.mkdir(parents=True, exist_ok=True)
    asm_dir.mkdir(parents=True, exist_ok=True)
    for role in ("best_1level", "best_2level", "best_serial", "best_omp"):
        d = sel[role]
        if not d:
            continue
        c = Config.from_dict(d)
        src = gen_dir / f"{role}.cpp"
        src.write_text(gen.generate(c.levels, c.b1, c.b2, c.unroll, c.mode, c.omp))
        run(f"{compile_flags(c)} -Ipart1/src -S -fno-asynchronous-unwind-tables {src} -o {asm_dir / (role + '.s')}")
    (gen_dir / "selection.json").write_text(json.dumps({k: sel[k] for k in sel if k != "scores"}, indent=2))
    finish(outdir, workdir)
    log(f"done: {runner.failures} failed job(s); selection exported to {gen_dir}")
    return 1 if runner.failures else 0


def cmd_final(args) -> int:
    gen_dir = Path(args.export_dir)
    sel_path = gen_dir / "selection.json"
    if not sel_path.exists():
        raise SystemExit(f"error: {sel_path} missing; run `autotune.py tune` first")
    sel = json.loads(sel_path.read_text())
    outdir, workdir = make_workdir(args, "final")
    runner = Runner(args, "final", workdir)
    methods: List[Tuple[Config, int, str]] = [(Config(kind="baseline"), 1, "baseline_naive")]
    for role in ("best_1level", "best_2level", "best_serial"):
        c = Config.from_dict(sel[role])
        c.path = gen_dir / f"{role}.cpp"
        methods.append((c, 1, role))
    if sel.get("best_omp") and OMP_CFLAGS:
        c = Config.from_dict(sel["best_omp"])
        c.path = gen_dir / "best_omp.cpp"
        methods.append((c, max(args.threads), f"best_omp_t{max(args.threads)}"))
    if LINUX and not args.no_mkl:
        methods += [(Config(kind="mkl"), 1, "mkl"), (Config(kind="mkl"), max(args.threads), "mkl_par")]
    jobs = []
    for c, t, label in methods:
        exe = build(c, BUILD / "final_gen")
        jobs.extend((c, exe, n, t, label) for n in args.sizes)
    log(f"final: {len(methods)} methods x {len(args.sizes)} sizes x {args.rounds} rounds")
    runner.run_set("F", jobs, args.rounds)
    runner.close()
    metadata(workdir / "run_metadata.txt", args, runner,
             {"selection": json.dumps({k: sel[k] for k in ("best_1level", "best_2level", "best_serial", "best_omp")})})
    finish(outdir, workdir)
    log(f"done: {runner.failures} failed job(s); results in {outdir}")
    return 1 if runner.failures else 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=["selftest", "tune", "final"])
    ap.add_argument("--sizes", type=lambda s: [int(x) for x in s.split(",")])
    ap.add_argument("--rounds", type=int)
    ap.add_argument("--repeats", type=int, default=2)
    ap.add_argument("--warmup", type=int, default=2)
    ap.add_argument("--target-ms", type=float, default=20.0)
    ap.add_argument("--timeout", type=float, default=600.0)
    ap.add_argument("--seed", type=int, default=None)
    ap.add_argument("--cpu", type=int)
    ap.add_argument("--par-cpus", type=lambda s: [int(x) for x in s.split(",")])
    ap.add_argument("--threads", type=lambda s: [int(x) for x in s.split(",")], default=[1, 2, 4, 6])
    ap.add_argument("--l1-blocks", type=lambda s: [int(x) for x in s.split(",")],
                    default=[8, 16, 32, 64, 128, 256, 512])
    ap.add_argument("--l2-outer", type=lambda s: [int(x) for x in s.split(",")], default=[64, 128, 256, 512, 1024])
    ap.add_argument("--l2-inner", type=lambda s: [int(x) for x in s.split(",")], default=[4, 8, 16, 32, 64])
    ap.add_argument("--unrolls", type=lambda s: [int(x) for x in s.split(",")], default=[2, 4, 8, 16])
    ap.add_argument("--no-mkl", action="store_true")
    ap.add_argument("--export-dir", default=str(GEN_DIR), help="where tune writes / final reads kernels")
    ap.add_argument("--asm-dir", default=str(ASM_DIR), help="where tune writes the kernels' assembly")
    ap.add_argument("--outdir")
    ap.add_argument("--stage-dir")
    args = ap.parse_args()
    if args.seed is None:
        args.seed = int(time.time()) % 1000000
    if args.command == "tune":
        args.sizes = args.sizes or [1024, 4096]
        args.rounds = args.rounds or 3
        for n in args.sizes:   # handout: square, evenly divisible block sizes only
            bad = [b for b in args.l1_blocks + args.l2_outer + args.l2_inner if n % b]
            if bad:
                raise SystemExit(f"error: block sizes {bad} do not divide n={n}")
    elif args.command == "final":
        args.sizes = args.sizes or [32, 64, 128, 256, 512, 1024, 2048, 4096, 8192]
        args.rounds = args.rounds or 8
    if args.command == "selftest":
        return cmd_selftest(args)
    if args.command == "tune":
        return cmd_tune(args)
    return cmd_final(args)


if __name__ == "__main__":
    sys.exit(main())
