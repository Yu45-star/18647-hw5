// HW5 Part 1 -- benchmark harness for the dense out-of-place transpose.
//
// Linked against exactly one implementation of transpose() (naive or MKL).
// Compiled with fixed flags (-O2), independent of the kernel's flags, so timing
// differences between variants are attributable to the kernel.
//
// Usage:
//   benchmark --size N [--warmup 3] [--repeats 10] [--target-ms 20]
//             [--threads 1] [--method LABEL] [--header]
//   benchmark --test [--test-sizes 1,2,3,7,32,65,1000] [--threads 1]
//   benchmark --info [--threads 1]
//
// Benchmark mode prints one CSV row per measured sample to stdout; metadata
// lines start with '#' and go to stderr. Exit status: 0 ok, 1 usage/allocation
// error, 2 validation failure before timing, 3 validation failure after timing.
#include "bench_util.hpp"
#include "matrix.hpp"
#include "transpose.hpp"

#include <cerrno>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <exception>
#include <string>
#include <vector>

namespace {

struct Options {
    std::size_t size = 0;
    std::uint64_t warmup = 3;
    std::uint64_t repeats = 10;
    double target_ms = 20.0;
    int threads = 1;
    std::string method = "unknown";
    bool header = false;
    bool test = false;
    bool info = false;
    std::vector<std::size_t> test_sizes = {1, 2, 3, 7, 32, 65, 1000};
};

[[noreturn]] void usage_error(const std::string& msg) {
    std::fprintf(stderr, "error: %s\n", msg.c_str());
    std::fprintf(stderr,
                 "usage: benchmark --size N [--warmup W] [--repeats R] [--target-ms T]\n"
                 "                 [--threads P] [--method LABEL] [--header]\n"
                 "       benchmark --test [--test-sizes a,b,c] [--threads P]\n"
                 "       benchmark --info [--threads P]\n");
    std::exit(1);
}

std::uint64_t parse_u64(const char* text, const char* name) {
    errno = 0;
    char* end = nullptr;
    const unsigned long long v = std::strtoull(text, &end, 10);
    if (errno != 0 || end == text || *end != '\0' || text[0] == '-') {
        usage_error(std::string("invalid integer for ") + name + ": " + text);
    }
    return static_cast<std::uint64_t>(v);
}

double parse_double(const char* text, const char* name) {
    errno = 0;
    char* end = nullptr;
    const double v = std::strtod(text, &end);
    if (errno != 0 || end == text || *end != '\0' || !(v > 0.0)) {
        usage_error(std::string("invalid positive number for ") + name + ": " + text);
    }
    return v;
}

std::vector<std::size_t> parse_size_list(const char* text) {
    std::vector<std::size_t> out;
    std::string s(text);
    std::size_t pos = 0;
    while (pos <= s.size()) {
        const std::size_t comma = s.find(',', pos);
        const std::string item = s.substr(pos, comma == std::string::npos ? std::string::npos : comma - pos);
        const std::uint64_t v = parse_u64(item.c_str(), "--test-sizes");
        if (v == 0) usage_error("--test-sizes entries must be positive");
        out.push_back(static_cast<std::size_t>(v));
        if (comma == std::string::npos) break;
        pos = comma + 1;
    }
    return out;
}

Options parse_args(int argc, char** argv) {
    Options o;
    for (int k = 1; k < argc; ++k) {
        const std::string a = argv[k];
        auto value = [&](const char* name) -> const char* {
            if (k + 1 >= argc) usage_error(std::string("missing value for ") + name);
            return argv[++k];
        };
        if (a == "--size") o.size = static_cast<std::size_t>(parse_u64(value("--size"), "--size"));
        else if (a == "--warmup") o.warmup = parse_u64(value("--warmup"), "--warmup");
        else if (a == "--repeats") o.repeats = parse_u64(value("--repeats"), "--repeats");
        else if (a == "--target-ms") o.target_ms = parse_double(value("--target-ms"), "--target-ms");
        else if (a == "--threads") o.threads = static_cast<int>(parse_u64(value("--threads"), "--threads"));
        else if (a == "--method") o.method = value("--method");
        else if (a == "--header") o.header = true;
        else if (a == "--test") o.test = true;
        else if (a == "--test-sizes") o.test_sizes = parse_size_list(value("--test-sizes"));
        else if (a == "--info") o.info = true;
        else usage_error("unknown argument: " + a);
    }
    if (!o.test && !o.info) {
        if (o.size == 0) usage_error("--size N is required (N > 0)");
        if (o.repeats == 0) usage_error("--repeats must be >= 1");
        if (o.method.find(',') != std::string::npos) usage_error("--method must not contain ','");
    }
    if (o.threads < 1) usage_error("--threads must be >= 1");
    return o;
}

void print_metadata(const Options& o) {
    using Period = hw5::Clock::period;
    std::fprintf(stderr, "# backend: %s\n", transpose_backend_info().c_str());
    std::fprintf(stderr, "# threads_requested: %d\n", o.threads);
    std::fprintf(stderr, "# steady_clock period: %lld/%lld s, is_steady=%d\n",
                 static_cast<long long>(Period::num), static_cast<long long>(Period::den),
                 hw5::Clock::is_steady ? 1 : 0);
}

// Correctness suite: sentinel-filled output, every element checked exactly.
int run_tests(const Options& o) {
    int failures = 0;
    for (const std::size_t n : o.test_sizes) {
        const std::size_t count = hw5::checked_elements(n);
        hw5::AlignedBuffer A(count), B(count);
        hw5::init_input(A.data(), n);
        hw5::fill(B.data(), count, hw5::kSentinel);
        transpose(A.data(), B.data(), n);
        std::size_t bad = hw5::count_mismatches(B.data(), n);
        // Second call on the same buffers must give the same answer.
        transpose(A.data(), B.data(), n);
        bad += hw5::count_mismatches(B.data(), n);
        std::printf("%s n=%zu mismatches=%zu\n", bad == 0 ? "PASS" : "FAIL", n, bad);
        if (bad != 0) ++failures;
    }
    std::printf("%s: %d of %zu sizes failed\n", failures == 0 ? "ALL PASSED" : "FAILED",
                failures, o.test_sizes.size());
    return failures == 0 ? 0 : 2;
}

struct Sample {
    double elapsed;
};

int run_benchmark(const Options& o) {
    const std::size_t n = o.size;
    const std::size_t count = hw5::checked_elements(n);

    // Allocation and first touch happen here, on the (taskset-pinned) main thread.
    hw5::AlignedBuffer A(count), B(count);
    hw5::init_input(A.data(), n);
    hw5::fill(B.data(), count, hw5::kSentinel);

    auto kernel = [&]() { transpose(A.data(), B.data(), n); };

    // 1. Validate before timing (sentinel detects unwritten elements).
    kernel();
    const std::size_t bad_before = hw5::count_mismatches(B.data(), n);
    if (bad_before != 0) {
        std::fprintf(stderr, "error: validation failed before timing: n=%zu mismatches=%zu\n",
                     n, bad_before);
        return 2;
    }

    // 2. Warm-up calls.
    hw5::time_batch(kernel, o.warmup);

    // 3. Batch calibration (fixed afterwards for all samples).
    const std::uint64_t batch = hw5::calibrate_batch(kernel, o.target_ms * 1e-3);

    // 4. Timed samples; results buffered so no I/O happens between samples.
    std::vector<Sample> samples;
    samples.reserve(o.repeats);
    for (std::uint64_t r = 0; r < o.repeats; ++r) {
        samples.push_back({hw5::time_batch(kernel, batch)});
    }

    // 5. Validate after timing and compute an observable checksum.
    const std::size_t bad_after = hw5::count_mismatches(B.data(), n);
    const double sum = hw5::checksum(B.data(), count);
    const int correct = bad_after == 0 ? 1 : 0;

    const double bytes = hw5::effective_bytes(n);
    if (o.header) {
        std::printf("method,n,threads,warmup,sample,batch_count,elapsed_seconds,"
                    "time_per_call_seconds,effective_bytes,bandwidth_gbps,correct,checksum\n");
    }
    for (std::size_t r = 0; r < samples.size(); ++r) {
        const double per_call = samples[r].elapsed / static_cast<double>(batch);
        std::printf("%s,%zu,%d,%llu,%zu,%llu,%.9e,%.9e,%.0f,%.6f,%d,%.17g\n",
                    o.method.c_str(), n, o.threads,
                    static_cast<unsigned long long>(o.warmup), r,
                    static_cast<unsigned long long>(batch), samples[r].elapsed, per_call,
                    bytes, hw5::gbps(bytes, per_call), correct, sum);
    }
    std::fflush(stdout);

    if (!correct) {
        std::fprintf(stderr, "error: validation failed after timing: n=%zu mismatches=%zu\n",
                     n, bad_after);
        return 3;
    }
    return 0;
}

}  // namespace

int main(int argc, char** argv) {
    const Options o = parse_args(argc, argv);
    try {
        // Must precede the first kernel call (MKL threading layer selection).
        transpose_backend_init(o.threads);
        print_metadata(o);
        if (o.info) return 0;
        if (o.test) return run_tests(o);
        return run_benchmark(o);
    } catch (const std::exception& e) {
        std::fprintf(stderr, "error: %s\n", e.what());
        return 1;
    }
}
