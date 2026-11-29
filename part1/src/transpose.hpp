// HW5 Part 1 -- dense out-of-place matrix transpose: common interface.
//
// Contract: A and B are row-major n x n arrays of doubles that do NOT overlap
// (stated to the compiler via __restrict). On return B[j*n + i] == A[i*n + j].
//
// The same declaration is implemented by
//   transpose.cpp      -- naive double loop (baseline + all compiler variants)
//   transpose_mkl.cpp  -- Intel oneMKL mkl_domatcopy
// Exactly one implementation is linked into each benchmark executable.
#pragma once

#include <cstddef>
#include <string>

void transpose(const double* __restrict A, double* __restrict B, std::size_t n);

// Backend hooks, called by the harness outside the timed region.
// backend_native.cpp provides no-op versions; transpose_mkl.cpp provides MKL ones.
void transpose_backend_init(int threads);   // e.g. select MKL threading layer
std::string transpose_backend_info();        // free-form text for run metadata
