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
- The function body of `gcc_auto_parallel.s` is instruction-for-instruction the same as `gcc_o2_native.s`, apart from the operand order of one `cmpq`. Yet the pilot measured it at about 2× slower (N=1024: 29 ms against 14.6 ms, in both rounds).
  - Hypothesis: the same instructions sit at a different alignment within the 32-byte fetch and decoded-uop-cache windows, which matters for a tight two-branch loop.
  - To verify: compare the loop addresses with `objdump -d`. Pending.

## 4. Clang

Clang 20 unrolls the `k` loop by 4 and is the fastest compiler on the larger pilot sizes (`clang_unroll`, about 1.4× over GCC `-O1` at N=512 and 2048). At N=128 it is slower (about 0.63×). The hot loop of `clang_unroll.s` has not been inspected yet. Pending.

## 5. Intel MKL (for comparison; library code, not compiled here)

`mkl_sparse_convert_csr(..., SPARSE_OPERATION_TRANSPOSE, ...)` scales close to O(n + nnz). After the timing revision, measured times are 6.4 µs at N=128 and 1.18 ms at N=2048, against 78 ms for GCC `-O1` at N=2048. The naive scan does Θ(n·(n + nnz)) work. A counting/bucket transpose needs only O(n + nnz), and MKL's scaling is consistent with such an algorithm. This is a hypothesis, since MKL is closed source.
