// HW5 Part 2 -- benchmark / test harness for the sparse CSR transpose.
//
// Linked with exactly one backend: backend_native.cpp + transpose.cpp (naive
// scan kernel, every compiler variant) or transpose_mkl.cpp (Intel MKL).
// The harness itself is compiled with fixed flags (-O2).
//
// Usage:
//   benchmark --size N --density D [--seed 42] [--warmup 2] [--repeats 10]
//             [--target-ms 20] [--threads 1] [--method LABEL] [--header]
//   benchmark --test [--threads 1]
//   benchmark --info [--threads 1]
//
// Benchmark mode prints one CSV row per sample (stdout); '#' metadata -> stderr.
// Exit: 0 ok, 1 usage/runtime error, 2 validation failure before timing,
//       3 validation failure after timing (or any --test failure).
#include "backend.hpp"
#include "bench_util.hpp"
#include "csr.hpp"

#include <cerrno>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <exception>
#include <string>
#include <vector>

namespace {

// Golden fingerprints of generator outputs, recorded on macOS (libc++) and
// required to match on ece000 (libstdc++): proves the generator is portable.
struct Golden { int n; double d; std::uint64_t seed; const char* hash; };
constexpr Golden kGolden[] = {
    {257, 0.01, 42, "663b8dbe1ba04916"},
    {64, 0.30, 7, "4530bbe495ff2018"},
};

struct Options {
    int size = 0;
    double density = -1.0;
    std::uint64_t seed = 42;
    std::uint64_t warmup = 2;
    std::uint64_t repeats = 10;
    double target_ms = 20.0;
    int threads = 1;
    std::string method = "unknown";
    bool header = false, test = false, info = false;
};

[[noreturn]] void usage_error(const std::string& msg) {
    std::fprintf(stderr, "error: %s\n", msg.c_str());
    std::fprintf(stderr,
                 "usage: benchmark --size N --density D [--seed S] [--warmup W] [--repeats R]\n"
                 "                 [--target-ms T] [--threads P] [--method LABEL] [--header]\n"
                 "       benchmark --test [--threads P]\n"
                 "       benchmark --info [--threads P]\n");
    std::exit(1);
}

std::uint64_t parse_u64(const char* text, const char* name) {
    errno = 0;
    char* end = nullptr;
    const unsigned long long v = std::strtoull(text, &end, 10);
    if (errno != 0 || end == text || *end != '\0' || text[0] == '-')
        usage_error(std::string("invalid integer for ") + name + ": " + text);
    return v;
}

double parse_double(const char* text, const char* name) {
    errno = 0;
    char* end = nullptr;
    const double v = std::strtod(text, &end);
    if (errno != 0 || end == text || *end != '\0' || !std::isfinite(v))
        usage_error(std::string("invalid number for ") + name + ": " + text);
    return v;
}

Options parse_args(int argc, char** argv) {
    Options o;
    for (int k = 1; k < argc; ++k) {
        const std::string a = argv[k];
        auto value = [&](const char* name) -> const char* {
            if (k + 1 >= argc) usage_error(std::string("missing value for ") + name);
            return argv[++k];
        };
        if (a == "--size") {
            const std::uint64_t n = parse_u64(value("--size"), "--size");
            if (n == 0 || n > 1000000) usage_error("--size must be in [1, 1000000]");
            o.size = static_cast<int>(n);
        } else if (a == "--density") o.density = parse_double(value("--density"), "--density");
        else if (a == "--seed") o.seed = parse_u64(value("--seed"), "--seed");
        else if (a == "--warmup") o.warmup = parse_u64(value("--warmup"), "--warmup");
        else if (a == "--repeats") o.repeats = parse_u64(value("--repeats"), "--repeats");
        else if (a == "--target-ms") o.target_ms = parse_double(value("--target-ms"), "--target-ms");
        else if (a == "--threads") o.threads = static_cast<int>(parse_u64(value("--threads"), "--threads"));
        else if (a == "--method") o.method = value("--method");
        else if (a == "--header") o.header = true;
        else if (a == "--test") o.test = true;
        else if (a == "--info") o.info = true;
        else usage_error("unknown argument: " + a);
    }
    if (!o.test && !o.info) {
        if (o.size == 0) usage_error("--size N is required");
        if (!(o.density >= 0.0 && o.density <= 1.0)) usage_error("--density D in [0,1] is required");
        if (o.repeats == 0) usage_error("--repeats must be >= 1");
        if (!(o.target_ms > 0.0)) usage_error("--target-ms must be > 0");
        if (o.method.find(',') != std::string::npos) usage_error("--method must not contain ','");
    }
    if (o.threads < 1) usage_error("--threads must be >= 1");
    return o;
}

CsrView view_of(const csr::Csr& a) {
    CsrView v;
    v.n = a.n;
    v.nnz = static_cast<int>(a.nnz());
    v.rp = a.rp.data();
    v.ci = a.ci.data();
    v.v = a.v.data();
    return v;
}

// One validation call: poison, run, read back, release (all untimed here).
csr::Csr checked_call(TransposeBackend& b) {
    b.release();
    b.poison();
    b.run();
    csr::Csr got = b.result();
    b.release();
    return got;
}

// ------------------------------------------------------------------ tests
struct TestStats { int pass = 0, fail = 0, skip = 0; };

void report(TestStats& s, const char* status, const std::string& name, const std::string& detail = "") {
    std::printf("%s %s%s%s\n", status, name.c_str(), detail.empty() ? "" : "  ", detail.c_str());
    if (status[0] == 'P') ++s.pass; else if (status[0] == 'F') ++s.fail; else ++s.skip;
}

void run_case(TestStats& s, TransposeBackend& b, const std::string& name, const csr::Csr& a,
              const csr::Csr* explicit_expected = nullptr) {
    std::string why;
    if (!csr::is_valid(a, &why)) return report(s, "FAIL", name, "invalid input: " + why);
    const csr::Csr expect = csr::reference_transpose(a);
    if (!csr::is_valid(expect, &why)) return report(s, "FAIL", name, "invalid reference: " + why);
    if (explicit_expected && !csr::equal(expect, *explicit_expected))
        return report(s, "FAIL", name, "reference != hand-written expected arrays");
    if (a.n <= 128) {   // dense oracle check of the reference itself
        const std::vector<double> d = csr::to_dense(a), dt = csr::to_dense(expect);
        for (int r = 0; r < a.n; ++r)
            for (int c = 0; c < a.n; ++c)
                if (d[static_cast<std::size_t>(r) * a.n + c] != dt[static_cast<std::size_t>(c) * a.n + r])
                    return report(s, "FAIL", name, "reference disagrees with dense oracle");
    }
    try {
        b.prepare(view_of(a));
        for (int call = 0; call < 2; ++call) {   // second call: buffers reused
            const csr::Csr got = checked_call(b);
            if (!csr::is_valid(got, &why) || !csr::equal(expect, got)) {
                return report(s, "FAIL", name, "call " + std::to_string(call) + ": " +
                                                   (why.empty() ? "" : why + "; ") + "mismatches=" +
                                                   std::to_string(csr::mismatches(expect, got)));
            }
        }
    } catch (const std::exception& e) {
        if (a.nnz() == 0) return report(s, "SKIP", name, std::string("backend rejected nnz=0: ") + e.what());
        return report(s, "FAIL", name, e.what());
    }
    report(s, "PASS", name, "n=" + std::to_string(a.n) + " nnz=" + std::to_string(a.nnz()));
}

int run_tests(TransposeBackend& b) {
    TestStats s;
    auto dense = [](int n, std::vector<double> d) { return csr::from_dense(n, d); };

    // Hand-written 4x4 with an empty row (1) and explicit expected transpose.
    //   A = [0 1 0 2; 0 0 0 0; 3 0 0 0; 0 4 5 0]
    csr::Csr hand = dense(4, {0, 1, 0, 2, 0, 0, 0, 0, 3, 0, 0, 0, 0, 4, 5, 0});
    csr::Csr hand_t;
    hand_t.n = 4;
    hand_t.rp = {0, 1, 3, 4, 5};
    hand_t.ci = {2, 0, 3, 3, 0};
    hand_t.v = {3, 1, 4, 5, 2};
    run_case(s, b, "hand_4x4_explicit", hand, &hand_t);

    run_case(s, b, "n1_single", dense(1, {7}));
    run_case(s, b, "n1_empty", dense(1, {0}));
    run_case(s, b, "all_zero_4x4", dense(4, std::vector<double>(16, 0.0)));
    {
        std::vector<double> id(25, 0.0);
        for (int i = 0; i < 5; ++i) id[i * 5 + i] = i + 1;
        run_case(s, b, "identity_5x5", dense(5, id));
    }
    run_case(s, b, "asymmetric_3x3", dense(3, {1, 2, 0, 0, 0, 3, 4, 0, 5}));
    {   // empty row 2 and empty column 3
        std::vector<double> d(36, 0.0);
        for (int r = 0; r < 6; ++r)
            for (int c = 0; c < 6; ++c)
                if (r != 2 && c != 3 && (r + 2 * c) % 3 == 0) d[r * 6 + c] = 10 * r + c + 1;
        run_case(s, b, "empty_row_and_col_6x6", dense(6, d));
    }
    {
        std::vector<double> d(36, 0.0);
        d[4 * 6 + 1] = 9.5;
        run_case(s, b, "single_nonzero_6x6", dense(6, d));
    }
    run_case(s, b, "dense_gen_9_d1", csr::generate(9, 1.0, 1));
    run_case(s, b, "odd_gen_7_d0.2", csr::generate(7, 0.2, 3));
    run_case(s, b, "odd_gen_33_d0.2", csr::generate(33, 0.2, 4));
    run_case(s, b, "odd_gen_65_d0.2", csr::generate(65, 0.2, 5));
    run_case(s, b, "sparse_gen_256_d0.001", csr::generate(256, 0.001, 6));   // many empty rows
    run_case(s, b, "random_gen_100_d0.05", csr::generate(100, 0.05, 42));
    run_case(s, b, "random_gen_257_d0.01", csr::generate(257, 0.01, 42));

    // Generator properties.
    {
        const csr::Csr g1 = csr::generate(257, 0.01, 42), g2 = csr::generate(257, 0.01, 42);
        report(s, csr::fingerprint(g1) == csr::fingerprint(g2) ? "PASS" : "FAIL", "generator_deterministic");
        bool ok = true;
        for (const auto& c : {std::make_pair(256, 0.001), std::make_pair(512, 0.01), std::make_pair(100, 0.5)}) {
            const csr::Csr g = csr::generate(c.first, c.second, 9);
            const std::int64_t K = std::llround(c.second * c.first * static_cast<double>(c.first));
            const std::int64_t base = K / c.first;
            ok = ok && csr::is_valid(g) && g.nnz() == K;
            for (int r = 0; r < g.n; ++r) {
                const int k = g.rp[r + 1] - g.rp[r];
                ok = ok && (k == base || k == base + 1);
            }
            for (int r = 0; r < g.n; ++r)
                for (int k = g.rp[r]; k < g.rp[r + 1]; ++k)
                    ok = ok && g.v[k] == csr::value_at(g.n, r, g.ci[k]);
        }
        report(s, ok ? "PASS" : "FAIL", "generator_nnz_balance_values");
        for (const Golden& gd : kGolden) {
            const std::string h = csr::hex(csr::fingerprint(csr::generate(gd.n, gd.d, gd.seed)));
            const std::string name = "generator_golden_n" + std::to_string(gd.n);
            report(s, h == gd.hash ? "PASS" : "FAIL", name, "fingerprint=" + h + " expected=" + gd.hash);
        }
    }
    std::printf("%s: %d passed, %d failed, %d skipped\n", s.fail == 0 ? "ALL PASSED" : "FAILED",
                s.pass, s.fail, s.skip);
    return s.fail == 0 ? 0 : 3;
}

// -------------------------------------------------------------- benchmark
int run_benchmark(const Options& o, TransposeBackend& b) {
    // Input generation, reference and validation: all outside timing.
    const csr::Csr a = csr::generate(o.size, o.density, o.seed);
    std::string why;
    if (!csr::is_valid(a, &why)) { std::fprintf(stderr, "error: generator: %s\n", why.c_str()); return 1; }
    const csr::Csr expect = csr::reference_transpose(a);
    const std::int64_t nnz = a.nnz();
    const double density_actual = static_cast<double>(nnz) / (static_cast<double>(a.n) * a.n);
    const std::string in_hash = csr::hex(csr::fingerprint(a));

    b.prepare(view_of(a));   // native: allocate outputs; MKL: create input handle

    csr::Csr got = checked_call(b);
    if (!csr::equal(expect, got)) {
        std::fprintf(stderr, "error: validation failed before timing: n=%d mismatches=%lld\n",
                     a.n, static_cast<long long>(csr::mismatches(expect, got)));
        return 2;
    }
    std::fprintf(stderr, "# validation call diagnostics: %s\n", b.diagnostics().c_str());

    bench::timed_batch(b, o.warmup);
    const std::uint64_t batch = bench::calibrate(b, o.target_ms * 1e-3);
    std::vector<double> samples, shares;
    samples.reserve(o.repeats);
    shares.reserve(o.repeats);
    for (std::uint64_t r = 0; r < o.repeats; ++r) {
        double share = 0.0;
        samples.push_back(bench::timed_batch(b, batch, &share, o.threads));
        shares.push_back(share);
    }

    got = checked_call(b);
    const bool correct = csr::equal(expect, got);
    const std::string out_hash = csr::hex(csr::fingerprint(got));

    const double bytes = 2.0 * csr::csr_bytes(a.n, nnz);
    if (o.header) {
        std::printf("method,n,density_requested,nnz,density_actual,seed,input_hash,threads,warmup,sample,"
                    "batch_count,elapsed_seconds,time_per_call_seconds,effective_bytes,bandwidth_gbps,"
                    "correct,output_hash,cpu_share\n");
    }
    for (std::size_t r = 0; r < samples.size(); ++r) {
        const double per_call = samples[r] / static_cast<double>(batch);
        std::printf("%s,%d,%.6g,%lld,%.9g,%llu,%s,%d,%llu,%zu,%llu,%.9e,%.9e,%.0f,%.9g,%d,%s,%.4f\n",
                    o.method.c_str(), a.n, o.density, static_cast<long long>(nnz), density_actual,
                    static_cast<unsigned long long>(o.seed), in_hash.c_str(), o.threads,
                    static_cast<unsigned long long>(o.warmup), r, static_cast<unsigned long long>(batch),
                    samples[r], per_call, bytes, bench::gbps(bytes, per_call), correct ? 1 : 0,
                    out_hash.c_str(), shares[r]);
    }
    std::fflush(stdout);
    std::fprintf(stderr, "# post-timing diagnostics: %s\n", b.diagnostics().c_str());
    if (!correct) {
        std::fprintf(stderr, "error: validation failed after timing: n=%d mismatches=%lld\n", a.n,
                     static_cast<long long>(csr::mismatches(expect, got)));
        return 3;
    }
    return 0;
}

}  // namespace

int main(int argc, char** argv) {
    const Options o = parse_args(argc, argv);
    try {
        auto backend = make_backend(o.threads);   // first: selects MKL layers
        using Period = bench::Clock::period;
        std::fprintf(stderr, "# backend: %s\n", backend->info().c_str());
        std::fprintf(stderr, "# threads_requested: %d\n", o.threads);
        std::fprintf(stderr, "# steady_clock period: %lld/%lld s; timer overhead (median empty interval): %.1f ns\n",
                     static_cast<long long>(Period::num), static_cast<long long>(Period::den),
                     bench::timer_overhead_seconds() * 1e9);
        if (o.info) return 0;
        if (o.test) return run_tests(*backend);
        return run_benchmark(o, *backend);
    } catch (const std::exception& e) {
        std::fprintf(stderr, "error: %s\n", e.what());
        return 1;
    }
}
