# 18-647 HW5 — Matrix Transpose: Performance and Productivity

Status:
- Part 1 (dense transpose) is complete; see `part1/analysis.md` and `plots/plot-part1.pdf`.
- Part 2 (sparse CSR transpose) is complete; see `part2/analysis.md` and `plots/plot-part2.pdf`.
- Part 3 (autotuning) is implemented and tested locally; ece000 tuning and measurements are pending.

## Part 1 — build and test

The official measurements run on the CMU ECE cluster (`ece000`, Intel Xeon E5-2620 v3) with GCC 8.5.0, Clang 20.1.8 and Intel oneMKL 2025.0.1.

```bash
source setup_env.sh          # provides MKLROOT, compilers and Python (environment lives outside this repo)
make part1-probe             # records which optional optimizers exist
make part1-all               # all compiler variants + MKL executable in build/part1/
make part1-test              # exact correctness check of every executable
make part1-assembly          # kernel assembly + optimization remarks in part1/assembly/
```

Run one measurement (CSV on stdout, metadata on stderr):

```bash
taskset -c 2 ./build/part1/gcc_o1 --size 1024 --warmup 3 --repeats 10 --method gcc_o1 --header
taskset -c 2 ./build/part1/mkl    --size 1024 --warmup 3 --repeats 10 --method mkl --threads 1 --header
```

### Part 1 experiment pipeline (ece000)

```bash
python part1/scripts/run_benchmark.py --mode smoke                    # quick end-to-end check
python part1/scripts/run_benchmark.py --mode tune                     # compiler pilot, all variants
python part1/scripts/analyze.py select part1/results/tune_<stamp>     # -> compiler_selection.csv
python part1/scripts/run_benchmark.py --mode final --parallel --supplementary \
       --stage-dir /tmp/$USER/hw5                                     # final sweep (staged off AFS)
python part1/scripts/analyze.py final part1/results/final_<stamp>     # -> plots/plot-part1.pdf
```

`run_benchmark.py` pins each process with `taskset`. It picks the CPUs automatically from `lscpu` and the allowed affinity mask; use `--cpu` / `--par-cpus` to override. It runs the jobs in a seeded random order and writes `raw.csv`, `failures.csv`, `run_metadata.txt`, `load_log.txt` and `stderr.log` to a new timestamped directory. It never overwrites an existing results directory. `--dry-run` prints the job list.

On macOS, `make part1-compiler part1-test part1-asan` builds and checks the portable `local_*` variants. It does not build MKL or OpenMP.

## Part 2 — sparse CSR transpose (ece000)

```bash
source setup_env.sh
make part2-probe part2-all part2-test part2-assembly
python part2/scripts/run_benchmark.py --mode smoke
python part2/scripts/run_benchmark.py --mode pilot
python part2/scripts/analyze.py select $(ls -d part2/results/pilot_* | tail -1)
python part2/scripts/run_benchmark.py --mode final --parallel --stage-dir /tmp/$USER/hw5
python part2/scripts/analyze.py final $(ls -d part2/results/final_* | tail -1)   # -> plots/plot-part2.pdf
```

Single run: `./build/part2/gcc_o1 --size 1024 --density 0.01 --seed 42 --header`, or `--test` for the correctness suite.

- **Input.** The input matrix is generated deterministically by a portable SplitMix64-based generator: every row gets ⌊K/n⌋ or ⌊K/n⌋+1 nonzeros, where K = round(density·n²). Every method receives the same input, which is checked through `input_hash`.
- **Correctness.** The scripts require every method to produce an identical canonical output (`output_hash`).
- **Metric.** Effective bandwidth counts one CSR read plus one CSR written: 2·(12·nnz + 4·(n+1)) bytes per transpose.
- **Timing.** Every method uses the same per-call timing. For MKL, each timed call is `mkl_sparse_convert_csr` plus `export_csr` on a freshly created input handle. Destroying and re-creating the handles happens between calls, outside timing. MKL's internal output allocation happens inside the timed call.

## Part 3 — automatic performance tuning (ece000)

```bash
source setup_env.sh
make part1-mkl part3-test                                   # MKL reference binary + correctness of generated kernels
python part3/scripts/autotune.py tune  --stage-dir /tmp/$USER/hw5
python part3/scripts/analyze.py tune  $(ls -d part3/results/tune_*  | tail -1)
python part3/scripts/autotune.py final --stage-dir /tmp/$USER/hw5
python part3/scripts/analyze.py final $(ls -d part3/results/final_* | tail -1)   # -> plots/plot-part3.pdf
```

- **Kernel generator.** `part3/scripts/gen_kernel.py` prints the C++ kernel for a given set of parameters: 1-level (4 loops) or 2-level (6 loops) tiling with compile-time block sizes, the innermost loop unrolled either explicitly or with `#pragma GCC unroll`, and an optional OpenMP schedule on the outermost tile loop. Example: `python3 part3/scripts/gen_kernel.py --levels 2 --b1 256 --b2 16 --unroll 4`.
- **Autotuner.** `autotune.py tune` searches in stages:
  - A: 1-level block sizes
  - B: the 2-level B1 × B2 grid
  - C: unroll factor and unroll mode
  - D: OpenMP schedule × 1/2/4/6 threads

  Block sizes are square powers of two that evenly divide the tuning sizes. The selected kernels are exported to `part3/src/generated/` and their assembly to `part3/assembly/`.
- **Build and timing.** Every Part 3 kernel is compiled with GCC `-O3 -march=native` and timed with the unchanged Part 1 harness. The baseline is the Part 1 naive kernel built with the same flags.

## Layout

- `part1/src/` — kernel (`transpose.cpp`), MKL wrapper (`transpose_mkl.cpp`), harness (`benchmark.cpp`) and helpers
- `part3/scripts/` — kernel generator, autotuner, analysis; `part3/src/` — backend + exported generated kernels
- `part2/src/` — CSR scan kernel (`transpose.cpp`), MKL Inspector-Executor wrapper (`transpose_mkl.cpp`), CSR generator/reference/validation (`csr.hpp`) and harness
- `part1/assembly/` — generated assembly and compiler remarks
- `part1/results/` — raw measurements and metadata
- `plots/` — `plot-part1.pdf`
- `docs/` — assignment handout and Excel plot template
- `ai/` — AI transcripts and prompt lists
