# HW5 — Part 1 Development Plan

**18-647 | Matrix Transpose: Performance and Productivity**  
**Scope:** Part 1 — Dense Matrix Transpose  
**Deadline:** December 1, 2026

## 1. Objectives and requirements

Compare the effective bandwidth (GB/s) of three out-of-place dense transpose approaches on the same multicore CPU:

1. **Baseline:** straightforward double nested loop, compiled with `-O1`.
2. **Best Compiler:** identical source code with advanced compiler options; investigate vectorization, loop transformations and automatic parallelization using optimization diagnostics and assembly.
3. **Performance Library:** call Intel oneMKL `mkl_domatcopy` for a double-precision transpose.

Produce one performance plot for Part 1 and a short description of the approach and results. Manual blocking, hand-unrolling and explicit OpenMP parallelization are reserved for Part 3. Python is used only for experiment orchestration and plotting; the computational kernels are C++.

The matrix sizes, repetitions, selection rules and file layout below are proposed experimental choices, not additional assignment requirements. No benchmark results are assumed.

**Academic integrity:** The homework requires individual work, source citations where appropriate, CMU-sanctioned AI models accessed through CMU-provided or free tiers, and full transcripts/prompt lists for AI use. Confirm that the AI access tier is permitted before using this AI-generated plan or further AI assistance; retain complete records and consult the instructor if prior use may not comply.

## 2. Environment and workflow

### 2.1 Development versus measurement

Use the MacBook for editing, Git, small correctness tests and optional plotting. Perform all reported timing measurements on `ece000` to avoid mixing architectures and compilers. The MKL target is Linux-specific; the local baseline must build without MKL.

Confirmed from the user's terminal output and smoke tests:

| Component | Configuration |
|---|---|
| Host | ece000.ece.local.cmu.edu |
| CPU | Intel Xeon E5-2620 v3, 2 sockets, 6 physical cores/socket, 24 logical CPUs total |
| Cache | L1d 32 KiB/core; L2 256 KiB/core; L3 15 MiB/socket |
| RAM | 62 GiB reported |
| Compiler | GCC 8.5.0; Clang 20.1.8 |
| SIMD | AVX2, FMA |
| OpenMP | GCC smoke test passed with 4 threads |
| Python | 3.11.13 |
| MKL | 2025.0.1; dense and sparse smoke tests passed |
| Python packages | numpy 2.4.6, pandas 3.1.1, matplotlib 3.11.2 |
| Affinity | taskset available; numactl not found |

ECE environment initialization (already created):

```bash
ssh yzeng2@ece000.ece.local.cmu.edu
cd /afs/ece.cmu.edu/usr/$USER/hw5
source setup_env.sh
```

MKL headers and runtime are in `$MKLROOT/include` and `$MKLROOT/lib`; the verified link target is `-l:libmkl_rt.so.2`, not `-lmkl_rt`. Keep the environment outside the submission repository. Record actual package versions with `python -m pip freeze` and document how to recreate the environment. Do not commit virtual environments, credentials or executable binaries.

### 2.2 Repository layout

```text
Zeng-hw5/
├── README.md
├── development_plan.md
├── Makefile
├── requirements.txt
├── machine_info.txt
├── .gitignore
├── docs/                      # handout PDF + Excel template (reference only)
├── part1/
│   ├── src/                   # self-contained, per handout layout part1/src/[code]
│   │   ├── transpose.hpp
│   │   ├── transpose.cpp
│   │   ├── transpose_mkl.cpp
│   │   ├── matrix.hpp         # alloc/init/validate helpers
│   │   ├── bench_util.hpp     # timing/calibration helpers
│   │   └── benchmark.cpp
│   ├── scripts/
│   │   ├── run_benchmark.py
│   │   └── analyze.py
│   ├── assembly/
│   └── results/
├── part2/src/
├── part3/src/
├── plots/
│   └── plot-part1.pdf
└── ai/
```

Keep source code and small CSV files in Git. Ignore `build/`, virtual environments, caches and large generated binaries. Retain relevant assembly and diagnostic reports, not necessarily every generated intermediate file. Use a private repository if permitted by course rules.

## 3. Implementation specification

### 3.1 Interfaces and responsibility

