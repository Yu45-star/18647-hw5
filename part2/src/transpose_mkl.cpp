// HW5 Part 2 -- sparse CSR transpose via Intel oneMKL Inspector-Executor API.
//
// Timed run() = mkl_sparse_convert_csr(A, TRANSPOSE, &B) + mkl_sparse_d_export_csr(B)
//   on a FRESHLY CREATED input handle A. Untimed release() destroys B and A and
//   re-creates A (create_csr only records our array pointers).
//
// Why a fresh handle per call: the ece000 pilot (part2/results/pilot_20261129_114405)
// reused one input handle for every call and measured ~0.5 us per conversion
// independent of N (128..2048), i.e. up to ~1900 GB/s -- physically impossible
// for materializing a transpose of ~42k nonzeros. MKL evidently keeps state in
// the source handle after the first conversion, so repeated conversions on the
// same handle do not redo the transpose. Re-creating A makes every timed call a
// from-scratch transpose, like the baseline. Export is included in the timed
// interval so a conversion that defers work until export would still be counted.
//
// Ownership: A borrows the harness's input arrays (kept alive by the harness for
// the whole run). B's storage is allocated by MKL inside the timed call; export
// pointers are borrowed from B, copied (untimed) for validation, never freed by us.
// Reference: oneMKL Developer Reference, Sparse BLAS Inspector-Executor routines
// mkl_sparse_?_create_csr, mkl_sparse_convert_csr, mkl_sparse_?_export_csr.
#include "backend.hpp"

#include <mkl.h>

#include <chrono>
#include <stdexcept>
#include <string>

static_assert(sizeof(MKL_INT) == sizeof(int), "expects MKL LP64 interface (32-bit MKL_INT)");

namespace {

void check(sparse_status_t st, const char* what) {
    if (st != SPARSE_STATUS_SUCCESS) {
        throw std::runtime_error(std::string(what) + " failed with sparse_status_t=" +
                                 std::to_string(static_cast<int>(st)));
    }
}

double now_s() {
    return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count();
}

class MklBackend final : public TransposeBackend {
public:
    explicit MklBackend(int threads) : threads_(threads) {}
    ~MklBackend() override {
        destroy_output();
        destroy_input();
    }

    void prepare(const CsrView& in) override {
        destroy_output();
        destroy_input();
        in_ = in;
        create_input();
    }

    void run() override {   // TIMED: convert + export on a fresh input handle
        check(mkl_sparse_convert_csr(a_, SPARSE_OPERATION_TRANSPOSE, &b_), "mkl_sparse_convert_csr");
        check(mkl_sparse_d_export_csr(b_, &base_, &rows_, &cols_, &rs_, &re_, &ci_, &v_),
              "mkl_sparse_d_export_csr");
    }

    csr::Csr result() override {   // untimed copy of borrowed export pointers
        if (!b_) throw std::logic_error("result() without a converted matrix");
        if (rows_ != in_.n || cols_ != in_.n) throw std::runtime_error("MKL transpose has wrong dimensions");
        const int b = (base_ == SPARSE_INDEX_BASE_ONE) ? 1 : 0;
        return csr::canonicalize(in_.n, rs_, re_, ci_, v_, b);
    }

    void release() override {      // untimed: drop B, replace A by a fresh handle
        if (!b_) return;           // nothing converted since the last release
        const double t0 = now_s();
        destroy_output();
        destroy_input();
        create_input();
        last_release_s_ = now_s() - t0;
    }

    std::string info() const override {
        char version[512] = {0};
        mkl_get_version_string(version, static_cast<int>(sizeof(version)));
        return std::string(version) + "; mkl_get_max_threads=" + std::to_string(mkl_get_max_threads()) +
               "; threads_requested=" + std::to_string(threads_) +
               "; LP64; timed = convert_csr(TRANSPOSE) + export_csr on a fresh input handle";
    }

    std::string diagnostics() const override {
        return "last untimed release (destroy B + destroy/re-create A) seconds=" +
               std::to_string(last_release_s_);
    }

private:
    void create_input() {
        // MKL's API takes non-const pointers; create_csr does not modify the arrays.
        int* rp = const_cast<int*>(in_.rp);
        check(mkl_sparse_d_create_csr(&a_, SPARSE_INDEX_BASE_ZERO, in_.n, in_.n, rp, rp + 1,
                                      const_cast<int*>(in_.ci), const_cast<double*>(in_.v)),
              "mkl_sparse_d_create_csr");
    }
    void destroy_input() {
        if (a_) { mkl_sparse_destroy(a_); a_ = nullptr; }
    }
    void destroy_output() {
        if (b_) { mkl_sparse_destroy(b_); b_ = nullptr; }
        rs_ = re_ = ci_ = nullptr;
        v_ = nullptr;
    }

    int threads_;
    CsrView in_;
    sparse_matrix_t a_ = nullptr;
    sparse_matrix_t b_ = nullptr;
    sparse_index_base_t base_ = SPARSE_INDEX_BASE_ZERO;
    MKL_INT rows_ = 0, cols_ = 0;
    MKL_INT *rs_ = nullptr, *re_ = nullptr, *ci_ = nullptr;
    double* v_ = nullptr;
    double last_release_s_ = 0.0;
};

}  // namespace

std::unique_ptr<TransposeBackend> make_backend(int threads) {
    // Must precede every other MKL call.
    mkl_set_interface_layer(MKL_INTERFACE_LP64);
    if (threads <= 1) {
        mkl_set_threading_layer(MKL_THREADING_SEQUENTIAL);
    } else {
        mkl_set_threading_layer(MKL_THREADING_INTEL);
        mkl_set_dynamic(0);
        mkl_set_num_threads(threads);
    }
    return std::make_unique<MklBackend>(threads);
}
