// HW5 Part 1 -- timing helpers shared by all benchmark executables.
#pragma once

#include <algorithm>
#include <chrono>
#include <cstddef>
#include <cstdint>

namespace hw5 {

using Clock = std::chrono::steady_clock;

// Compiler barrier: forces memory to be considered read/written, so the harness
// cannot merge, hoist or drop repeated kernel calls. No instructions emitted.
inline void clobber_memory() {
#if defined(__GNUC__) || defined(__clang__)
    asm volatile("" ::: "memory");
#endif
}

inline double seconds_since(Clock::time_point start) {
    return std::chrono::duration<double>(Clock::now() - start).count();
}

// Runs `batch` kernel calls back to back and returns the elapsed seconds.
template <class Kernel>
double time_batch(Kernel&& kernel, std::uint64_t batch) {
    const auto start = Clock::now();
    for (std::uint64_t r = 0; r < batch; ++r) {
        kernel();
        clobber_memory();
    }
    return seconds_since(start);
}

// Grows the batch geometrically (x2..x16) until one batch takes at least
// target_seconds (minimum batch 1). Determined once per (method, size), then
// held fixed for all samples. Calibration calls also act as extra warm-up.
template <class Kernel>
std::uint64_t calibrate_batch(Kernel&& kernel, double target_seconds) {
    constexpr std::uint64_t kMaxBatch = std::uint64_t(1) << 26;
    std::uint64_t batch = 1;
    while (batch < kMaxBatch) {
        const double t = time_batch(kernel, batch);
        if (t >= target_seconds) break;
        // Jump close to the target instead of doubling blindly, but at most 16x.
        const double ratio = (t > 0.0) ? target_seconds / t : 16.0;
        const std::uint64_t factor =
            std::max<std::uint64_t>(2, std::min<std::uint64_t>(16, static_cast<std::uint64_t>(ratio) + 1));
        batch *= factor;
    }
    return std::min(batch, kMaxBatch);
}

// Effective data volume of an out-of-place n x n double transpose:
// read n*n doubles + write n*n doubles (write-allocate traffic not counted).
inline double effective_bytes(std::size_t n) {
    return 2.0 * static_cast<double>(n) * static_cast<double>(n) * sizeof(double);
}

inline double gbps(double bytes, double seconds) {  // decimal GB/s (1e9)
    return bytes / (seconds * 1e9);
}

}  // namespace hw5
