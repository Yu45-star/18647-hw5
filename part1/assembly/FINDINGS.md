# Part 1: What the compilers did to the naive transpose

Every variant compiles the same kernel, [`part1/src/transpose.cpp`](../src/transpose.cpp):

```cpp
for (std::size_t i = 0; i < n; ++i)          // line 9
    for (std::size_t j = 0; j < n; ++j)      // line 10
        B[j * n + i] = A[i * n + j];         // line 11
```

The kernel reads A contiguously (stride 1) and writes B with a stride of `n` doubles. All evidence below comes from ece000: GCC 8.5.0 and Clang 20.1.8 targeting an Intel Xeon E5-2620 v3 (Haswell, AVX2). The files in this directory were produced by `make part1-assembly`. Each variant has these files:

| File | Contents |
|---|---|
| `<variant>.s` | Kernel assembly |
| `<variant>.remarks.txt` | Optimization remarks: GCC `-fopt-info-*` or Clang `-Rpass*` |
| `<variant>.cmd.txt` | Compile command |
| `gcc_auto_parallel.cpp.157t.parloops2` | GCC auto-parallelization pass dump |

## 1. Vectorization (GCC `-O3 -march=native`; Clang is equivalent)

GCC reports `transpose.cpp:10:35: note: loop vectorized` for the inner `j` loop. It reports `not consecutive access` for the store to `B`. The outer loop is not vectorized: `9:31: not suitable for strided load`.

The vectorized inner loop (`gcc_native.s`, label `.L4`):

```asm
.L4:
    vmovupd      (%r8), %ymm0            # one 256-bit load: A[i][j..j+3] (contiguous)
    addq         $32, %r8
    vmovlpd      %xmm0, (%rcx)           # B[j  ][i]
    vmovhpd      %xmm0, (%rcx,%rax)      # B[j+1][i]   rax = 8n bytes (one row of B)
    vextractf128 $0x1, %ymm0, %xmm0
    vmovlpd      %xmm0, (%rcx,%rax,2)    # B[j+2][i]
    vmovhpd      %xmm0, (%rcx,%r9)       # B[j+3][i]   r9 = 24n bytes
    addq         %r10, %rcx              # r10 = 32n bytes: B moves down 4 rows
    cmpq         %r14, %r8
    jne          .L4
```

Only the **loads** are vectorized. AVX2 has no scatter instruction, so the four results go out as four scalar 8-byte stores. Each store is `8n` bytes from the previous one, so every store touches a different cache line, and at large N a different 4 KiB page. The remark `can't use a fully-masked loop because an access isn't contiguous` says the same thing. When `n ≤ 3`, the `cmpq $2` check sends the loop to a scalar path.

Clang 20 makes the same choice: `remark: vectorized loop (vectorization width: 4, interleaved count: 1)`. On the Mac, Apple clang for arm64 decided the vectorization was "not beneficial".

**Implication:** vectorization removes load instructions but not the strided-store traffic. That traffic causes cache-line and TLB misses that dominate once B no longer fits in cache. So `-O3 -march=native` should help mainly when the matrices fit in cache. This is a hypothesis; the measurements test it by comparing `gcc_o1`, `gcc_novec` and `gcc_native`.

## 2. Loop transformations

- Interchanging the two loops would not remove the strided access. It would only move it from the stores to the loads.
- Under `-O3`, GCC 8 did not block the loop nest. The `-floop-nest-optimize` variant (`gcc_graphite`) tests whether Graphite does. Its assembly and remarks are in `gcc_graphite.*`.

## 3. Automatic parallelization (GCC `-ftree-parallelize-loops=6`)

Three independent pieces of evidence show the loop was parallelized:

1. Remark: `transpose.cpp:9:31: note: parallelizing outer loop 1`. The outer `i` loop is split across threads, and each thread runs the vectorized inner loop above.
2. The pass dump `gcc_auto_parallel.cpp.157t.parloops2` contains the generated parallel region.
3. Only `gcc_auto_parallel.s` calls `GOMP_parallel`. It does so after a runtime trip-count check:

   ```asm
   cmpq   $10, %r12          # dump: if (_50 > 10) -> parallel version, else serial
   ...
   call   GOMP_parallel
   ```

The parallel path runs only when that trip count exceeds 10, so every benchmark size (N ≥ 32) runs in parallel. Every call to `transpose()` enters and leaves a parallel region. The benchmark records the thread count it actually observed in the `max_threads_observed` column. My hypothesis is that this fixed overhead makes the auto-parallel version slower than serial for small N, and that it helps only for large N.

Clang has no built-in auto-parallelizer, and Polly is not available in the installed Clang 20 (see `part1/results/flag_probe.txt`).

## 4. Baseline (`-O1`)

GCC 8 does not run the loop vectorizer at `-O1`. This is confirmed: `gcc_o1.s` contains no 256-bit vector instructions, since `grep -cE "vmovupd|ymm"` returns 0. The baseline copies one scalar double per iteration.

## 5. Toolchain capabilities (from `part1/results/flag_probe.txt`)

| Optimizer | Status |
|---|---|
| GCC Graphite / ISL (`-floop-nest-optimize`) | Available; variant `gcc_graphite` |
| Clang Polly (`-mllvm -polly`) | Not available in Clang 20.1.8 on ece000 |
| Intel `icpx` | Not installed. Intel's compiler was not tested; the environment was not modified |
| Intel MKL | Uses the AVX2 code path (`mkl_cbwr_get_auto_branch`) and runs on 1 thread (`mkl_get_max_threads=1`) |
