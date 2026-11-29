// HW5 Part 2 -- CSR matrix type, deterministic generator, reference transpose,
// validation and fingerprinting. C++17; portable between libstdc++ (ece000)
// and libc++ (macOS): no <random> distributions are used, because their output
// is implementation-defined. Everything here runs OUTSIDE timed regions.
#pragma once

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <limits>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

static_assert(sizeof(int) == 4, "CSR indices are 32-bit (MKL LP64 compatible)");

namespace csr {

// Zero-based CSR. rp has n+1 entries; ci / v have nnz entries.
struct Csr {
    int n = 0;
    std::vector<int> rp;
    std::vector<int> ci;
    std::vector<double> v;

    std::int64_t nnz() const { return rp.empty() ? 0 : rp.back(); }

    // Guarantee non-null data() even for nnz == 0 (some APIs reject nullptr).
    void reserve_nonnull() {
        ci.reserve(std::max<std::size_t>(1, ci.size()));
        v.reserve(std::max<std::size_t>(1, v.size()));
    }
};

// Value stored at (r, c): exact in double, unique, nonzero. Lets validation
// check every value against its coordinate.
inline double value_at(std::int64_t n, std::int64_t r, std::int64_t c) {
    return static_cast<double>(r * n + c + 1);
}

// ------------------------------------------------------------------ RNG
// SplitMix64 (Steele, Lea, Flood 2014; public-domain reference by S. Vigna).
class SplitMix64 {
public:
    explicit SplitMix64(std::uint64_t seed) : s_(seed) {}
    std::uint64_t next() {
        std::uint64_t z = (s_ += 0x9E3779B97F4A7C15ULL);
        z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ULL;
        z = (z ^ (z >> 27)) * 0x94D049BB133111EBULL;
        return z ^ (z >> 31);
    }
    // Unbiased integer in [0, m) by rejection (m > 0).
    std::uint64_t below(std::uint64_t m) {
        const std::uint64_t threshold = (0 - m) % m;  // 2^64 mod m
        for (;;) {
            const std::uint64_t r = next();
            if (r >= threshold) return r % m;
        }
    }

private:
    std::uint64_t s_;
};

// ------------------------------------------------------------ generator
// Balanced-row random ensemble: K = round(density * n^2) nonzeros; every row
// gets floor(K/n), and K mod n randomly chosen rows get one more. Columns in a
// row are sampled uniformly without replacement (Floyd's algorithm) and sorted.
inline Csr generate(int n, double density, std::uint64_t seed) {
    if (n <= 0) throw std::invalid_argument("n must be positive");
    if (!(density >= 0.0 && density <= 1.0)) throw std::invalid_argument("density must be in [0,1]");
    const std::int64_t n64 = n;
    const std::int64_t cells = n64 * n64;
    const std::int64_t K = std::min<std::int64_t>(cells, std::llround(density * static_cast<double>(cells)));
    if (K > std::numeric_limits<int>::max()) throw std::overflow_error("nnz does not fit in 32-bit CSR indices");
    // Values r*n+c+1 stay exact in double while n*n < 2^53 (always true for int n).

    SplitMix64 rng(seed);
    const std::int64_t base = K / n64;
    const std::int64_t extra = K % n64;

    // Partial Fisher-Yates: the first `extra` entries of `rows` get one more nonzero.
    std::vector<int> rows(n);
    for (int i = 0; i < n; ++i) rows[i] = i;
    std::vector<char> has_extra(n, 0);
    for (std::int64_t i = 0; i < extra; ++i) {
        const std::int64_t j = i + static_cast<std::int64_t>(rng.below(static_cast<std::uint64_t>(n64 - i)));
        std::swap(rows[i], rows[j]);
        has_extra[rows[i]] = 1;
    }

    Csr a;
    a.n = n;
    a.rp.assign(static_cast<std::size_t>(n) + 1, 0);
    a.ci.reserve(static_cast<std::size_t>(K));
    a.v.reserve(static_cast<std::size_t>(K));
    std::vector<char> taken(n, 0);
    std::vector<int> picked;
    for (int r = 0; r < n; ++r) {
        const std::int64_t k = base + has_extra[r];
        picked.clear();
        // Floyd: for j = n-k .. n-1, pick t in [0, j]; take t, or j if t is taken.
        for (std::int64_t j = n64 - k; j < n64; ++j) {
            int t = static_cast<int>(rng.below(static_cast<std::uint64_t>(j + 1)));
            if (taken[t]) t = static_cast<int>(j);
            taken[t] = 1;
            picked.push_back(t);
        }
        std::sort(picked.begin(), picked.end());
        for (int c : picked) {
            taken[c] = 0;
            a.ci.push_back(c);
            a.v.push_back(value_at(n64, r, c));
        }
        a.rp[r + 1] = static_cast<int>(a.ci.size());
    }
    a.reserve_nonnull();
    return a;
}

// Builds CSR from a dense row-major array (tests only; zeros are skipped).
inline Csr from_dense(int n, const std::vector<double>& d) {
    Csr a;
    a.n = n;
    a.rp.assign(static_cast<std::size_t>(n) + 1, 0);
    for (int r = 0; r < n; ++r) {
        for (int c = 0; c < n; ++c) {
            const double x = d[static_cast<std::size_t>(r) * n + c];
            if (x != 0.0) { a.ci.push_back(c); a.v.push_back(x); }
        }
        a.rp[r + 1] = static_cast<int>(a.ci.size());
    }
    a.reserve_nonnull();
    return a;
}

inline std::vector<double> to_dense(const Csr& a) {
    std::vector<double> d(static_cast<std::size_t>(a.n) * a.n, 0.0);
    for (int r = 0; r < a.n; ++r)
        for (int k = a.rp[r]; k < a.rp[r + 1]; ++k)
            d[static_cast<std::size_t>(r) * a.n + a.ci[k]] = a.v[k];
    return d;
}

// ----------------------------------------------------------- validation
// Structural check of canonical CSR: sizes, pointers, bounds, sorted+unique.
inline bool is_valid(const Csr& a, std::string* why = nullptr) {
    auto fail = [&](const std::string& m) { if (why) *why = m; return false; };
    if (a.n <= 0) return fail("n <= 0");
    if (a.rp.size() != static_cast<std::size_t>(a.n) + 1) return fail("rp size != n+1");
    if (a.rp[0] != 0) return fail("rp[0] != 0");
    for (int r = 0; r < a.n; ++r)
        if (a.rp[r + 1] < a.rp[r]) return fail("rp not nondecreasing at row " + std::to_string(r));
    const std::size_t nnz = static_cast<std::size_t>(a.rp[a.n]);
    if (a.ci.size() != nnz || a.v.size() != nnz) return fail("ci/v size != nnz");
    for (int r = 0; r < a.n; ++r)
        for (int k = a.rp[r]; k < a.rp[r + 1]; ++k) {
            if (a.ci[k] < 0 || a.ci[k] >= a.n) return fail("column out of range in row " + std::to_string(r));
            if (k > a.rp[r] && a.ci[k] <= a.ci[k - 1]) return fail("columns not sorted/unique in row " + std::to_string(r));
        }
    return true;
}

// Independent reference: counting sort by column, O(n + nnz). Not a plotted method.
inline Csr reference_transpose(const Csr& a) {
    Csr t;
    t.n = a.n;
    t.rp.assign(static_cast<std::size_t>(a.n) + 1, 0);
    const std::size_t nnz = static_cast<std::size_t>(a.nnz());
    t.ci.resize(nnz);
    t.v.resize(nnz);
    for (std::size_t k = 0; k < nnz; ++k) ++t.rp[a.ci[k] + 1];
    for (int c = 0; c < a.n; ++c) t.rp[c + 1] += t.rp[c];
    std::vector<int> next(t.rp.begin(), t.rp.end() - 1);
    for (int r = 0; r < a.n; ++r)
        for (int k = a.rp[r]; k < a.rp[r + 1]; ++k) {
            const int dst = next[a.ci[k]]++;
            t.ci[dst] = r;
            t.v[dst] = a.v[k];
        }
    t.reserve_nonnull();
    return t;
}

// Canonical CSR from (row_start, row_end) arrays whose rows may be unsorted
// (e.g. a library export). Sorting happens here, outside any timing.
inline Csr canonicalize(int n, const int* row_start, const int* row_end, const int* col,
                        const double* val, int index_base) {
    Csr t;
    t.n = n;
    t.rp.assign(static_cast<std::size_t>(n) + 1, 0);
    std::vector<std::pair<int, double>> row;
    for (int r = 0; r < n; ++r) {
        row.clear();
        for (int k = row_start[r] - index_base; k < row_end[r] - index_base; ++k)
            row.emplace_back(col[k] - index_base, val[k]);
        std::sort(row.begin(), row.end(),
                  [](const std::pair<int, double>& x, const std::pair<int, double>& y) { return x.first < y.first; });
        for (const auto& e : row) { t.ci.push_back(e.first); t.v.push_back(e.second); }
        t.rp[r + 1] = static_cast<int>(t.ci.size());
    }
    t.reserve_nonnull();
    return t;
}

// Exact equality of two canonical CSR matrices.
inline bool equal(const Csr& a, const Csr& b) {
    return a.n == b.n && a.rp == b.rp && a.ci == b.ci && a.v == b.v;
}

// Number of differing entries (for diagnostics), counting structure mismatches.
inline std::int64_t mismatches(const Csr& expect, const Csr& got) {
    if (expect.n != got.n || expect.rp.size() != got.rp.size()) return -1;
    std::int64_t bad = 0;
    for (std::size_t i = 0; i < expect.rp.size(); ++i) bad += expect.rp[i] != got.rp[i];
    const std::size_t m = std::min(expect.ci.size(), got.ci.size());
    for (std::size_t k = 0; k < m; ++k) bad += (expect.ci[k] != got.ci[k]) || (expect.v[k] != got.v[k]);
    bad += static_cast<std::int64_t>(std::max(expect.ci.size(), got.ci.size()) - m);
    return bad;
}

// ---------------------------------------------------------- fingerprint
// 64-bit FNV-1a over n, nnz and the raw bytes of rp, ci, v (both platforms are
// little-endian x86-64 / arm64 with IEEE-754 doubles).
inline std::uint64_t fnv1a(std::uint64_t h, const void* data, std::size_t bytes) {
    const unsigned char* p = static_cast<const unsigned char*>(data);
    for (std::size_t i = 0; i < bytes; ++i) { h ^= p[i]; h *= 0x100000001B3ULL; }
    return h;
}

inline std::uint64_t fingerprint(const Csr& a) {
    std::uint64_t h = 0xCBF29CE484222325ULL;
    const std::int64_t header[2] = {a.n, a.nnz()};
    h = fnv1a(h, header, sizeof(header));
    h = fnv1a(h, a.rp.data(), a.rp.size() * sizeof(int));
    h = fnv1a(h, a.ci.data(), a.ci.size() * sizeof(int));
    h = fnv1a(h, a.v.data(), a.v.size() * sizeof(double));
    return h;
}

inline std::string hex(std::uint64_t h) {
    char buf[17];
    std::snprintf(buf, sizeof(buf), "%016llx", static_cast<unsigned long long>(h));
    return buf;
}

// Logical payload of one canonical CSR with 8-byte values and 4-byte indices.
inline double csr_bytes(std::int64_t n, std::int64_t nnz) {
    return 12.0 * static_cast<double>(nnz) + 4.0 * static_cast<double>(n + 1);
}

}  // namespace csr
