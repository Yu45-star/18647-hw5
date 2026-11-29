// HW5 Part 3 -- backend hooks for generated kernels (part3/scripts/gen_kernel.py).
// Linked with the unchanged Part 1 harness (part1/src/benchmark.cpp), so all
// parts share one timing and validation methodology.
#include "transpose.hpp"

#include <string>

#ifdef _OPENMP
#include <omp.h>
#endif

extern "C" const char* hw5_kernel_description();   // defined in the generated kernel

void transpose_backend_init(int threads) {
#ifdef _OPENMP
    omp_set_num_threads(threads);   // OMP_PROC_BIND / OMP_PLACES come from the driver
#else
    (void)threads;
#endif
}

std::string transpose_backend_info() {
    std::string s = hw5_kernel_description();
#ifdef _OPENMP
    s += "; OpenMP build, omp_get_max_threads=" + std::to_string(omp_get_max_threads());
#else
    s += "; serial build";
#endif
    return s;
}
