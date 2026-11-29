# HW5 Part 1: Dense Matrix Transpose, Approach and Results

Plot: [`plots/plot-part1.pdf`](../plots/plot-part1.pdf). Data: [`plots/plot-part1-data.csv`](../plots/plot-part1-data.csv), which follows the template's "Data" layout.
Raw measurements: [`part1/results/final_20261129_105253/`](results/final_20261129_105253/) for the final sweep and [`tune_20261129_103340/`](results/tune_20261129_103340/) for the compiler pilot.
Assembly evidence: [`part1/assembly/FINDINGS.md`](assembly/FINDINGS.md).

## Approach

- **Kernel.** One naive out-of-place transpose ([`src/transpose.cpp`](src/transpose.cpp)): `B[j*n+i] = A[i*n+j]`, with `i` in the outer loop. A and B are row-major `double` arrays marked `__restrict`. Every compiler variant compiles exactly this file.
- **Baseline.** GCC 8.5 at `-O1`.
- **Best compiler.**
  - The pilot covered 10 serial variants: GCC `-O2/-O3`, `-march=native`, `-funroll-loops`, `-fno-tree-vectorize`, Graphite `-floop-nest-optimize`, and Clang 20 `-O3/-march=native/-funroll-loops`.
  - It also covered GCC auto-parallelization, `-ftree-parallelize-loops=6`.
  - Clang Polly and Intel icpx are not available on ece000.
  - Each variant ran 3 rounds × 5 samples at N = 64, 256, 1024, 4096 and 8192.
  - The winner is the serial variant with the highest geometric-mean speedup over `-O1`: **GCC `-O2 -march=native`** at 1.024×.
- **Library.** Intel oneMKL 2025.0.1 `mkl_domatcopy('R','T', n, n, 1.0, A, n, B, n)`. MKL uses its AVX2 code path. The primary comparison uses the sequential threading layer, selected in code. A 6-thread run is shown separately.
- **Measurement.**
  - Machine: ece000, 2× Xeon E5-2620 v3 (6 cores each, AVX2, 15 MiB L3 per socket).
  - Serial runs are pinned with `taskset` to CPU 2 on node 0. Parallel runs use 6 distinct physical cores on node 0, and the inputs are first touched on that node.
  - Each timed sample batches enough calls to last ≥ 20 ms.
  - Each configuration gets 10 samples in 2 rounds, with the run order randomized by a recorded seed.
  - The output is checked element by element before and after timing.
  - Effective bandwidth = 16·N² bytes / time, in GB/s with 1 GB = 1e9 B. Write-allocate traffic is not counted.
  - This is warm, repeated-call throughput, so small matrices stay in cache.

## Results (median GB/s)

| N | GCC -O1 | GCC -O2 -march=native | MKL, 1 thread | GCC auto-par, 6 threads | MKL, 6 threads |
|---:|---:|---:|---:|---:|---:|
| 32 | 18.0 | 14.7 | 49.0 | 1.9 | 31.8 |
| 64 | 11.9 | 12.1 | 35.2 | 5.4 | 16.6 |
| 128 | 3.8 | 3.2 | 28.8 | 8.4 | 37.5 |
| 256 | 3.2 | 3.3 | 20.7 | 8.7 | 37.5 |
| 512 | 2.9 | 3.1 | 17.6 | 12.6 | 40.6 |
| 1024 | 2.4 | 2.1 | 9.2 | 8.5 | 21.1 |
| 2048 | 1.08 | 1.07 | 16.4 | 3.4 | 29.6 |
| 4096 | 1.10 | 1.10 | 11.6 | 3.5 | 28.3 |
| 8192 | 1.15 | 1.15 | 12.9 | 3.7 | 24.8 |
| 16384 | 0.72 | 0.72 | 6.6 | 3.4 | 22.8 |

## Analysis

**1. Compiler flags do not speed up the serial naive transpose.**
- In the pilot, all ten serial variants were within ±3% of `-O1` by geometric mean (0.987–1.024×). At N ≥ 4096 they were within 1%.
- In the final sweep, the selected `-O2 -march=native` matches `-O1` at every size within run-to-run noise.
- The assembly explains why:
  - GCC and Clang vectorize the inner loop, but only the contiguous **loads** of A become 256-bit `vmovupd`.
  - AVX2 has no scatter instruction, so the strided **stores** to B stay four scalar `vmovlpd`/`vmovhpd` per vector. Each store is `8N` bytes from the previous one.
  - Neither `-O3` nor Graphite tiled the loop nest.
  - The bottleneck, one cache line and potentially one TLB entry per stored double, is therefore unchanged.
- Vectorization was sometimes slightly harmful: at N = 256, every vectorized variant ran at about 0.91× of `-O1`. The two top-ranked variants (`-O2 -march=native` and `-fno-tree-vectorize`) are both non-vectorized.

**2. Performance falls in steps that line up with the memory hierarchy.** For the baseline:
- The data footprint is 16·N² bytes.
- N = 32 (16 KiB, fits in L1): 18 GB/s.
- N = 64 (64 KiB, fits in L2): 12 GB/s.
- N = 128–512 (256 KiB–4 MiB, L2/L3): about 3 GB/s.
- N = 1024 (16 MiB, about the 15 MiB L3): 2.4 GB/s.
- N ≥ 2048 (DRAM): about 1.1 GB/s, dropping to 0.72 GB/s at N = 16384.

