// HW5 Part 2 -- baseline sparse transpose, exactly as the handout describes:
// "scanning rows for elements in the column you are processing, loop over
// columns". This is the ONLY kernel source for the -O1 baseline and every
// compiler-optimization variant; do not hand-optimize it.
//
// Deliberately naive: for each output row (= input column c) every input row is
// scanned in full (no early break, binary search, counting pass or prefix sum).
// Work per call: Theta(n * (n + nnz)).
#include "transpose.hpp"

void transpose_csr_scan(int n,
                        const int* __restrict rp, const int* __restrict ci,
                        const double* __restrict v,
                        int* __restrict trp, int* __restrict tci,
                        double* __restrict tv) {
    int pos = 0;
    for (int c = 0; c < n; ++c) {
        trp[c] = pos;
        for (int r = 0; r < n; ++r) {
            for (int k = rp[r]; k < rp[r + 1]; ++k) {
                if (ci[k] == c) {
                    tci[pos] = r;
                    tv[pos] = v[k];
                    ++pos;
                }
            }
        }
    }
    trp[n] = pos;
}
