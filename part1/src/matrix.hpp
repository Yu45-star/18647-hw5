// HW5 Part 1 -- dense matrix allocation, initialization and verification.
// C++17, portable between GCC 8.5 libstdc++ (ece000) and Apple clang (macOS).
#pragma once

#include <cstddef>
#include <cstdint>
#include <cstdlib>
#include <limits>
#include <new>
#include <stdexcept>
#include <string>

namespace hw5 {

constexpr std::size_t kAlignment = 64;   // cache-line aligned for every method
constexpr double kSentinel = -1.0;       // never produced by init (values are >= 0)

// Number of elements in an n x n matrix; throws instead of overflowing.
inline std::size_t checked_elements(std::size_t n) {
    if (n == 0) throw std::invalid_argument("matrix size must be positive");
    const std::size_t max = std::numeric_limits<std::size_t>::max() / sizeof(double);
    if (n > max / n) throw std::overflow_error("n*n*sizeof(double) overflows size_t");
    return n * n;
}

// RAII owner of a 64-byte aligned double array (posix_memalign: available on
// both Linux and macOS, unlike std::aligned_alloc on older macOS SDKs).
class AlignedBuffer {
public:
    explicit AlignedBuffer(std::size_t count) : size_(count) {
        void* p = nullptr;
        if (posix_memalign(&p, kAlignment, count * sizeof(double)) != 0 || p == nullptr) {
            throw std::bad_alloc();
        }
        data_ = static_cast<double*>(p);
    }
    ~AlignedBuffer() { std::free(data_); }
    AlignedBuffer(const AlignedBuffer&) = delete;
    AlignedBuffer& operator=(const AlignedBuffer&) = delete;

    double* data() { return data_; }
    const double* data() const { return data_; }
    std::size_t size() const { return size_; }

private:
    double* data_ = nullptr;
    std::size_t size_ = 0;
};

// A[i*n+j] = i*n + j: exactly representable (< 2^53), unique and
// non-symmetric, so an identity copy or index mix-up cannot pass validation.
// Written sequentially by the calling thread => first-touch on its NUMA node.
inline void init_input(double* A, std::size_t n) {
    const std::size_t count = n * n;
    for (std::size_t k = 0; k < count; ++k) A[k] = static_cast<double>(k);
}

inline void fill(double* B, std::size_t count, double value) {
    for (std::size_t k = 0; k < count; ++k) B[k] = value;
}

// Checks B[j*n+i] == A[i*n+j] == i*n+j by a contiguous pass over B.
// Returns the number of mismatching elements (0 == correct).
inline std::size_t count_mismatches(const double* B, std::size_t n) {
    std::size_t bad = 0;
    for (std::size_t j = 0; j < n; ++j) {
        for (std::size_t i = 0; i < n; ++i) {
            const double expected = static_cast<double>(i * n + j);
            if (B[j * n + i] != expected) ++bad;
        }
    }
    return bad;
}

// Order-independent checksum printed after timing (keeps the output observable).
inline double checksum(const double* B, std::size_t count) {
    double s = 0.0;
    for (std::size_t k = 0; k < count; ++k) s += B[k];
    return s;
}

}  // namespace hw5
