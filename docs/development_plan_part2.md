# HW5 — Part 2 Development Plan

**18-647 | Matrix Transpose: Performance and Productivity**  
**Scope:** Part 2 — Sparse Matrix Transpose (CSR)  
**Deadline:** December 1, 2026

## 1. Objectives and boundaries

The handout requires (1) a trivial CSR transpose that loops over columns and scans input rows, compiled with `-O1`; (2) the same algorithm with advanced compiler optimization, including attempts at vectorization, automatic parallelization and high-level loop transformations, with assembly investigation; (3) a high-performance library transpose. Produce one performance plot in GB/s and a brief description and analysis. The input is a square double-precision matrix; the output must be a materialized CSR representation of its transpose, not merely a CSC view of the input.

Use C++17 for kernels, Python for experiment orchestration and plots. Reuse the verified Part 1 workflow and existing remote environment. Do not change Part 1 results or implement Part 3 here. All sizes, densities, timing budgets and selection rules below are proposed experimental choices, not handout mandates. No performance results are assumed.

**Academic integrity:** Use only course-permitted models and access tiers (CMU-provided or free tiers, as specified in the handout), retain complete transcripts/prompt lists, cite sources where appropriate, and submit individual work. Confirm Claude Code's access tier is permitted before continuing; ask the instructor if uncertain.

## 2. Environment and repository

MacBook: development, non-MKL correctness tests, optional plotting. ECE `ece000`: official measurements. Verified environment: Xeon E5-2620 v3, two sockets, six physical cores/socket, 24 logical CPUs, AVX2; GCC 8.5.0, Clang 20.1.8, Python 3.11.13, oneMKL 2025.0.1. OpenMP and both MKL smoke tests passed. GCC Graphite available; Clang Polly and icpx unavailable at the Part 1 probe. No new dependencies or remote environment modifications are planned.

```bash
cd /afs/ece.cmu.edu/usr/$USER/hw5
source setup_env.sh
cd 18647-hw5  # existing repository; adjust only if its actual name differs
```

Inspect the current repository before implementing; its latest code and revised Part 1 plan are authoritative for naming conventions. Suggested additions:

```text
part2/
  src/
    csr_matrix.hpp
    transpose.hpp
    transpose.cpp
    transpose_mkl.cpp
    benchmark.cpp
  scripts/
    run_benchmark.py
    analyze.py
  assembly/
  results/
plots/plot-part2.pdf
docs/development_plan_part2.md
```

Extend the root Makefile and README without breaking Part 1. Mirror existing `part1-*` targets with `part2-probe`, `part2-baseline`, `part2-compiler`, `part2-mkl`, `part2-all`, `part2-test`, `part2-asan`, `part2-assembly`, `part2-variants`. Match existing script CLI and CSV conventions where practical. Keep environment, binaries and large intermediates out of Git.

## 3. CSR data contract and generation

Use zero-based CSR with `n`, `row_ptr` (length n+1), `col_indices` and `values` (length nnz). Use 32-bit signed indices compatible with MKL LP64 (`MKL_INT`); assert ABI compatibility in the MKL adapter. Compute sizes/products with 64-bit arithmetic before narrowing; reject invalid or overflowing configurations. `row_ptr[0]=0`, `row_ptr[n]=nnz`, pointers nondecreasing, column indices in [0,n), sorted and unique within each row. Values are finite and nonzero. Empty rows/columns and all-zero matrices must be supported in correctness tests (document any MKL-specific zero-nnz handling explicitly).

Generate deterministic, uniformly sampled unique columns per row, sorted before writing CSR. For a requested density d, choose total K=round(d*n*n), distribute K as floor(K/n) entries per row with one extra in K mod n randomly selected rows, then sample columns without replacement per row. This avoids duplicate entries and dense n*n allocation; it is a balanced-row random ensemble, not a fully independent Bernoulli model. Use fixed seed (e.g. 42), deterministic nonzero values, and report actual nnz and density K/n². Do not silently round small densities to one entry per row. Use the same input for every variant; persist seed and a deterministic input fingerprint and check fingerprints across compiler binaries. Prefer a specified portable PRNG sampling scheme or a shared generated fixture if standard-library differences cause mismatches. Generate outside timing. A second seed is optional sensitivity testing, not part of the primary sweep.