At large N, each strided store touches a new cache line and a new page. Only 8 bytes of each 64-byte line written to B are used before the line is evicted. This is an interpretation; hardware counters were not measured.

**3. Power-of-two sizes are a pathological case.** The supplementary non-power-of-two sizes (in `summary.csv`, not on the plot) show:

| N | Baseline GB/s | Nearby power of two | Baseline GB/s |
|---:|---:|---:|---:|
| 1000 | 3.7 | 1024 | 2.4 |
| 3000 | 3.9 | 2048 / 4096 | 1.1 |
| 6000 | 3.0 | 8192 | 1.15 |

At N = 3000 and 6000 the naive kernel is about 3× faster than at 2048–8192. Hypothesis: with a power-of-two row stride, successive column writes map to the same few cache sets (L1/L2 are 8-way), so lines are evicted before neighboring elements can reuse them. MKL also dips at N = 1024 (9.2 GB/s, against 16.4 at 2048), which is consistent with this.

**4. GCC auto-parallelization works, but it only pays off for N ≥ 128.**
- The remark `parallelizing outer loop 1` and the `GOMP_parallel` call in the assembly confirm it. 6 threads were observed at run time.
- Every call enters a parallel region. At N = 32 and 64 the overhead dominates: 0.10× and 0.45× of serial.
- At N = 128–512 it gives 2.2–4.4×. At N ≥ 2048 it gives 3.1–4.7× with 6 cores, well short of 6×, because each thread still performs the same inefficient strided stores against shared memory bandwidth.
- At N ≥ 2048, a single MKL thread is still 2–5× faster than 6 auto-parallel threads.

**5. MKL is the clear winner.**
- Single-threaded MKL is 2.7× (N = 32) to 15× (N = 2048) faster than the baseline. It is about 9–11× faster for N ≥ 4096.
- With 6 threads, MKL reaches 21–41 GB/s for N ≥ 128.
- For N ≤ 64, threading overhead makes 6-thread MKL slower than 1-thread MKL.
- MKL is closed-source. The likely reason it is faster is cache blocking: transposing in tiles lets both reads and writes use whole cache lines and stay within the TLB reach, probably with SIMD in-register transposes. This hypothesis is what Part 3 (blocking, unrolling, OpenMP) tests directly.

## Limitations

- **Process-to-process variation.**
  - **What was seen.** Part 2 later found that on ece000 the same configuration can run up to about 2–2.5× slower in one process than in another, while samples within one process agree closely. The cause is unexplained; it is not time slicing on the pinned CPU and not load on the SMT sibling (see `part2/analysis.md`).
  - **Effect on these Part 1 numbers.** Each Part 1 configuration was measured in only 2 processes (rounds) of 5 samples. Samples within a process agreed to within 1.2×. Between the two processes, most configurations agreed to within 1.1×, but a few differed by 1.5–2×:
    - GCC `-O2 -march=native` at N=32 (1.5×) and N=128 (1.75×)
    - auto-parallel at N=512 (2.0×)
    - single-thread MKL at N=4096 (1.6×)
    - 6-thread MKL at N=32, 64 and 128 (1.45–1.85×)
  - **What still holds.** The individual medians at those points are uncertain by up to that factor. The conclusions above hold in each process separately:
    - MKL beat the baseline in both rounds at every N, by 2.5–15×.
    - The best compiler's speedup over `-O1` was within about 0.6–1.1× in both rounds, with no consistent gain.
    - The large-N results (N ≥ 2048) varied by ≤ 1.1× for the compiled kernels.

  Part 1 was not re-run with the 8-process protocol used in Part 2.
- **Shared node.** ece000 was not reserved. During the final run the load average rose from 3.3 to 6.0 on 24 logical CPUs, and swap was fully used by other processes; 33 GiB of memory remained available. Parallel runs at small N show wide min–max ranges (for example, 6-thread MKL at N = 32: 16.6–46.1 GB/s).
- **Uncontrolled hardware settings.** CPU frequency and turbo could not be controlled; the governor was `performance`. Transparent huge pages were set to `always`, which may reduce TLB pressure compared with 4 KiB pages.
- **What is measured.** These are warm-cache, repeated-call numbers. They are not cold-cache or STREAM-style DRAM bandwidth. The cache, TLB and conflict-miss explanations above are hypotheses consistent with the data; no performance counters were collected.
- **Run provenance.** `run_metadata.txt` marks the git tree as "dirty". The only uncommitted files were results and assembly outputs; the kernel and harness sources were committed, at commit `6073bb2`.

## Reproduce (ece000)

```bash
make part1-all part1-test part1-assembly part1-probe
python part1/scripts/run_benchmark.py --mode tune --rounds 3
python part1/scripts/analyze.py select part1/results/tune_<stamp>
python part1/scripts/run_benchmark.py --mode final --parallel --supplementary --include-16384 --stage-dir /tmp/$USER/hw5
python part1/scripts/analyze.py final part1/results/final_<stamp>     # regenerates plots/plot-part1.pdf
```
