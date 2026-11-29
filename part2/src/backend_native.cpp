// HW5 Part 2 -- backend for the compiler-generated naive kernel.
// Output arrays are allocated once in prepare() (untimed); each run() rewrites
// all of trp / tci / tv. Kept out of transpose.cpp so the kernel translation
// unit contains only the loop nest.
#include "backend.hpp"
#include "transpose.hpp"

#include <algorithm>
#include <vector>

namespace {

class NativeBackend final : public TransposeBackend {
public:
    void prepare(const CsrView& in) override {
        in_ = in;
        trp_.assign(static_cast<std::size_t>(in.n) + 1, 0);
        tci_.assign(std::max(1, in.nnz), 0);   // >= 1 element: data() is never null
        tv_.assign(std::max(1, in.nnz), 0.0);
    }
    void poison() override {
        std::fill(trp_.begin(), trp_.end(), -1);
        std::fill(tci_.begin(), tci_.end(), -1);
        std::fill(tv_.begin(), tv_.end(), -1.0);   // generated values are always >= 1
    }
    void run() override {
        transpose_csr_scan(in_.n, in_.rp, in_.ci, in_.v, trp_.data(), tci_.data(), tv_.data());
    }
    csr::Csr result() override {
        csr::Csr t;
        t.n = in_.n;
        t.rp = trp_;
        t.ci.assign(tci_.begin(), tci_.begin() + in_.nnz);
        t.v.assign(tv_.begin(), tv_.begin() + in_.nnz);
        // A kernel that writes fewer/more entries than nnz is caught by
        // validation through trp_[n] and the sentinel values.
        t.reserve_nonnull();
        return t;
    }
    std::string info() const override {
        return "native naive scan kernel (transpose.cpp), preallocated output";
    }

private:
    CsrView in_;
    std::vector<int> trp_, tci_;
    std::vector<double> tv_;
};

}  // namespace

std::unique_ptr<TransposeBackend> make_backend(int /*threads*/) {
    return std::make_unique<NativeBackend>();
}