| File | Responsibility |
|---|---|
| `transpose.hpp` | Declare the common kernel interface `void transpose(const double* __restrict A, double* __restrict B, std::size_t n)` (restrict states the required no-overlap contract; same source for all variants) |
| `transpose.cpp` | One naive double-loop implementation, used unchanged for baseline and all compiler candidates |
| `transpose_mkl.cpp` | Same mathematical operation through `mkl_domatcopy`, row-major, transpose, alpha = 1 |
| `benchmark.cpp` | Argument parsing, allocation, initialization, correctness checks, timing and CSV output |
| `part1/src/matrix.hpp` | Aligned allocation, initialization and verification helpers |
| `part1/src/bench_util.hpp` | Steady-clock timing, batch calibration, compiler barrier and bandwidth helpers |
| `run_benchmark.py` | Compile variants, pilot tests, run experiments, capture metadata and errors |
| `analyze.py` | Aggregate measurements, select compiler configuration, generate plot and summary |

Use row-major contiguous double arrays. For all valid indices, the output must satisfy `B[j*n+i] == A[i*n+j]`. Inputs and outputs must not overlap. Use size_t for indexing and guard against overflow when allocating `n*n` elements. Keep compiler flags for the kernel separate from those for the benchmark harness so that a change in timing is attributable to the kernel rather than the harness. Compile separate translation units; disable LTO for the main comparison and ensure timed calls cannot be optimized away.

### 3.2 Proposed build and CLI contracts

Implement these targets and commands during development; they are not yet existing commands:

```bash
make part1-baseline
make part1-compiler
make part1-mkl
make part1-assembly
make part1-test
```

Example executable interface:

```bash
./build/part1/gcc_o1 --size 1024 --warmup 3 --repeats 10
./build/part1/mkl --size 1024 --warmup 3 --repeats 10
```

Proposed script interface:

```bash
python part1/scripts/run_benchmark.py --mode smoke
python part1/scripts/run_benchmark.py --mode tune
python part1/scripts/run_benchmark.py --mode final
python part1/scripts/analyze.py
```

The Makefile should expose `CXX`, build directory and `MKLROOT` overrides. MKL target flags should reuse the verified smoke-test linking configuration:

```text
-I$(MKLROOT)/include -L$(MKLROOT)/lib
-Wl,-rpath,$(MKLROOT)/lib -l:libmkl_rt.so.2 -lpthread -lm -ldl
```

Do not force an MKL dependency for local baseline builds. Avoid linking GCC OpenMP and Intel OpenMP into the same executable unnecessarily. Set `MKL_NUM_THREADS=1` and `MKL_DYNAMIC=FALSE` for the primary single-thread comparison.

## 4. Correctness and measurement protocol

### 4.1 Correctness tests

Start with N = 1, 2, 3, 7, 32 and 65 to catch indexing and odd-size mistakes. Use deterministic non-symmetric values so an accidental identity copy fails. Verify every output element against the transpose relation outside the timed region, for each implementation and size. Check that all entries are written; initialize the output with a sentinel before validation. Because transpose copies finite double values without numerical computation (MKL alpha = 1), exact equality is appropriate. Optional development builds may use address/undefined behavior sanitizers, never for reported timing.

### 4.2 Timing

1. Allocate and initialize input/output before timing; first-touch pages under the intended CPU affinity.
2. Validate correctness, then perform 3 warm-up calls.
3. For tiny matrices calibrate a batch of repeated calls to obtain a measurable sample (target about 10–50 ms); for large matrices allow one call per sample. Record batch count. Preserve external kernel calls so repeated calls are not eliminated.
4. Use `std::chrono::steady_clock`. Measure only the transpose calls, divide batch elapsed time by batch count, and collect 10 samples per final configuration.
5. Validate after measurement; save each sample, then calculate median, minimum, maximum and optionally IQR. Do not include allocation, initialization, validation or file output in the timed region.

This measures repeated/warm-buffer throughput; small matrices may remain in cache. Do not claim cold-cache or DRAM bandwidth. The effective data volume is `16*N*N` bytes and the bandwidth is `16*N*N / (seconds * 1e9)` GB/s. This excludes write-allocate traffic and other hardware transfers; actual memory traffic can differ.

### 4.3 Size sweep

| N | Input + output memory |
|---:|---:|
| 32 | 16 KiB |
| 64 | 64 KiB |
| 128 | 256 KiB |
| 256 | 1 MiB |
| 512 | 4 MiB |
| 1024 | 16 MiB |
| 2048 | 64 MiB |
| 4096 | 256 MiB |
| 8192 | 1 GiB |
| 16384 (optional) | 4 GiB |

