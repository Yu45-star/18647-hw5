// HW5 Part 2 -- naive sparse CSR transpose kernel (interface).
//
// Input  : n x n zero-based CSR (rp[n+1], ci[nnz], v[nnz]).
// Output : CSR of the transpose, written into caller-allocated arrays
//          trp[n+1], tci[nnz], tv[nnz]. Inputs and outputs must not overlap.
// Implemented once in transpose.cpp and compiled by every compiler variant.
#pragma once

void transpose_csr_scan(int n,
                        const int* __restrict rp, const int* __restrict ci,
                        const double* __restrict v,
                        int* __restrict trp, int* __restrict tci,
                        double* __restrict tv);
