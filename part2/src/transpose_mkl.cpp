// HW5 Part 2 -- sparse CSR transpose via Intel oneMKL Inspector-Executor API.
//
//   prepare(): mkl_sparse_d_create_csr  -> input handle A (borrows our arrays;
//              they stay alive in the harness for A's whole lifetime)
//   run():     mkl_sparse_convert_csr(A, SPARSE_OPERATION_TRANSPOSE, &B)
//              -> new, materialized CSR handle B (MKL allocates its storage
//              internally; that allocation is inside the timed interval)
//   result():  mkl_sparse_d_export_csr(B, ...) -> pointers BORROWED from B,
//              copied into canonical CSR; never freed by us
//   release(): mkl_sparse_destroy(B)  (untimed)
// Reference: oneMKL Developer Reference, "Sparse BLAS Inspector-Executor"
// (mkl_sparse_?_create_csr, mkl_sparse_convert_csr, mkl_sparse_?_export_csr).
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
        release();
        if (a_) mkl_sparse_destroy(a_);
    }

    void prepare(const CsrView& in) override {
        release();
        if (a_) { mkl_sparse_destroy(a_); a_ = nullptr; }
        n_ = in.n;
        // MKL's API takes non-const pointers; create_csr does not modify the arrays.
        int* rp = const_cast<int*>(in.rp);
        check(mkl_sparse_d_create_csr(&a_, SPARSE_INDEX_BASE_ZERO, in.n, in.n, rp, rp + 1,
                                      const_cast<int*>(in.ci), const_cast<double*>(in.v)),
              "mkl_sparse_d_create_csr");
    }

    void run() override {
        // The harness guarantees release() was called, so b_ is null here.
        check(mkl_sparse_convert_csr(a_, SPARSE_OPERATION_TRANSPOSE, &b_), "mkl_sparse_convert_csr");
    }

    csr::Csr result() override {
        if (!b_) throw std::logic_error("result() without a converted matrix");
        sparse_index_base_t base;
        MKL_INT rows = 0, cols = 0;
        MKL_INT *rs = nullptr, *re = nullptr, *ci = nullptr;
        double* v = nullptr;
        const double t0 = now_s();
        check(mkl_sparse_d_export_csr(b_, &base, &rows, &cols, &rs, &re, &ci, &v),
              "mkl_sparse_d_export_csr");
        last_export_s_ = now_s() - t0;
        if (rows != n_ || cols != n_) throw std::runtime_error("MKL transpose has wrong dimensions");
        const int b = (base == SPARSE_INDEX_BASE_ONE) ? 1 : 0;
        return csr::canonicalize(n_, rs, re, ci, v, b);   // copy; pointers stay owned by b_
    }

    void release() override {
        if (b_) {
            const double t0 = now_s();
            mkl_sparse_destroy(b_);
            last_destroy_s_ = now_s() - t0;
            b_ = nullptr;
        }
    }

    std::string info() const override {
        char version[512] = {0};
        mkl_get_version_string(version, static_cast<int>(sizeof(version)));
        return std::string(version) + "; mkl_get_max_threads=" + std::to_string(mkl_get_max_threads()) +
               "; threads_requested=" + std::to_string(threads_) + "; LP64";
    }

    std::string diagnostics() const override {
        return "last export_csr seconds=" + std::to_string(last_export_s_) +
               "; last destroy seconds=" + std::to_string(last_destroy_s_) +
               " (both outside the timed interval)";
    }

private:
    int threads_;
    int n_ = 0;
    sparse_matrix_t a_ = nullptr;
    sparse_matrix_t b_ = nullptr;
    double last_export_s_ = 0.0, last_destroy_s_ = 0.0;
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