## 4. Implementations

### 4.1 Baseline and compiler variants

One shared source file for all non-library compiler variants. Suggested interface: `transpose_csr_scan(const CSR& input, CSR& output)` or the existing project's equivalent raw-array interface. Preallocate output arrays with known dimensions and nnz outside timing. The function must reconstruct all output row pointers, indices and values on every call.

Algorithm (pseudocode):

```text
pos = 0
for c in 0..n-1:
    output.row_ptr[c] = pos
    for r in 0..n-1:
        for k in input.row_ptr[r]..input.row_ptr[r+1]-1:
            if input.col_indices[k] == c:
                output.col_indices[pos] = r
                output.values[pos] = input.values[k]
                pos += 1
output.row_ptr[n] = pos
```

Intentionally scan all row entries: no binary search, early break, counting prepass, prefix sum, manual blocking, SIMD intrinsics or explicit OpenMP. This fixes the comparison algorithm across compilers and implements the handout's trivial column-oriented scan. Complexity is Θ(n(n+nnz)); at fixed density d, Θ(n²+d*n³). The loop-carried output cursor and conditional stores may inhibit vectorization or auto-parallelization; that is a legitimate finding, not a reason to change the baseline. No claim of parallel execution without evidence.

### 4.2 MKL library

Reuse the already verified LP64 API sequence: `mkl_sparse_d_create_csr` (zero-based, row starts `row_ptr.data()`, row ends `row_ptr.data()+1`), `mkl_sparse_convert_csr(A, SPARSE_OPERATION_TRANSPOSE, &B)`, `mkl_sparse_d_export_csr`, `mkl_sparse_destroy`. Keep input arrays alive for the full handle lifetime. Check every status and dimensions/index base. Export pointers are borrowed from the output handle; never free them separately or access after destruction. Convert row starts/ends into canonical row_ptr for validation if needed. Compare mathematically even if output indices are not sorted; do not time sorting or copying merely for validation. Use RAII or explicit cleanup on all failure paths. Do not invoke a lazy transpose descriptor or CSC reinterpretation in place of materialized CSR.

**Timing contract:** create input handle outside measurement. Each timed MKL conversion starts with a fresh null output handle and produces a new materialized CSR handle. The API internally allocates output storage; this allocation is unavoidable and included. Export, correctness checks and handle destruction are outside the measured interval. For batched tiny calls, measure conversion-only intervals and sum them, destroying each handle between calls; use the same per-call interval protocol for all methods if batching cannot be implemented consistently. Measure timer overhead separately, increase repetitions when needed, and report tiny-size limitations; never subtract an arbitrary overhead. Do not retain unbounded output handles. Report optional conversion+destroy lifecycle timing separately if useful, not mixed into the primary plot. The baseline uses preallocated output; explicitly disclose this allocation asymmetry. No extra copy from MKL's owned output is required for the primary measurement because the result is already materialized CSR. If an application-owned output benchmark is added, label it separately.

Set MKL to one thread in code and environment; disable dynamic threading. Reuse verified link flags `-I"$MKLROOT/include" -L"$MKLROOT/lib" -Wl,-rpath,"$MKLROOT/lib" -l:libmkl_rt.so.2 -lpthread -lm -ldl`. Keep MKL and GCC OpenMP auto-parallel executables separate to avoid loading competing runtimes unnecessarily.

### 4.3 Correctness reference (not a plotted method)