Use 32–8192 as the primary sweep. Include 16384 only if pilot runtime and current shared-machine memory conditions permit. Cache capacity boundaries are approximate, especially for power-of-two strides and cache conflicts. Use identical sizes for all plotted methods; optionally test nearby non-power-of-two sizes separately for interpretation.

## 5. Compiler optimization experiment

Compile the same `transpose.cpp` for all candidates; do not manually change loop order or structure between variants. Use a common language standard (C++17) and record complete flags and versions.

| ID | Compiler | Kernel optimization flags |
|---|---|---|
| gcc_o1 | GCC | `-O1` (required baseline) |
| gcc_o2_native | GCC | `-O2 -march=native` |
| gcc_o3 | GCC | `-O3` |
| gcc_native | GCC | `-O3 -march=native` |
| gcc_novec | GCC | `-O3 -march=native -fno-tree-vectorize` (ablation) |
| gcc_unroll | GCC | `-O3 -march=native -funroll-loops` |
| gcc_graphite | GCC | `-O3 -march=native -floop-nest-optimize` (only if GCC was built with ISL) |
| gcc_auto_parallel | GCC | `-O3 -march=native -ftree-parallelize-loops=6` (also at link) |
| clang_o3 | Clang | `-O3` |
| clang_native | Clang | `-O3 -march=native` |
| clang_unroll | Clang | `-O3 -march=native -funroll-loops` |
| clang_polly | Clang | `-O3 -march=native -mllvm -polly` (only if Polly is built in) |
| icpx_* (optional) | Intel icpx | `-O3 -xHost`, `-O3 -xHost -parallel` (only if icpx already exists on ece000; do not install) |

`-floop-interchange` was dropped: GCC 8 already enables it at `-O3`, so the variant would test nothing. The handout explicitly requires trying auto-parallelization, so the auto-parallel candidate is mandatory to *attempt*. Record the probe results (ISL/Graphite, Polly, icpx) in `part1/results/flag_probe.txt`. Check option availability and actual compiler behavior; some flags may already be enabled by `-O3`, and auto-parallelization may be rejected or produce no parallel loop. Link with the required runtime for auto-parallel builds. Do not call a variant vectorized or parallel solely because a flag was supplied: the evidence for autopar is `-fdump-tree-parloops2-details` plus `GOMP_parallel` calls in the assembly plus an observed thread count.

The benchmark harness (`benchmark.cpp`) is compiled by the same compiler as its kernel with fixed `-O2 -std=c++17` and no `-march`. The MKL binary's harness uses GCC `-O2`. All builds pass `-fno-lto`.

### 5.1 Selection protocol

Pilot on N = 64, 256, 1024, 4096, 8192 (if feasible), with 3–5 measured samples each. Compare median GB/s and select a fixed best serial configuration using the geometric mean of speedups over GCC -O1 across the pilot sizes. Break close ties in favor of the simpler flags. Record per-size winners as supplementary information rather than silently constructing an oracle curve. Re-run the chosen configuration on the full final sweep with fresh measurements. If the auto-parallel candidate genuinely uses multiple threads, report it separately (with thread count and affinity) from the serial comparison; it can also be identified as the overall compiler winner when appropriate.

### 5.2 Assembly and diagnostics

Generate assembly from the kernel source for baseline and optimized candidates (especially the winner). Suggested GCC diagnostics: `-fopt-info-vec-all`, `-fopt-info-loop-all`; suggested Clang diagnostics: `-Rpass=loop-vectorize -Rpass-missed=loop-vectorize -Rpass-analysis=loop-vectorize`, and loop-unroll remarks as supported. Use `-S` and optionally `objdump -d -C` on the built objects. Capture stderr and keep the exact compilation commands.

Inspect the inner loop for scalar/vector loads and stores, stride calculations, loop unrolling, loop order changes, and actual OpenMP runtime calls. Explain both successful and missed optimizations. In particular, contiguous input loads and strided output stores may limit vectorization or cache locality. Do not assume optimization improves throughput before measuring.

## 6. CPU affinity and shared-machine controls

Before the formal runs, record:

```bash
hostname
lscpu
lscpu -e=CPU,CORE,SOCKET,NODE,ONLINE
g++ --version
clang++ --version
free -h
uptime
vmstat 1 5
taskset -pc $$
```

