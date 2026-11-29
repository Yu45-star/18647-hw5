# 18-647 HW5 — Matrix Transpose: Performance and Productivity

Status: Part 1 (dense transpose) is in progress. Parts 2 and 3 are not started yet.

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

## Layout

- `part1/src/` — kernel (`transpose.cpp`), MKL wrapper (`transpose_mkl.cpp`), harness (`benchmark.cpp`) and helpers
- `part1/assembly/` — generated assembly and compiler remarks
- `part1/results/` — raw measurements and metadata
- `plots/` — `plot-part1.pdf`
- `docs/` — assignment handout and Excel plot template
- `ai/` — AI transcripts and prompt lists
