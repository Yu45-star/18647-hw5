// HW5 Part 2 -- timing helpers. Every method uses the same per-call protocol:
// each transpose call is timed individually and a sample is the SUM of those
// intervals over a calibrated batch. Work that must happen between calls (MKL
// output handle destruction) therefore stays outside the measurement.
#pragma once

#include "backend.hpp"

#include <algorithm>
#include <chrono>
#include <cstdint>
#include <ctime>
#include <vector>

namespace bench {

using Clock = std::chrono::steady_clock;

inline void clobber_memory() {
#if defined(__GNUC__) || defined(__clang__)
    asm volatile("" ::: "memory");
#endif
}

// Sum of individually timed run() intervals over `batch` calls. If cpu_share is
// given, it receives (process CPU time) / (wall time x threads) over the whole
// batch: ~1 when the process ran uncontended, ~0.5 when another runnable process
// time-sliced the same CPU (the wall-clock sample then includes waiting).
inline double timed_batch(TransposeBackend& b, std::uint64_t batch, double* cpu_share = nullptr,
                          int threads = 1) {
    const std::clock_t c0 = std::clock();
    const auto w0 = Clock::now();
    double total = 0.0;
    for (std::uint64_t i = 0; i < batch; ++i) {
        b.release();                                   // untimed
        clobber_memory();
        const auto t0 = Clock::now();
        b.run();                                       // timed
        clobber_memory();
        const auto t1 = Clock::now();
        total += std::chrono::duration<double>(t1 - t0).count();
    }
    b.release();
    if (cpu_share) {
        const double wall = std::chrono::duration<double>(Clock::now() - w0).count();
        const double cpu = static_cast<double>(std::clock() - c0) / CLOCKS_PER_SEC;
        *cpu_share = wall > 0.0 ? cpu / (wall * std::max(1, threads)) : 0.0;
    }
    return total;
}

// Grows the batch (x2..x16) until the summed call time reaches target_seconds.
inline std::uint64_t calibrate(TransposeBackend& b, double target_seconds) {
    constexpr std::uint64_t kMax = std::uint64_t(1) << 24;
    std::uint64_t batch = 1;
    while (batch < kMax) {
        const double t = timed_batch(b, batch);
        if (t >= target_seconds) break;
        const double ratio = t > 0.0 ? target_seconds / t : 16.0;
        batch *= std::max<std::uint64_t>(2, std::min<std::uint64_t>(16, static_cast<std::uint64_t>(ratio) + 1));
    }
    return std::min(batch, kMax);
}

// Median cost of an empty timed interval (reported, never subtracted).
inline double timer_overhead_seconds() {
    std::vector<double> d(2001);
    for (auto& x : d) {
        const auto t0 = Clock::now();
        clobber_memory();
        const auto t1 = Clock::now();
        x = std::chrono::duration<double>(t1 - t0).count();
    }
    std::nth_element(d.begin(), d.begin() + 1000, d.end());
    return d[1000];
}

inline double gbps(double bytes, double seconds) { return bytes / (seconds * 1e9); }

}  // namespace bench