Select an allowed logical CPU from the topology for serial tests, rather than assuming a fixed CPU numbering. Run serial executables under `taskset -c <cpu-id>`. For the six-thread auto-parallel candidate choose six different physical cores within one socket, if allowed. Use the same six-core affinity for any optional six-thread MKL comparison. Record requested thread count, affinity mask, environment variables and, where possible, observed parallel execution. Keep the primary GCC/Clang/MKL comparison single-threaded. Record system load before/after experiments; if active swapping or other heavy workloads appear, postpone or rerun noisy measurements. Do not claim the shared node is exclusively reserved.

Randomize or rotate the order of method/size runs using a recorded seed to reduce systematic bias. Ensure all candidates have comparable warm-up and sampling protocols.

## 7. Result artifacts and plotting

### 7.1 Raw and summary data

Suggested `part1/results/` files:

- `pilot_raw.csv`: every compiler candidate and pilot measurement.
- `final_raw.csv`: each final measurement.
- `compiler_selection.csv`: candidate scores and selected flags.
- `summary.csv`: median time, median GB/s, min/max and optional IQR grouped by configuration and size.
- `run_metadata.txt`: host, compiler versions, flags, affinity, MKL versions, thread settings and date.
- `analysis.md`: concise interpretation, assembly findings and limitations.

Suggested raw CSV columns:

```text
run_id,host,phase,method,compiler,flags,n,threads_requested,cpu_affinity,warmup,repetition,batch_count,elapsed_seconds,time_per_call_seconds,effective_bytes,bandwidth_gbps,correct
```

Script errors must be logged and cause a nonzero exit or explicit failed status; do not silently replace failed measurements with zero. Retain all legitimate samples; investigate and document any excluded run.

### 7.2 Final plot

Create `plots/plot-part1.pdf` based on the homework Excel template (`docs/template-hw5.xlsx`). The template has a "Data" sheet (title in A1, series headers in row 3, data from row 4: column A = x category, following columns = one series each) and a full-page "Chart" sheet: a line chart over a categorical x-axis, a large bold left-aligned title with a grey subtitle, axis titles, horizontal major gridlines and a legend. Mirror that layout with matplotlib: categorical N on the x-axis, one line per method. Also write `plots/plot-part1-data.csv` in the template's Data layout, so the numbers can be pasted into the template if an `.xlsx` is wanted. (`openpyxl` is not installed on either machine, and the remote environment must not be modified.) Use matrix dimension N on the x-axis (log scale/base 2 suggested), effective GB/s on the y-axis, and a legend containing GCC -O1, best serial compiler, and MKL single-thread. Add a clearly labeled auto-parallel curve if applicable, not as an unlabeled replacement for serial performance. Use median measurements and optional error bars. Include CPU name and thread context in the title or caption. If the template prescribes different formatting, follow it.

Analysis should answer: Which compiler configuration was best? What did assembly reveal? How does performance change as the matrix grows? How much does MKL improve over the baseline and why might that happen? Distinguish observations from hypotheses and discuss shared-machine noise and cache effects.

## 8. Execution stages and acceptance criteria

| Stage | Action | Acceptance criterion |
|---|---|---|
| A | Initialize private Git project on Mac; create skeleton | Clean directory tree, baseline builds locally without MKL |
| B | Implement baseline and harness | All small correctness tests pass; valid CSV and positive timings |
| C | Sync to ECE, build and smoke test | GCC, Clang and MKL variants run and produce correct output |
| D | Run compiler pilot and inspect assembly | Raw data, selection score, actual optimization evidence saved |
| E | Run final sweep | Same sizes and timing policy; all configurations pass correctness; affinity recorded |
| F | Analyze and plot | Summary reproducible from raw CSV; plot readable and template-compatible |
| G | Document and review | README includes dependencies and tested commands; sources, analysis and full AI records included |

Typical synchronization flow (remote URL supplied by student):

```bash
# Mac: in the newly initialized project
git add .
git commit -m "Implement Part 1 dense transpose benchmark"
git push

# ECE: after sourcing setup_env.sh
git clone <private-repository-SSH-URL> Zeng-hw5  # first time only
 cd Zeng-hw5
git pull --ff-only                            # subsequent updates
```

Commit or copy back measured CSV and relevant reports before plotting locally. Never overwrite the final raw data with a smoke run. A fresh checkout should be able to reproduce the build and small tests using documented dependencies.

