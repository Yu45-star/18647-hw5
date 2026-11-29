// HW5 Part 2 -- uniform interface the harness uses for every method.
//
// Timing contract (identical for all methods):
//   prepare()  untimed  -- e.g. allocate output arrays / create MKL input handle
//   run()      TIMED    -- one complete transpose producing a materialized CSR
//   result()   untimed  -- canonical copy of the last output for validation
//   release()  untimed  -- e.g. destroy the MKL output handle
// The harness calls release() between timed calls, outside the timed interval.
#pragma once

#include "csr.hpp"

#include <memory>
#include <string>

struct CsrView {
    int n = 0;
    int nnz = 0;
    const int* rp = nullptr;
    const int* ci = nullptr;
    const double* v = nullptr;
};

class TransposeBackend {
public:
    virtual ~TransposeBackend() = default;
    virtual void prepare(const CsrView& in) = 0;
    virtual void poison() {}                       // fill outputs with sentinels
    virtual void run() = 0;
    virtual csr::Csr result() = 0;
    virtual void release() {}
    virtual std::string info() const = 0;          // static description
    virtual std::string diagnostics() const { return ""; }  // e.g. export/destroy times
};

// Implemented by backend_native.cpp (naive kernel) or transpose_mkl.cpp (MKL).
// Must be called before anything else (MKL selects interface/threading layers).
std::unique_ptr<TransposeBackend> make_backend(int threads);
