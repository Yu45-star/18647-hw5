# HW5 Part 3: Automatic Performance Tuning of the Dense Transpose

Plot: [`plots/plot-part3.pdf`](../plots/plot-part3.pdf), with data in [`plots/plot-part3-data.csv`](../plots/plot-part3-data.csv).

Results:

| | Directory or file |
|---|---|
| Autotuning run | [`results/tune_20261129_123409/`](results/tune_20261129_123409/). The tables are in `tune_summary.csv`; `tuning.pdf` is a supplementary figure |
| Final sweep | [`results/final_20261129_123842/`](results/final_20261129_123842/) |
| Selected kernels | [`src/generated/`](src/generated/) (their assembly is in [`assembly/`](assembly/)) |

## Approach

**Baseline.**
- The unchanged Part 1 kernel (`part1/src/transpose.cpp`): a sequential double loop with no hand unrolling and no source "pollution".
- Compiled with full optimization: GCC 8.5 `-O3 -march=native`.

**Code generation.**
- `scripts/gen_kernel.py` prints a complete kernel for given parameters, with block sizes as compile-time constants:
  - 1-level tiling: **4 nested loops**, B1×B1 tiles.
  - 2-level tiling: **6 nested loops**, B1×B1 tiles split into B2×B2 sub-tiles.
- The innermost loop is unrolled in one of two ways:
  - The script prints the unrolled basic block of U statements followed by a remainder loop.
  - The script emits `#pragma GCC unroll U`.
- Optionally, the outermost tile loop is parallelized with OpenMP using `schedule(static)`, `schedule(static,1)` or `collapse(2) schedule(static)`.
- Every generated kernel is compiled with the same `-O3 -march=native` (plus `-fopenmp` for OpenMP) and linked with the **unchanged Part 1 harness**, so all three parts share one timing and validation method.

**Search** (`scripts/autotune.py tune`).
- Block sizes are square powers of two that divide the tuning sizes N = 1024 and 4096 evenly, as the handout requires.
- Each candidate is measured in 3 separate processes × 2 samples at both sizes. Its score is the geometric mean of the median GB/s over the two sizes.
- The search runs in four stages:
  - A: 1-level tiling, B1 ∈ {8, …, 512}.
  - B: 2-level tiling, B1 ∈ {64, …, 1024} × B2 ∈ {4, …, 64} with B2 < B1 (24 pairs).
  - C: unroll factors U ∈ {2, 4, 8} in both modes, applied to the best A and best B kernels; the un-unrolled kernels are re-measured as references.
  - D: three OpenMP schedules × {1, 2, 4, 6} threads on the best serial kernel. Threads are pinned to 6 physical cores of one socket with `OMP_PROC_BIND=close`, `OMP_PLACES=cores`. Data is first-touched on that socket's NUMA node.

**Final sweep** (`autotune.py final`).
- N from 32 to 8192, 8 processes × 2 samples per point (16 samples), in seeded random order.
- Methods: the baseline, the selected kernels, and Intel MKL `mkl_domatcopy` with 1 and 6 threads as a reference.
- Every output is validated element by element before and after timing.
- Effective bandwidth = 16·N² bytes / time.

## Tuning results (geometric mean of median GB/s over N = 1024 and 4096)

| Stage | Result |
|---|---|
| Baseline (untiled) | 1.67 GB/s |
| A: 1-level | **B1 = 8: 3.63**. B1 = 16 and 32: 2.4–2.6. B1 = 64–256: 2.3–2.4. B1 = 512: 1.74 |
| B: 2-level | Every B2 = 8 pair: 3.50–3.76 (best 256/8: **3.76**). B2 = 4, 16, 32 or 64: 2.36–2.80, nearly independent of B1 |
| C: unrolling | Best: 1-level B = 8, explicit U = 2: 3.83, against 3.82 for U = 1. All U = 2 and U = 8 variants (explicit or pragma) and pragma U = 4: 3.58–3.83. Explicit U = 4: 2.67–2.68 for both base kernels |
| D: OpenMP, 6 threads | collapse(2) 13.70, static,1 13.51, static 13.27. Scaling (static): 1 thread 3.47 → 2: 5.72 → 4: 9.53 → 6: 13.27 |

**Best block size.** The winning inner block is 8×8 doubles. A row of 8 doubles is 64 bytes, exactly one cache line. Inside an 8×8 tile, the 8 elements written to one row of B fill a whole cache line before the tile moves on. In the naive loop, by contrast, each line of B receives one 8-byte store and is likely evicted before its neighbors arrive (Part 1). Larger square tiles of 16–512 doubles keep more lines live: one per row of the tile in B, plus the rows of A. These evidently stop fitting comfortably in L1/L2 or the TLB, and the gain shrinks to about 1.4×.

**Are multiple blocking levels needed? No.**
- Every 2-level configuration with B2 = 8 performs about the same as the 1-level B = 8 kernel: 3.50–3.76 against 3.63 in tuning. In the final sweep they agree within the process-to-process variation, e.g. 3.10 and 3.06 GB/s at N = 4096.
- In the B1 × B2 grid, performance depends almost only on B2. An outer L2/L3-sized tile around the 8×8 tiles adds nothing measurable here.
- An 8×8 tile touches only 16 cache lines (1 KiB), which already fits in L1.