Implement independent counting + prefix sum + scatter, O(n+nnz), only for validation. For tiny cases also compare to a dense oracle or explicit expected arrays. Validate input and output dimensions, pointer monotonicity, final nnz, index bounds, unique columns, and every transposed coordinate/value. For MKL use rowwise canonical comparison if ordering differs; do not require undocumented order. Check before and after timed measurements. Poison/reset output before validation runs to detect unwritten slots, outside timing. Test n=1, identity, asymmetric matrix, empty row/column, all-zero, single nonzero, dense CSR, odd sizes and random sparse cases. Test deliberate bad kernels (copy, dropped entry). Sanitizers on local non-MKL code; handle zero-nnz library cases without fabricating a library success. No large dense reference allocations.

## 5. Performance metric

For double values (8 bytes) and 32-bit indices/pointers (4 bytes), one canonical CSR representation occupies S=12*nnz+4*(n+1) bytes. Define useful effective bytes as one input plus one output:

```text
bytes = 2*(12*nnz + 4*(n+1))
GB/s  = bytes / time_per_transpose_seconds / 1e9
```

Use this identical logical payload definition for all methods, independent of MKL internal representation. It is NOT measured DRAM traffic: the scan baseline repeatedly reads data, whereas the library may allocate and perform other work. Do not count repeated scans in the primary numerator. Report elapsed time and speedup as supplementary CSV/analysis metrics, especially when baseline effective bandwidth is very small. Exclude input generation, correctness checks, logging and user-side allocation from timing; disclose MKL internal allocation as above.

## 6. Compiler experiments and assembly

Reuse Part 1's actual variant table and supported flags, not its winner. Expected candidates: `gcc_o1`, `gcc_o2_native`, `gcc_o3`, `gcc_native`, `gcc_novec`, `gcc_unroll`, `gcc_graphite`, `gcc_auto_parallel`, `clang_o3`, `clang_native`, `clang_unroll`. Keep probes conditional; inspect actual flags in Makefile. Baseline is GCC -O1. Compile identical kernel source separately from fixed -O2 harness, no LTO. Record exact command and compiler version. Attempt GCC auto-parallelization (e.g. six threads as in Part 1), link proper runtime; no hand parallelization. Generate assembly and optimization diagnostics for baseline, best serial, no-vectorization, Graphite and auto-parallel, plus relevant other candidates. Inspect vector/scalar loads/stores, branch/conditional matching, loop structure, runtime calls and actual hot path. Distinguish accepted flags from actual transformations; `-march=native` alone is not proof of SIMD. Document failed/missed transformations and why if supported by diagnostics.

## 7. Experimental grid and runtime controls

Primary density: 1%. Candidate dimensions: 128, 256, 512, 1024, 2048, 4096. Pilot dimensions: 128, 512, 1024 (extend to 2048/4096 only after timing evidence). Supplementary density sensitivity: 0.1% and 5% on a smaller grid, e.g. 256, 512, 1024. Prioritize the primary sweep; optional densities must not delay Part 3. At N=4096 and 1%, a full scan performs roughly 687 million nonzero comparisons plus row traversal per call; at 5% roughly 3.44 billion. Use the pilot to cap runtime rather than blindly using dense Part 1 sizes.

- Pilot: 1 warm-up and 3 samples per eligible variant and size. Test largest candidate one at a time. Estimate total time before launching final sweep.
- Final: target 7–10 samples, up to 3 warmups for cheap calls, adaptive batches for small matrices (roughly 20 ms accumulated measured work). For expensive calls use batch=1 and a common reduced repeat count (minimum 3) across methods at that size, documented in metadata. Suggested soft cap: 2 s per single baseline call; if exceeded, drop that size from primary comparison or reduce the entire grid with explanation. Use subprocess timeout (e.g. 120 s per configuration), log errors, no silent zeros. Set an overall experiment budget before starting (suggested 20–30 minutes for primary runs; adjust from pilot). Never allow timeout to silently bias winner selection.
- Use steady_clock, preserve external kernel calls, randomized reproducible order of configurations, and record actual batch count. Use repeated inputs (warm-cache protocol), same seed and data per comparison. Recheck correctness after measurement. Save all raw samples.
- Serial tests pinned to one allowed logical CPU using taskset. For auto-parallel use six distinct physical cores on one socket when allowed; verify with lscpu -e and allowed CPU mask, do not assume IDs. Record affinity, first-touch policy, requested and observed threading where possible. Check shared-node load and vmstat; avoid active swapping. No claim of exclusive node access.

