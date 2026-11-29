// Backend hooks for the compiler-generated kernels (no runtime setup needed).
// Kept out of transpose.cpp so the kernel translation unit holds only the loop.
#include "transpose.hpp"

void transpose_backend_init(int /*threads*/) {}

std::string transpose_backend_info() {
    return "native kernel (transpose.cpp)";
}
