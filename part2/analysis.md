# HW5 Part 2: Sparse CSR Transpose, Approach and Results

Plot: [`plots/plot-part2.pdf`](../plots/plot-part2.pdf), with data in [`plots/plot-part2-data.csv`](../plots/plot-part2-data.csv) (template "Data" layout).

Measurements, all on ece000:

| Run | Directory |
|---|---|
| Final sweep | [`results/final_20261129_121428/`](results/final_20261129_121428/) |
| Density sensitivity | [`results/density_20261129_121653/`](results/density_20261129_121653/) |
| Compiler pilot | [`results/pilot_20261129_114405/`](results/pilot_20261129_114405/) |

Assembly evidence: [`assembly/FINDINGS.md`](assembly/FINDINGS.md). Design decisions: [`docs/development_plan_part2.md`](../docs/development_plan_part2.md), §11.

## Approach

**Data.**
- Square n×n matrices in zero-based CSR: `double` values with 32-bit indices, as in MKL LP64.
- A portable deterministic generator (SplitMix64) places K = round(0.01·n²) nonzeros. Every row gets ⌊K/n⌋ or ⌊K/n⌋+1 of them, in uniformly sampled distinct columns.
- Value `r·n+c+1` (exact, unique, nonzero) identifies each entry.
- Every method gets the same matrix (seed 42). Golden fingerprints, generated on macOS, match on ece000, and every run checks `input_hash`.

**Methods.**
1. **Baseline**, as the handout prescribes (`src/transpose.cpp`): loop over the columns c; for each c, scan every row r and every entry of that row. When `ci[k] == c`, append (r, v) to output row c. There is no early exit, search, or counting pass; the work is Θ(n·(n+nnz)) per call. Compiled with GCC 8.5 `-O1`.
2. **Best compiler.** The same source was built with 10 serial GCC/Clang variants plus GCC auto-parallelization (`-ftree-parallelize-loops=6`). Clang Polly and Intel icpx are not available. The pilot (N = 128–2048, 2 processes × 3 samples) ranked the serial variants by geometric-mean speedup over `-O1`, with the baseline excluded. **Clang 20 `-O3 -march=native -funroll-loops`** won at 1.13×.
3. **Library.** oneMKL 2025.0.1 Inspector-Executor: `mkl_sparse_convert_csr(A, SPARSE_OPERATION_TRANSPOSE, &B)` followed by `mkl_sparse_d_export_csr`. This produces a materialized CSR of the transpose. The sequential threading layer is selected in code; a 6-thread run is shown separately.

**Measurement.**
- Every call is timed individually with `steady_clock`, and one sample is the sum over a batch calibrated to ≥ 20 ms.
- Serial runs are pinned to CPU 2 with `taskset`. The 6-thread runs use 6 physical cores of the same socket.
- The final sweep has 16 samples per point: 8 separate processes × 2 samples, in seeded random order.
- **Correctness.** Before and after timing, every output is compared exactly against an independent counting-sort reference, with output slots poisoned with sentinels before the check. All methods produced the same canonical `output_hash` for every N.
- **Allocation asymmetry.** The baseline writes into preallocated arrays. MKL allocates its output inside the timed call, since its API offers no other way. Between calls, outside timing, MKL's input and output handles are destroyed and the input handle is re-created.

  This last step is necessary. In the pilot, the input handle was reused across calls, and conversions took about 0.5 µs at every N: up to about 1900 GB/s, which is impossible. So MKL keeps state in the source handle, and the pilot's MKL rows are not used.
- **Metric.** Effective bandwidth counts one CSR read plus one CSR written: 2·(12·nnz + 4·(n+1)) bytes per transpose, in GB/s with 1 GB = 1e9 B. This is a *logical* payload, identical for all methods. It is not the actual memory traffic: the scan baseline rereads `rp` and `ci` n times per call.

## Results (density 1%, median time per transpose and speedup over GCC -O1)

| N | nnz | GCC -O1 | Clang -O3 native unroll | GCC auto-par (1 thread ran) | MKL, 1 thread | MKL, 6 threads |
|---:|---:|---:|---:|---:|---:|---:|
| 128 | 164 | 45 µs | 115 µs (0.39×) | 80 µs (0.56×) | 3.9 µs (12×) | 11 µs (4×) |
| 256 | 655 | 472 µs | 692 µs (0.68×) | 882 µs (0.54×) | 10 µs (47×) | 17 µs (28×) |
| 512 | 2,621 | 1.93 ms | 1.42 ms (1.36×) | 3.38 ms (0.57×) | 42 µs (46×) | 53 µs (36×) |
| 1024 | 10,486 | 13.4 ms | 9.5 ms (1.40×) | 26.0 ms (0.52×) | 105 µs (127×) | 174 µs (77×) |
| 2048 | 41,943 | 102 ms | 52.8 ms (1.92×) | 148 ms (0.69×) | 689 µs (148×) | 582 µs (174×) |
| 4096 | 167,772 | 408 ms | 272 ms (1.50×) | 665 ms (0.61×) | 4.0 ms (101×) | 1.8 ms (226×) |

In effective bandwidth, the scan kernels reach 0.006–0.11 GB/s, single-thread MKL 1.0–2.5 GB/s, and 6-thread MKL 0.45–2.2 GB/s.

## Analysis