## 9. Submission integration and open decisions

Part 1 deliverables are C/C++ sources under `part1/src/`, helper sources/scripts required to run them, one performance plot under `plots/`, and brief approach/results analysis. Include dependencies and run instructions in the root README/Makefile/requirements. The final HW5 zip will also contain Parts 2 and 3, their plots and `ai/` full transcripts/prompt lists. Canvas requires actual estimated work hours and concise run instructions separated by a blank line.

Open items: exact Excel template appearance, actual compiler optimization results, allowed CPU affinity during measurement, feasibility of N=16384, and whether automatic parallelization succeeds. These must be resolved by the student through testing; this document is a plan, not a completed implementation or experimental report.

## 10. Review amendments (2026-11-28)

These decisions come from the technical review and the handout check (`docs/HW5_instr.pdf`). Where they conflict with earlier sections, they take precedence.

**Handout compliance.**
- *Best compiler* must try "auto-parallelization, vectorization, and high level loop transformations" and inspect the assembly. Hence the mandatory autopar attempt, the Graphite and Polly probes, and the optional icpx probe in §5.
- Required layout: `part1/src/[code]`, `plots/plot-part1(.xlsx/.pdf)`, `ai/`.
- The Canvas text box needs the hours estimate and the run instructions, separated by an empty line.

**Portability (GCC 8.5 libstdc++ is also used by Clang 20 on ece000).**
- Avoid `<filesystem>`, floating-point `std::from_chars` and `<execution>`.
- Allocate with `posix_memalign` (64-byte alignment) instead of `std::aligned_alloc`.
- The Mac is arm64 with Apple clang: the Makefile builds only the portable, non-MKL, non-OpenMP targets there, and local timings are smoke checks only.
- Python scripts stay compatible with Python 3.9 and pandas 2.x (local) as well as Python 3.11 and pandas 3.x (remote).

**Correctness and dead-code elimination.**
- Initialization: `A[i*n+j] = double(i*n+j)`. This is exact, unique and non-symmetric.
- Before timing: fill B with the sentinel `-1.0`, run one call, then check `B[j*n+i] == double(i*n+j)` with a contiguous pass over B. Validate again after timing.
- A checksum of B is written to the CSV.
- The kernel is built as a separate, non-inline translation unit with `-fno-lto`. An `asm volatile("" ::: "memory")` barrier sits between batched calls.
- Allocation sizes are checked for overflow, and byte counts are computed in 64-bit.

**Timing.**
- Calibrate the batch count once per (method, size), aiming for about 20 ms per sample, then keep it fixed.
- Record the clock period in the metadata.
- GB/s means decimal units: 1e9 bytes.
- Final sweep: every (method, size) pair runs in a seeded random order, for 2 rounds of 5 samples each, giving 10 samples per configuration.

**MKL threading.**
- At 1 thread, call `mkl_set_threading_layer(MKL_THREADING_SEQUENTIAL)` in code before the first MKL call. This avoids loading libiomp5.
- At more than one thread, use the INTEL threading layer with `mkl_set_num_threads(t)`.
- Log `mkl_get_version_string()` (it shows the instruction-set path) and `mkl_get_max_threads()`.
- Keep `MKL_NUM_THREADS` and `MKL_DYNAMIC=FALSE` as well, as a backup.

**Affinity and NUMA (no numactl).**
- First touch happens on the `taskset`-pinned main thread.
- Serial runs use one allowed CPU, taken from the intersection of `lscpu -e` and `taskset -pc $$`.
- 6-thread runs use 6 distinct physical cores on the same node as the first-touch CPU, with `OMP_PROC_BIND=close OMP_PLACES=cores`.
- Also record the THP setting, the governor (if readable) and the load before and after each round.
- Run one pilot comparing a node-0 CPU with a node-1 CPU at N=4096.

**Reproducibility.**
- Every run records the git commit and dirty flag, the compile commands, `--version` output, the seed and the environment.
- Results go to `part1/results/<phase>_<timestamp>/`; final directories are never overwritten.
- AFS tokens can expire during long runs. Write raw output to `/tmp/$USER/hw5` and copy it back afterwards, or renew tokens if a tool for that already exists. Do not install anything.

**Supplementary sizes.** N = 1000, 3000 and 6000 (not powers of two) are used to discuss cache-set conflicts. They are not on the main plot.