**Unrolling.**
- On top of the best tiling, unrolling gives **no measurable gain**. The best U = 2 kernel beat U = 1 by 0.3%, well within run-to-run noise.
- The assembly (`assembly/best_serial.s`, `best_1level.s`) shows why: GCC already vectorizes the loads of each 8-wide tile row with 256-bit `vmovupd`. The stores remain individual 8-byte `vmovlpd`/`vmovhpd` writes to 8 different rows of B, and unrolling does not change that instruction mix.
- The explicitly unrolled U = 4 kernels were about 30% slower for both base kernels. The pragma U = 4 kernels were not. The cause was not investigated: the U = 4 kernels' assembly was not exported. Presumably a code-generation difference.

**OpenMP mapping.**
- All three mappings of tile rows to threads perform within about 3% of each other at 6 threads (13.27–13.70).
- static and collapse(2) give each thread a contiguous band of A's rows (B's columns). static,1 deals out 8-row tile bands round-robin. With 8-row tiles all three are fine-grained enough to balance, and the inputs and threads sit on the same NUMA node.
- Scaling from 1 to 6 threads is 3.8×, short of 6×, as expected for a memory-bound copy.

## Final results (median GB/s; speedup over the baseline in parentheses)

| N | Baseline | 1-level B=8 | 2-level 256/8 | Best serial (B=8, U=2) | OpenMP, 6 threads | MKL, 1 thread | MKL, 6 threads |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 32 | 41.1 | 27.0 (0.66) | 25.1 | 15.1 | 4.4 (0.11) | 44.5 | 22.8 |
| 64 | 10.6 | 19.9 (1.9) | 23.1 | 14.4 | 11.7 | 42.7 | 17.5 |
| 128 | 3.83 | 17.3 (4.5) | 17.3 | 16.2 | 21.7 (5.7) | 27.3 | 52.9 |
| 256 | 3.15 | 12.2 (3.9) | 11.1 | 11.4 | 26.4 (8.4) | 19.9 | 43.2 |
| 512 | 2.34 | 7.69 (3.3) | 7.28 | 7.07 | 19.5 (8.3) | 19.4 | 43.0 |
| 1024 | 2.55 | 4.28 (1.7) | 4.44 | 4.96 | 16.5 (6.5) | 9.10 | 35.4 |
| 2048 | 1.09 | 2.69 (2.5) | 3.09 | 3.36 | 13.3 (12.2) | 16.3 | 30.0 |
| 4096 | 1.10 | 3.10 (2.8) | 3.06 | 3.00 | 10.8 (9.8) | 14.3 | 22.9 |
| 8192 | 1.16 | 3.11 (2.7) | 3.11 | 3.05 | 9.31 (8.0) | 12.9 | 23.3 |

1. **Tiling fixes the naive kernel's cache-line waste.**
   - At N ≥ 128, once B no longer fits in L1/L2, tiling gives 3.3–4.5× at 128–512 and 2.5–3.1× at 2048–8192.
   - At N = 32 the whole problem (16 KiB) fits in L1, so the plain loop is fastest and the tiled loop's extra loop overhead costs 34–63%.
   - The three serial tuned kernels (1-level, 2-level, unrolled) are indistinguishable at N ≥ 128 given the variation described below.
2. **OpenMP adds 3–4× at large N.**
   - Versus the best serial kernel: 4.0× at N = 2048, 3.6× at 4096, 3.1× at 8192.
   - Versus the baseline: 8–12× at N ≥ 2048.
   - At N = 32–64, the fork/join cost of the parallel region dominates.
3. **MKL is still ahead.**
   - Single-thread MKL is 4.2–4.9× faster than the best tuned serial kernel at N ≥ 2048.
   - 6-thread MKL is 2.1–2.5× faster than our 6-thread kernel.
   - Our tiles still issue one 8-byte store per element (see above). A library can transpose 4×4 blocks in registers and write full 256-bit vectors, i.e. 4× fewer store instructions, and may use streaming stores. This is a hypothesis; MKL is closed source.
   - MKL's dip at N = 1024 (Part 1 shows the same) is not shared by the tiled kernels.

## Limitations

- **Process-to-process variation.** As in Part 2 (see `part2/analysis.md`), the same configuration can be up to 2.5× slower in one process than in another at N ≤ 1024, while samples within a process agree; the cause is unexplained. At N ≥ 2048 the ratio is ≤ 1.4×, except single-thread MKL at N = 2048 (1.6×). Hence:
  - Medians over 8 processes are reported, with min–max bars.
  - Differences smaller than this variation are not interpreted: the 1-level vs 2-level vs unrolled kernels, the three OpenMP schedules, and the unrolling gains.
  - Tuning used 3 processes per candidate, so close rankings within a stage are not significant.
- **Tuning sizes.** Tuning used N = 1024 and 4096. For N smaller than a tile the kernels run partial tiles; these sizes were not tuned separately, which is one reason the fixed choice loses at N = 32.
- **Uncontrolled conditions.** The node was shared and not reserved. Frequency and turbo could not be controlled. The cache-line explanations are inferred from timings and assembly; no hardware counters were used.

## Reproduce (ece000)

```bash
make part1-mkl part3-test
python part3/scripts/autotune.py tune  --stage-dir /tmp/$USER/hw5      # exports part3/src/generated/
python part3/scripts/analyze.py tune  part3/results/tune_<stamp>
python part3/scripts/autotune.py final --stage-dir /tmp/$USER/hw5
python part3/scripts/analyze.py final part3/results/final_<stamp>     # -> plots/plot-part3.pdf
```
