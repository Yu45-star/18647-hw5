// HW5 Part 1 -- dense transpose via Intel oneMKL.
//
// mkl_domatcopy(ordering, trans, rows, cols, alpha, A, lda, B, ldb) computes
// B := alpha * op(A). Row-major ('R'), transpose ('T'), alpha = 1 gives exactly
// B[j*n+i] = A[i*n+j]. Reference: oneMKL Developer Reference, "mkl_?omatcopy".
#include "transpose.hpp"

#include <mkl.h>

#include <string>

void transpose(const double* __restrict A, double* __restrict B, std::size_t n) {
    mkl_domatcopy('R', 'T', n, n, 1.0, A, n, B, n);
}

void transpose_backend_init(int threads) {
    // Choose the threading layer in code (must precede any other MKL call) so the
    // single-thread comparison does not depend on environment variables alone and
    // does not load Intel OpenMP. Works with the single dynamic library mkl_rt.
    if (threads <= 1) {
        mkl_set_threading_layer(MKL_THREADING_SEQUENTIAL);
    } else {
        mkl_set_threading_layer(MKL_THREADING_INTEL);
        mkl_set_dynamic(0);
        mkl_set_num_threads(threads);
    }
}

// Instruction-set code path MKL dispatches to on this CPU (the version string
// does not include it). Macros are checked individually because the set of
// MKL_CBWR_* constants differs between MKL releases.
static std::string mkl_code_path() {
    const int branch = mkl_cbwr_get_auto_branch();
#ifdef MKL_CBWR_AVX512_E1
    if (branch == MKL_CBWR_AVX512_E1) return "AVX512_E1";
#endif
#ifdef MKL_CBWR_AVX512
    if (branch == MKL_CBWR_AVX512) return "AVX512";
#endif
#ifdef MKL_CBWR_AVX2
    if (branch == MKL_CBWR_AVX2) return "AVX2";
#endif
#ifdef MKL_CBWR_AVX
    if (branch == MKL_CBWR_AVX) return "AVX";
#endif
#ifdef MKL_CBWR_SSE4_2
    if (branch == MKL_CBWR_SSE4_2) return "SSE4_2";
#endif
    return "branch#" + std::to_string(branch);
}

std::string transpose_backend_info() {
    char version[512] = {0};
    mkl_get_version_string(version, static_cast<int>(sizeof(version)));
    return std::string(version) + "; code_path=" + mkl_code_path() +
           "; mkl_get_max_threads=" + std::to_string(mkl_get_max_threads());
}
