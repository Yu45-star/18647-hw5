// HW5 Part 1 -- naive dense transpose (the ONLY kernel source for the baseline
// and every compiler-optimization variant; do not hand-optimize this file).
//
// Kept in its own translation unit and compiled with -fno-lto so the harness
// cannot inline it and eliminate repeated calls.
#include "transpose.hpp"

void transpose(const double* __restrict A, double* __restrict B, std::size_t n) {
    for (std::size_t i = 0; i < n; ++i) {
        for (std::size_t j = 0; j < n; ++j) {
            B[j * n + i] = A[i * n + j];
        }
    }
}