## 8. Automatic benchmark and selection

Adapt existing Part 1 scripts; do not hardcode measured values. Suggested modes: smoke, pilot, final, optional density. Build/probe variants, capture metadata and logs, run subprocesses with timeouts, validate CSV schema and sample counts, and fail visibly on errors. Preserve separate raw pilot and final files; do not overwrite Part 1. Save input fingerprints and verify equality across variants for every (n,density,seed). Use geometric mean of median speedups over baseline across the same successful primary pilot sizes to select one fixed best serial compiler; close ties (within 2%) favor simpler flags. Require complete common pilot coverage for candidates; record exclusions and reasons. Report per-size winners separately as supplementary analysis, not an oracle curve. Keep auto-parallel candidate separately labeled, including whether parallelization actually occurred. If it wins overall, identify it in results while retaining serial comparison. Use fresh final runs of baseline, best serial, MKL single-thread and auto-parallel candidate (if build and correctness succeed). Optional matched six-thread MKL comparison only if time permits.

Suggested CSV fields (align names with Part 1 implementation):

```text
run_id,host,phase,variant,compiler,flags,n,density_requested,density_actual,nnz,seed,input_hash,threads_requested,cpu_affinity,repetition,batch_count,elapsed_seconds,time_per_call_seconds,effective_bytes,bandwidth_gbps,correct,status
```

Retain raw CSVs, summary CSV (median/min/max/IQR/count, speedup), compiler selection table, run metadata (git revision, versions, flags, timing policy, machine/load, thread settings, seed, date), logs and relevant assembly. Validate positive timings, finite bandwidth, complete groups, correct results, consistent payload and recomputed GB/s. Investigate noise and record any excluded run; never invent results.

## 9. Plot and write-up

Produce `plots/plot-part2.pdf` in the same style as the actual Part 1 plot / earlier Excel template. Primary plot: N on x-axis (base-2 log suggested), median useful GB/s on y-axis, fixed 1% requested density, GCC -O1, best serial compiler, MKL one thread, and labeled auto-parallel candidate. Because library and baseline may differ by orders of magnitude, a log y-axis is acceptable if clearly labeled; omit invalid values rather than replacing with zero. Optionally include density sensitivity in summary CSV or supplementary panel only if it improves interpretation without sacrificing the required primary comparison. Include host, density, metric and thread context. Save template-compatible data CSV alongside results. Use one required PDF for Part 2.

Write a short results discussion answering: which compiler flags helped and why; what assembly actually shows; whether auto-parallelization occurred; how scaling and density relate to scan complexity; how MKL compares in measured bandwidth/time; why effective bandwidth differs from actual traffic; allocation asymmetry and shared-node limitations. The reference algorithm's theoretical complexity does not establish MKL's internal algorithm; avoid claims about proprietary implementation without evidence. All numeric conclusions must come from actual ECE measurements.

## 10. Implementation sequence and acceptance gates

| Stage | Acceptance criterion |
|---|---|
| A. Review | Inspect revised Part 1 files and handout; reconcile naming and timing assumptions; no environment reinstall. |
| B. Local code | CSR generator, scan kernel, reference, harness and tests compile on Mac; warnings/sanitizers clean; deliberate faults rejected. |
| C. Remote validation | Git sync; GCC/Clang/MKL build and run on ECE; input fingerprints agree; assembly reports produced. |
| D. Pilot | All valid candidates measured on common sizes; runtime budget and final grid confirmed; winner selection reproducible. |
| E. Final | Fresh measured CSVs for all primary methods; correct output and consistent metric; failures documented. |
| F. Analysis | PDF and summary generated from CSV, assembly findings and limitations written, README commands tested. |

