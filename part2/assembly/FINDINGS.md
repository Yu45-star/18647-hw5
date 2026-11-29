# Part 2: What the compilers did to the naive CSR transpose

Every variant compiles the same kernel, [`part2/src/transpose.cpp`](../src/transpose.cpp):

```cpp
int pos = 0;
for (int c = 0; c < n; ++c) {                 // line 17
    trp[c] = pos;
    for (int r = 0; r < n; ++r)               // line 19
        for (int k = rp[r]; k < rp[r+1]; ++k) // line 20
            if (ci[k] == c) {                 // match: about 1 in n entries
                tci[pos] = r; tv[pos] = v[k]; ++pos;   // line 24 region
            }
}
```

Evidence comes from ece000 (GCC 8.5.0, Clang 20.1.8, Xeon E5-2620 v3 Haswell), produced by `make part2-assembly`. Each variant has these files:

| File | Contents |
|---|---|
| `<variant>.s` | Kernel assembly |
| `<variant>.remarks.txt` | Optimization remarks |
| `<variant>.cmd.txt` | Compile command |
| `gcc_auto_parallel.cpp.*.parloops2` | Auto-parallelization pass dump |

## 1. No vectorization, in any compiler

- **GCC** (`gcc_native.remarks.txt`):
  - It attempted to vectorize the `k` loop by if-converting the conditional stores into masked stores, then gave up: `20:35: note: not vectorized: not suitable for scatter store MASK_STORE`.
  - The stores go to `tci[pos]` and `tv[pos]`, where `pos` depends on how many earlier entries matched. That is a compress pattern. AVX2 has no compress or scatter instruction.
  - The outer loops report `not vectorized: multiple nested loops`.
- **Clang 20** (`clang_native.remarks.txt`):
  - `loop not vectorized: value that could not be identified as reduction is used outside the loop`. The conditionally incremented `pos` is not a recognizable reduction, because its value is used as a store index.
  - Clang instead reports `unrolled loop by a factor of 4 with run-time trip count`.

## 2. GCC -O2/-O3 is slower than -O1 because of branch layout

The hot `k` loop for GCC `-O1` (`gcc_o1.s`):

```asm
.L4:  addq  $1, %rax              # ++k
      cmpl  %eax, %ecx
      jle   .L3                   # end of row?    (normally NOT taken)
.L5:  cmpl  %r10d, (%rdx,%rax,4)  # ci[k] == c ?
      jne   .L4                   # no match       (taken ~99% of the time)
      ...store tci[pos], tv[pos]; ++pos...
      jmp   .L4
```

The same loop for GCC `-O2 -march=native` (`gcc_o2_native.s`; `-O3` is the same):

```asm
.L5:  cmpl  %r11d, (%rdx,%rax,4)  # ci[k] == c ?
      jne   .L4                   # no match       (taken ~99%)
      ...store block...
.L4:  incq  %rax                  # ++k
      cmpl  %eax, %r10d
      jg    .L5                   # loop back      (taken)
```

The instructions are equivalent; only their arrangement differs. On a non-matching element, which is the common case, the `-O1` layout executes **one taken branch** per iteration, while the `-O2/-O3` layout executes **two** (forward `jne` + backward `jg`). Haswell sustains at most one taken branch per cycle, so the `-O2/-O3` loop needs at least 2 cycles per element against about 1 for `-O1`.

This matches the pilot at N=2048: 127 ms per call for `-O2 -march=native` and `-O3`, against 78 ms for `-O1`, a ratio of about 1.6. At small N, the per-row overhead (reading `rp[r]` and `rp[r+1]`, about n² per call) is a larger share of the work, and the gap shrinks. This explanation is inferred from the assembly and the timings; branch counters were not measured.

## 3. Automatic parallelization: refused

- `gcc_auto_parallel.s` contains **no** `GOMP_parallel` call. No variant's assembly contains one (`grep -l GOMP_parallel part2/assembly/*.s` returns nothing), and at run time at most 1 thread was observed.
- The `c` loop carries the dependence `pos`: each output row begins where the previous one ended. So the outer loop is not independent, and GCC's parloops pass does not parallelize it. The inner loops have the same dependence.
- `gcc_auto_parallel.s` and `gcc_o2_native.s` are identical, including every `.p2align` directive, apart from the operand order of one `cmpq`. The instruction lengths are the same, so the layout inside the object file is the same too. An earlier hypothesis blamed a different code alignment; this rules out that hypothesis at the object-file level.
- In the pilot, `gcc_auto_parallel` was nonetheless about 2× slower than `gcc_o2_native` at N=1024. Its only build difference is the link step: it links libgomp because of `-ftree-parallelize-loops`, which can move the function to a different place in the final executable.
- The first final run then showed per-process timing shifts of about 2× for *every* serial method (see the run notes in `part2/analysis.md`). So this gap is not attributed to code generation. The `-O3 -march=native` kernel that `gcc_auto_parallel` contains behaves like the other GCC `-O2/-O3` variants.

## 4. Clang: unrolling removes most taken branches

`clang_unroll.s` (the same structure as `clang_native`) unrolls the `k` loop by 4 and lays it out so that a non-match **falls through**:

```asm
.LBB0_10:  movl 0(%rdx,%r12,4),%edi ; cmpq %rdi,%r14 ; je .LBB0_11   # match -> store block
           movl 4(%rdx,%r12,4),%edi ; cmpq %rdi,%r14 ; je .LBB0_13
.LBB0_14:  movl 8(%rdx,%r12,4),%edi ; cmpq %rdi,%r14 ; je .LBB0_15
.LBB0_16:  movl 12(%rdx,%r12,4),%edi; cmpq %rdi,%r14 ; jne .LBB0_18  # taken once per 4
.LBB0_18:  addq $4,%r12 ; cmpq %r12,%r13 ; je .LBB0_19                # row done?
```

When no element matches, 4 elements cost one taken branch, against 4 for GCC `-O1` and 8 for GCC `-O2/-O3`. That is consistent with Clang being the fastest compiler when rows are long. When rows are short the unrolled body rarely runs: at N=128 and 1% density, rows hold about 1.3 entries on average, so most work goes through the remainder loop (`.LBB0_6`) and the trip-count setup. That is consistent with Clang being slower than GCC `-O1` at N=128 (about 0.5–0.6×).

## 5. Intel MKL (for comparison; library code, not compiled here)

`mkl_sparse_convert_csr(..., SPARSE_OPERATION_TRANSPOSE, ...)` scales close to O(n + nnz). After the timing revision, measured times are 6.4 µs at N=128 and 1.18 ms at N=2048, against 78 ms for GCC `-O1` at N=2048. The naive scan does Θ(n·(n + nnz)) work. A counting/bucket transpose needs only O(n + nnz), and MKL's scaling is consistent with such an algorithm. This is a hypothesis, since MKL is closed source.