**1. The naive algorithm, not the compiler, dominates.**
- The scan does n·(n+nnz) inner iterations: 7×10⁸ at N=4096.
- MKL is 12× (N=128) to 148× (N=2048) faster on a single thread. At N=4096 it needs 4.0 ms for 168k nonzeros, about 24 ns per nonzero. The scan needs 7×10⁸ iterations for the same matrix. This is consistent with an O(n+nnz) counting/bucket transpose. MKL is closed source, so its internal algorithm is a hypothesis.
- No compiler flag changes the asymptotic work, so the best compiler variant is still 67–90× slower than MKL at N ≥ 1024.

**2. No compiler vectorized or parallelized the loop.**
- GCC tried if-converting the conditional stores and gave up: `not suitable for scatter store MASK_STORE`. Clang reports `value that could not be identified as reduction is used outside the loop`.
- The output cursor `pos` is incremented conditionally and used as a store index. That is a compress pattern, and AVX2 has no compress or scatter instruction.
- The same loop-carried cursor makes the column loop sequential, so GCC's auto-parallelizer did not parallelize it:
  - no `GOMP_parallel` appears in the assembly;
  - at most 1 thread was observed;
  - measured CPU share was 0.166, i.e. 1 of the 6 requested threads.

  The auto-parallel binary contains the ordinary `-O3 -march=native` kernel and is 0.52–0.69× the speed of `-O1`.

**3. Compiler differences come from branch layout and unrolling.** See `assembly/FINDINGS.md`.
- On a non-matching entry (about 99% of entries), GCC `-O1` executes one taken branch per element. GCC `-O2/-O3` executes two, because the loop-back jump follows a forward skip. Haswell sustains at most one taken branch per cycle, which is consistent with `-O2/-O3` (including the auto-parallel binary) being slower than `-O1` (0.5–0.7× here, 0.61× in the pilot at N=2048).
- Clang unrolls the entry loop by 4 with fall-through on non-matches: one taken branch per 4 entries. That only pays off when rows are long:
  - At 1% density, rows hold about 1.3 entries at N=128 and about 41 at N=4096. Clang is 0.39–0.68× at N ≤ 256 and 1.36–1.92× at N ≥ 512.
  - The density sweep shows the same effect at fixed N:

| N | Clang vs -O1 at 0.1% (0.3–1 entries/row) | at 5% (13–51 entries/row) |
|---:|---:|---:|
| 256 | 0.98× | 1.46× |
| 512 | 0.82× | 1.33× |
| 1024 | 0.77× | 1.72× |

  The "best compiler" choice therefore depends on row length. The pilot's single fixed choice (Clang, unroll) is best at the larger sizes and worse than `-O1` at the smallest.

**4. Parallel MKL helps only for large matrices.** With 6 threads, MKL is slower than 1-thread MKL up to N=1024 (0.35× at N=128, 0.60× at N=1024). It is 1.2× faster at N=2048 and 2.2× faster at N=4096, where it reaches 2.2 GB/s.

## Measurement variability and limitations

- **Per-process 2–2.5× shifts.** At N ≤ 2048, the same configuration ran about 2–2.5× slower in some processes than in others, for every method including MKL. Samples within one process agreed within a few percent. At N=4096 the scan kernels varied by only 1.1–1.2× across processes, while single-thread MKL still varied by 1.9×. This explains the long min–max bars in the plot. Two causes were tested and ruled out:
  - *Time slicing with other users' processes on the pinned CPU.* All 288 serial samples received ≥ 98.9% of wall time as CPU time, with 1–3 involuntary context switches per process.
  - *Load on the SMT sibling.* Siblings had a median busy fraction of 4%.

  The cause remains unexplained. Untested candidates include CPU frequency/power-state differences, physical page placement (L2 set conflicts) and shared-L3 interference from other users; ece000 was not reserved, with a load average of about 3–4 on 24 logical CPUs.
- **Which conclusions survive the variability.** The conclusions above are stated only where the direction is the same whether one uses the median of all 16 samples or the fastest process per configuration. MKL is ≥ 12× faster under both. Clang is slower at N ≤ 256 and faster at N ≥ 512 under both. Auto-parallel is slower at all N under both. The exact speedup factors at N ≤ 2048 carry roughly the uncertainty of one such 2× shift.
- **Discarded runs.** Two earlier final runs, `final_20261129_115448` (2 processes per point) and `final_20261129_120234` (5 processes), are kept as the evidence that led to the 8-process protocol. They are not used for the plot. The pre-declared exclusion rule (`cpu_share < 0.9`) removed no samples in the final run (`contention_rule.csv`).
- **Uncontrolled conditions.** Turbo and frequency could not be controlled. These are warm-cache, repeated-call measurements. Effective bandwidth is a logical-payload metric, and the cache and branch explanations are inferred from assembly and timing; no hardware counters were used.

## Reproduce (ece000)

```bash
make part2-all part2-test part2-assembly part2-probe
python part2/scripts/run_benchmark.py --mode pilot
python part2/scripts/analyze.py select part2/results/pilot_<stamp>
python part2/scripts/run_benchmark.py --mode final --parallel --stage-dir /tmp/$USER/hw5
python part2/scripts/analyze.py final part2/results/final_<stamp>       # -> plots/plot-part2.pdf
python part2/scripts/run_benchmark.py --mode density --stage-dir /tmp/$USER/hw5
python part2/scripts/analyze.py density part2/results/density_<stamp>
```