Stop after local implementation and tests to report changed files, assumptions, tests and remote commands to the student. The student runs remote validation and shares real outputs; then adapt scripts/parameters and execute the pilot/final run through the existing workflow. Do not claim ECE results before execution. Never overwrite previous results or commit without user approval.

Final submission: Part 2 C/C++ sources and required helpers under part2/src, scripts, plot-part2.pdf, brief analysis and reproducible build/run instructions; include full AI records in ai/. Keep dependency instructions in root README/Makefile/requirements. Confirm a fresh checkout can build and run smoke tests. Final Canvas text box requires actual work hours and run instructions separated by an empty line. Open issues: latest Part 1 repository interface, actual timing feasibility and observed compiler/MKL behavior; these require inspection and experiments, not assumptions.

## 11. Review amendments (2026-11-29, implementation decisions)

Where these conflict with earlier sections, they take precedence.

1. **Portable generator.** `<random>` distributions are implementation-defined; libc++ on macOS and libstdc++ on ece000 differ. The generator therefore uses:
   - SplitMix64 with unbiased rejection sampling
   - a partial Fisher–Yates shuffle to choose the `K mod n` rows that get one extra nonzero
   - Floyd's algorithm with a marker bitmap for unique columns in each row

   Each value is `r*n + c + 1`: exact, unique and nonzero. `--test` checks two golden fingerprints recorded on macOS: (257, 0.01, 42) and (64, 0.30, 7). If ece000 produces the same fingerprints, the generator is portable.
2. **Layout.**
   - Sources live in `part2/src`: `csr.hpp`, `transpose.hpp/.cpp`, `backend.hpp`, `backend_native.cpp`, `transpose_mkl.cpp`, `bench_util.hpp`, `benchmark.cpp`.
   - The kernel translation unit contains only the scan loop.
   - `backend.hpp` defines a single timing contract: `prepare` (untimed), `run` (timed), `result` (untimed) and `release` (untimed).
3. **Timing.** All methods use the same per-call protocol: each `run()` is timed on its own, and a sample is the sum over a batch calibrated to about 20 ms. `release()` (MKL output-handle destruction) runs between calls, outside timing. The median empty-interval timer overhead is printed in the metadata; it is never subtracted.
4. **MKL.**
   - `mkl_set_interface_layer(MKL_INTERFACE_LP64)` and the threading layer are set before any other MKL call, and `static_assert(sizeof(MKL_INT)==4)` checks the integer width.
   - Each timed call is `mkl_sparse_convert_csr` only. Export and destroy times are printed as stderr diagnostics, which would reveal lazy conversion.
   - Exported pointers are borrowed and copied into canonical CSR outside timing.
   - If MKL rejects a case with nnz = 0, the test suite reports it as SKIP with the status code.
5. **Validation.** Every method's output is checked against an independent counting-sort reference. Before validation calls, outputs are poisoned with sentinels. For n ≤ 128 a dense oracle also checks the reference itself. Each benchmark row carries `input_hash` and a canonical `output_hash`, and the scripts reject any (n, density, seed) group with more than one of either.
6. **Selection.** The baseline is excluded from the candidates. Ties within **1%** (not 2%) go to the variant with fewer flags. This follows the Part 1 experience, where a wider tie band selected a variant slower than the baseline.
7. **Auto-parallelization.** The `pos` output cursor is a loop-carried dependence, so the auto-parallelizer is expected to refuse the loop. The variant is still attempted and measured, and its label carries the requested and observed thread counts.
8. **Grid.** Pilot: 128, 512, 1024 and 2048 at 1%, 2 rounds × 3 samples. Final: 128–4096 at 1%, 2 rounds × 5 samples (8192 optional). Density sensitivity: 0.1% and 5% at 256, 512 and 1024.
9. **MKL timing revision (after the ece000 pilot `pilot_20261129_114405`).**
   - **Problem.** With one input handle reused across calls, every timed `mkl_sparse_convert_csr` took about 0.5 µs for all N from 128 to 2048, which works out to as much as about 1900 GB/s. That is physically impossible, so the measurement was not timing a transpose. MKL evidently keeps state in the source handle after the first conversion.
   - **Revised protocol.** Each timed call runs `convert_csr(TRANSPOSE)` plus `export_csr` on a freshly created input handle. Between calls, outside timing, the output handle is destroyed and the input handle is destroyed and re-created; `create_csr` only records array pointers. Including export in the timed interval guards against a conversion that defers its work until export.
   - **Data handling.** The MKL rows of that pilot are invalid and are not used for any conclusion. Its compiler-variant rows are unaffected.
   - **nnz = 0.** MKL 2025.0.1 returns status 2 (`SPARSE_STATUS_ALLOC_FAILED`) from `convert_csr` when nnz = 0. The test suite reports this as SKIP; the primary sweep never has nnz = 0.
10. **Final-run protocol revision (after `final_20261129_115448`).**
    - **Observation.** Within each job the samples agreed to within a few percent, but the same configuration shifted by about 2× between the two rounds, i.e. between processes. For example, `gcc_o1` at N=512 took 3.85 ms per call in one round and 1.60 ms in the other. The pilot had shown no such shifts.
    - **Hypothesis.** Other users' work ran on the SMT sibling of the pinned CPU and shared its physical core. This has not been verified.
    - **Change.** `final` and `density` now run 5 rounds × 2 samples, so each configuration is measured in 5 separate processes. The driver also records `sibling_busy`, the busy fraction of the pinned CPUs' SMT siblings during each job, read from `/proc/stat`.
    - **Analysis.** `analyze.py final` writes `contention.csv`, which compares median times with the sibling busy and with it idle. This is a diagnostic only: every sample still enters the medians and the plot.
    - **Data.** `final_20261129_115448` and `density_20261129_115711` are kept as evidence of the issue. The re-run supersedes them for the plot.
11. **Contention diagnosis and a pre-declared exclusion rule (after `final_20261129_120234`).**
    - **What the 5×2 re-run showed.**
      - Within a process, samples still agreed closely. Between processes, the same configuration still shifted by almost exactly 2.0×, at N = 128–2048 and for every method, including MKL. At N = 1024, MKL measured 93 µs in some processes and 216 µs in others.
      - The SMT-sibling hypothesis is not supported: siblings were at most 25% busy in all but 2 of the samples.
    - **New hypothesis.** Another user's runnable process was scheduled on the *same* pinned CPU, and time slicing halved our share. `taskset` restricts where our process runs; it does not reserve the CPU.
    - **Instrumentation.**
      - The harness now prints a per-sample `cpu_share` column: process CPU time (`std::clock`) divided by wall time × threads, measured over each sample's batch.
      - A local check behaved as expected. Without contention every sample read about 0.997–0.999. With 16 CPU hogs on 8 cores, one sample dropped to 0.74 and was about 1.7× slower. Other slowed samples kept a share of about 0.98, so `cpu_share` detects time slicing but not every kind of interference.
      - The driver also records `invol_ctx_switches` per job.
    - **Rule, declared before the next run.**
      - A serial sample with `cpu_share < 0.9` was time-sliced, so its wall-clock time includes waiting. It is excluded from the plotted medians (`summary.csv`).
      - All samples stay in `raw.csv` and in `summary_all.csv`. `contention_rule.csv` lists the excluded counts.
      - A configuration with fewer than 4 remaining samples keeps all of its samples and prints a warning.
    - **Rounds.** `final` and `density` use 8 rounds × 2 samples.
