# 18-647 HW5 -- build system (Part 1: dense transpose).
#
# Linux (ece000): GCC / Clang compiler variants + Intel oneMKL.
#   source setup_env.sh            # provides MKLROOT, compilers, Python
#   make part1-all part1-test
# macOS (development only): portable "local_*" variants, no MKL / OpenMP.
#   make part1-compiler part1-test part1-asan
#
# Overridable: CXX_GCC, CXX_CLANG, CXX_ICPX, CXX_LOCAL, BUILD, MKLROOT,
#              AUTOPAR_THREADS, HARNESS_OPT.

SHELL := /bin/bash
.DEFAULT_GOAL := help

UNAME_S := $(shell uname -s)
BUILD   ?= build
B1      := $(BUILD)/part1
SRC1    := part1/src
ASM1    := part1/assembly
RES1    := part1/results

CXX_GCC   ?= g++
CXX_CLANG ?= clang++
CXX_ICPX  ?= icpx
CXX_LOCAL ?= c++
AUTOPAR_THREADS ?= 6

# Flags common to every translation unit; the kernel adds its own optimization
# flags, the harness always uses HARNESS_OPT (kept fixed across variants).
STD         := -std=c++17
WARN        := -Wall -Wextra
COMMON      := $(STD) $(WARN) -fno-lto
HARNESS_OPT ?= -O2
HDRS        := $(SRC1)/transpose.hpp $(SRC1)/matrix.hpp $(SRC1)/bench_util.hpp

GCC_DIAG   := -fopt-info-vec-optimized -fopt-info-vec-missed -fopt-info-loop-optimized
CLANG_DIAG := '-Rpass=loop-vectorize|loop-unroll|polly.*' -Rpass-missed=loop-vectorize \
              -Rpass-analysis=loop-vectorize

# ---------------------------------------------------------------------------
# Variant registry: id, compiler, kernel flags, extra link flags, threads, family
# ---------------------------------------------------------------------------
VARIANTS :=
define add_variant
VARIANTS += $(1)
CXX_$(1)     := $(2)
KFLAGS_$(1)  := $(3)
LFLAGS_$(1)  := $(4)
THREADS_$(1) := $(5)
FAMILY_$(1)  := $(6)
endef

ifeq ($(UNAME_S),Linux)
  # Optional variants are enabled only if the existing toolchain supports them.
  GRAPHITE_OK := $(shell echo 'void f(double*a,int n){for(int i=0;i<n;++i)a[i]=0;}' | \
                   $(CXX_GCC) -x c++ -O3 -floop-nest-optimize -c -o /dev/null - >/dev/null 2>&1 && echo yes)
  POLLY_OK    := $(shell echo 'void f(){}' | \
                   $(CXX_CLANG) -x c++ -O3 -mllvm -polly -c -o /dev/null - >/dev/null 2>&1 && echo yes)
  ICPX_OK     := $(shell command -v $(CXX_ICPX) >/dev/null 2>&1 && echo yes)
  CLANG_OK    := $(shell command -v $(CXX_CLANG) >/dev/null 2>&1 && echo yes)

  BASELINE := gcc_o1
  $(eval $(call add_variant,gcc_o1,$(CXX_GCC),-O1,,1,gcc))
  $(eval $(call add_variant,gcc_o2_native,$(CXX_GCC),-O2 -march=native,,1,gcc))
  $(eval $(call add_variant,gcc_o3,$(CXX_GCC),-O3,,1,gcc))
  $(eval $(call add_variant,gcc_native,$(CXX_GCC),-O3 -march=native,,1,gcc))
  $(eval $(call add_variant,gcc_novec,$(CXX_GCC),-O3 -march=native -fno-tree-vectorize,,1,gcc))
  $(eval $(call add_variant,gcc_unroll,$(CXX_GCC),-O3 -march=native -funroll-loops,,1,gcc))
  ifeq ($(GRAPHITE_OK),yes)
    $(eval $(call add_variant,gcc_graphite,$(CXX_GCC),-O3 -march=native -floop-nest-optimize,,1,gcc))
  endif
  $(eval $(call add_variant,gcc_auto_parallel,$(CXX_GCC),-O3 -march=native -ftree-parallelize-loops=$(AUTOPAR_THREADS),-ftree-parallelize-loops=$(AUTOPAR_THREADS),$(AUTOPAR_THREADS),gcc))
  # Clang variants only if clang++ exists (ece000: Clang 20.1.8), so a GCC-only
  # machine can still build and test everything else.
  ifeq ($(CLANG_OK),yes)
    $(eval $(call add_variant,clang_o3,$(CXX_CLANG),-O3,,1,clang))
    $(eval $(call add_variant,clang_native,$(CXX_CLANG),-O3 -march=native,,1,clang))
    $(eval $(call add_variant,clang_unroll,$(CXX_CLANG),-O3 -march=native -funroll-loops,,1,clang))
  endif
  ifeq ($(POLLY_OK),yes)
    $(eval $(call add_variant,clang_polly,$(CXX_CLANG),-O3 -march=native -mllvm -polly,,1,clang))
  endif
  ifeq ($(ICPX_OK),yes)
    $(eval $(call add_variant,icpx_xhost,$(CXX_ICPX),-O3 -xHost,,1,clang))
  endif
else
  # macOS development build: compiler is whatever CXX_LOCAL is (Apple clang).
  BASELINE := local_o1
  $(eval $(call add_variant,local_o1,$(CXX_LOCAL),-O1,,1,clang))
  $(eval $(call add_variant,local_o3,$(CXX_LOCAL),-O3,,1,clang))
  $(eval $(call add_variant,local_native,$(CXX_LOCAL),-O3 -march=native,,1,clang))
endif

VARIANT_BINS := $(addprefix $(B1)/,$(VARIANTS))

# One executable per variant: kernel TU with the variant's flags, harness TUs
# with HARNESS_OPT, all compiled by the variant's compiler.
define variant_rule
$(B1)/$(1): $(SRC1)/transpose.cpp $(SRC1)/benchmark.cpp $(SRC1)/backend_native.cpp $(HDRS) Makefile
	@mkdir -p $(B1)/obj/$(1)
	$(CXX_$(1)) $(COMMON) $(KFLAGS_$(1)) -c $(SRC1)/transpose.cpp -o $(B1)/obj/$(1)/transpose.o
	$(CXX_$(1)) $(COMMON) $(HARNESS_OPT) -c $(SRC1)/benchmark.cpp -o $(B1)/obj/$(1)/benchmark.o
	$(CXX_$(1)) $(COMMON) $(HARNESS_OPT) -c $(SRC1)/backend_native.cpp -o $(B1)/obj/$(1)/backend_native.o
	$(CXX_$(1)) $(B1)/obj/$(1)/transpose.o $(B1)/obj/$(1)/benchmark.o $(B1)/obj/$(1)/backend_native.o $(LFLAGS_$(1)) -o $$@

$(ASM1)/$(1).s: $(SRC1)/transpose.cpp $(SRC1)/transpose.hpp Makefile
	@mkdir -p $(ASM1)
	$(CXX_$(1)) $(COMMON) $(KFLAGS_$(1)) -S -fno-asynchronous-unwind-tables \
	  $(if $(filter gcc,$(FAMILY_$(1))),$(GCC_DIAG) $(if $(findstring parallelize,$(KFLAGS_$(1))),-fdump-tree-parloops-details -dumpbase $(ASM1)/$(1).cpp),$(CLANG_DIAG) -fsave-optimization-record -foptimization-record-file=$(ASM1)/$(1).opt.yaml) \
	  $(SRC1)/transpose.cpp -o $$@ 2> $(ASM1)/$(1).remarks.txt
	@echo "$(CXX_$(1)) $(COMMON) $(KFLAGS_$(1)) -S $(SRC1)/transpose.cpp" > $(ASM1)/$(1).cmd.txt
endef
$(foreach v,$(VARIANTS),$(eval $(call variant_rule,$(v))))

# ---------------------------------------------------------------------------
# Intel oneMKL variant (Linux only). Link line = verified smoke-test config.
# ---------------------------------------------------------------------------
MKL_CXX  ?= $(CXX_GCC)
MKL_INC  := -I$(MKLROOT)/include
MKL_LIBS := -L$(MKLROOT)/lib -Wl,-rpath,$(MKLROOT)/lib -l:libmkl_rt.so.2 -lpthread -lm -ldl

$(B1)/mkl: $(SRC1)/transpose_mkl.cpp $(SRC1)/benchmark.cpp $(HDRS) Makefile
	@if [ "$(UNAME_S)" != "Linux" ]; then echo "MKL target is Linux-only (ece000)"; exit 1; fi
	@if [ -z "$(MKLROOT)" ]; then echo "MKLROOT is not set: run 'source setup_env.sh' first"; exit 1; fi
	@mkdir -p $(B1)/obj/mkl
	$(MKL_CXX) $(COMMON) $(HARNESS_OPT) $(MKL_INC) -c $(SRC1)/transpose_mkl.cpp -o $(B1)/obj/mkl/transpose_mkl.o
	$(MKL_CXX) $(COMMON) $(HARNESS_OPT) -c $(SRC1)/benchmark.cpp -o $(B1)/obj/mkl/benchmark.o
	$(MKL_CXX) $(B1)/obj/mkl/transpose_mkl.o $(B1)/obj/mkl/benchmark.o $(MKL_LIBS) -o $@

# ---------------------------------------------------------------------------
# Sanitizer build of the naive kernel (development only, never for timing).
# ---------------------------------------------------------------------------
ASAN_CXX   := $(if $(filter Linux,$(UNAME_S)),$(CXX_GCC),$(CXX_LOCAL))
ASAN_FLAGS := -O1 -g -fno-omit-frame-pointer -fsanitize=address,undefined -fno-sanitize-recover=all

$(B1)/asan: $(SRC1)/transpose.cpp $(SRC1)/benchmark.cpp $(SRC1)/backend_native.cpp $(HDRS) Makefile
	@mkdir -p $(B1)
	$(ASAN_CXX) $(STD) $(WARN) $(ASAN_FLAGS) $(SRC1)/transpose.cpp $(SRC1)/benchmark.cpp $(SRC1)/backend_native.cpp -o $@

# ---------------------------------------------------------------------------
# Phony targets
# ---------------------------------------------------------------------------
.PHONY: help part1-baseline part1-compiler part1-mkl part1-all part1-test part1-asan \
        part1-assembly part1-variants part1-probe clean

help:
	@echo "Targets: part1-baseline part1-compiler part1-mkl part1-all part1-test"
	@echo "         part1-asan part1-assembly part1-variants part1-probe clean"
	@echo "         part2-baseline part2-compiler part2-mkl part2-all part2-test"
	@echo "         part2-asan part2-assembly part2-variants part2-probe"
	@echo "         part3-test part3-variants   (tuning: python part3/scripts/autotune.py tune|final)"
	@echo "Platform: $(UNAME_S); variants: $(VARIANTS)"

part1-baseline: $(B1)/$(BASELINE)
part1-compiler: $(VARIANT_BINS)
part1-mkl: $(B1)/mkl
part1-all: part1-compiler $(if $(filter Linux,$(UNAME_S)),part1-mkl)

# Exact correctness check of every built executable (MKL included when built).
part1-test: part1-compiler
	@set -e; for b in $(VARIANT_BINS) $(wildcard $(B1)/mkl); do \
	  echo "== $$b"; \
	  if [[ "$$b" == *auto_parallel* ]]; then t=$(AUTOPAR_THREADS); else t=1; fi; \
	  $$b --test --threads $$t; \
	done

part1-asan: $(B1)/asan
	$(B1)/asan --test --test-sizes 1,2,3,7,32,65,257
	$(B1)/asan --size 65 --repeats 2 --warmup 1 --target-ms 1 --method asan --header

part1-assembly: $(addprefix $(ASM1)/,$(addsuffix .s,$(VARIANTS)))

# Machine-readable variant table for part1/scripts/run_benchmark.py.
part1-variants:
	@$(foreach v,$(VARIANTS),echo "$(v)|$(CXX_$(v))|$(KFLAGS_$(v))|$(LFLAGS_$(v))|$(THREADS_$(v))|$(B1)/$(v)";)
	@if [ "$(UNAME_S)" = "Linux" ]; then echo "mkl|$(MKL_CXX)|$(HARNESS_OPT) $(MKL_INC)|$(MKL_LIBS)|1|$(B1)/mkl"; fi

# Records which optional optimizers exist in the current toolchain.
part1-probe:
	@mkdir -p $(RES1)
	@{ echo "date: $$(date -u +%Y-%m-%dT%H:%M:%SZ)"; echo "host: $$(hostname)"; \
	   echo "gcc: $$($(CXX_GCC) --version | head -1)"; \
	   echo "clang: $$($(CXX_CLANG) --version 2>/dev/null | head -1)"; \
	   echo "graphite (-floop-nest-optimize): $(if $(GRAPHITE_OK),available,NOT available)"; \
	   echo "polly (-mllvm -polly): $(if $(POLLY_OK),available,NOT available)"; \
	   echo "icpx: $(if $(ICPX_OK),$$(command -v $(CXX_ICPX)),NOT found)"; \
	   echo "variants: $(VARIANTS)"; } | tee $(RES1)/flag_probe.txt

# ===========================================================================
# Part 2: sparse CSR transpose. Same variant registry and flag conventions as
# Part 1; the kernel TU (transpose.cpp) gets the variant flags, the harness
# TUs get HARNESS_OPT. Part 1 rules above are unchanged.
# ===========================================================================
B2    := $(BUILD)/part2
SRC2  := part2/src
ASM2  := part2/assembly
RES2  := part2/results
HDRS2 := $(SRC2)/transpose.hpp $(SRC2)/backend.hpp $(SRC2)/csr.hpp $(SRC2)/bench_util.hpp
GCC_DIAG2 := $(GCC_DIAG) -fopt-info-loop-missed

define variant_rule_p2
$(B2)/$(1): $(SRC2)/transpose.cpp $(SRC2)/benchmark.cpp $(SRC2)/backend_native.cpp $(HDRS2) Makefile
	@mkdir -p $(B2)/obj/$(1)
	$(CXX_$(1)) $(COMMON) $(KFLAGS_$(1)) -c $(SRC2)/transpose.cpp -o $(B2)/obj/$(1)/transpose.o
	$(CXX_$(1)) $(COMMON) $(HARNESS_OPT) -c $(SRC2)/benchmark.cpp -o $(B2)/obj/$(1)/benchmark.o
	$(CXX_$(1)) $(COMMON) $(HARNESS_OPT) -c $(SRC2)/backend_native.cpp -o $(B2)/obj/$(1)/backend_native.o
	$(CXX_$(1)) $(B2)/obj/$(1)/transpose.o $(B2)/obj/$(1)/benchmark.o $(B2)/obj/$(1)/backend_native.o $(LFLAGS_$(1)) -o $$@

$(ASM2)/$(1).s: $(SRC2)/transpose.cpp $(SRC2)/transpose.hpp Makefile
	@mkdir -p $(ASM2)
	$(CXX_$(1)) $(COMMON) $(KFLAGS_$(1)) -S -fno-asynchronous-unwind-tables \
	  $(if $(filter gcc,$(FAMILY_$(1))),$(GCC_DIAG2) $(if $(findstring parallelize,$(KFLAGS_$(1))),-fdump-tree-parloops-details -dumpbase $(ASM2)/$(1).cpp),$(CLANG_DIAG) -fsave-optimization-record -foptimization-record-file=$(ASM2)/$(1).opt.yaml) \
	  $(SRC2)/transpose.cpp -o $$@ 2> $(ASM2)/$(1).remarks.txt
	@echo "$(CXX_$(1)) $(COMMON) $(KFLAGS_$(1)) -S $(SRC2)/transpose.cpp" > $(ASM2)/$(1).cmd.txt
endef
$(foreach v,$(VARIANTS),$(eval $(call variant_rule_p2,$(v))))

VARIANT_BINS2 := $(addprefix $(B2)/,$(VARIANTS))

$(B2)/mkl: $(SRC2)/transpose_mkl.cpp $(SRC2)/benchmark.cpp $(HDRS2) Makefile
	@if [ "$(UNAME_S)" != "Linux" ]; then echo "MKL target is Linux-only (ece000)"; exit 1; fi
	@if [ -z "$(MKLROOT)" ]; then echo "MKLROOT is not set: run 'source setup_env.sh' first"; exit 1; fi
	@mkdir -p $(B2)/obj/mkl
	$(MKL_CXX) $(COMMON) $(HARNESS_OPT) $(MKL_INC) -c $(SRC2)/transpose_mkl.cpp -o $(B2)/obj/mkl/transpose_mkl.o
	$(MKL_CXX) $(COMMON) $(HARNESS_OPT) -c $(SRC2)/benchmark.cpp -o $(B2)/obj/mkl/benchmark.o
	$(MKL_CXX) $(B2)/obj/mkl/transpose_mkl.o $(B2)/obj/mkl/benchmark.o $(MKL_LIBS) -o $@

$(B2)/asan: $(SRC2)/transpose.cpp $(SRC2)/benchmark.cpp $(SRC2)/backend_native.cpp $(HDRS2) Makefile
	@mkdir -p $(B2)
	$(ASAN_CXX) $(STD) $(WARN) $(ASAN_FLAGS) $(SRC2)/transpose.cpp $(SRC2)/benchmark.cpp $(SRC2)/backend_native.cpp -o $@

.PHONY: part2-baseline part2-compiler part2-mkl part2-all part2-test part2-asan \
        part2-assembly part2-variants part2-probe

part2-baseline: $(B2)/$(BASELINE)
part2-compiler: $(VARIANT_BINS2)
part2-mkl: $(B2)/mkl
part2-all: part2-compiler $(if $(filter Linux,$(UNAME_S)),part2-mkl)

# Correctness suite of every built executable (MKL included when built).
part2-test: part2-compiler
	@set -e; for b in $(VARIANT_BINS2) $(wildcard $(B2)/mkl); do \
	  echo "== $$b"; \
	  if [[ "$$b" == *auto_parallel* ]]; then t=$(AUTOPAR_THREADS); else t=1; fi; \
	  $$b --test --threads $$t; \
	done

part2-asan: $(B2)/asan
	$(B2)/asan --test
	$(B2)/asan --size 200 --density 0.02 --repeats 2 --warmup 1 --target-ms 1 --method asan --header

part2-assembly: $(addprefix $(ASM2)/,$(addsuffix .s,$(VARIANTS)))

# Machine-readable variant table for part2/scripts/run_benchmark.py.
part2-variants:
	@$(foreach v,$(VARIANTS),echo "$(v)|$(CXX_$(v))|$(KFLAGS_$(v))|$(LFLAGS_$(v))|$(THREADS_$(v))|$(B2)/$(v)";)
	@if [ "$(UNAME_S)" = "Linux" ]; then echo "mkl|$(MKL_CXX)|$(HARNESS_OPT) $(MKL_INC)|$(MKL_LIBS)|1|$(B2)/mkl"; fi

part2-probe:
	@mkdir -p $(RES2)
	@{ echo "date: $$(date -u +%Y-%m-%dT%H:%M:%SZ)"; echo "host: $$(hostname)"; \
	   echo "gcc: $$($(CXX_GCC) --version | head -1)"; \
	   echo "clang: $$($(CXX_CLANG) --version 2>/dev/null | head -1)"; \
	   echo "graphite (-floop-nest-optimize): $(if $(GRAPHITE_OK),available,NOT available)"; \
	   echo "polly (-mllvm -polly): $(if $(POLLY_OK),available,NOT available)"; \
	   echo "icpx: $(if $(ICPX_OK),$$(command -v $(CXX_ICPX)),NOT found)"; \
	   echo "variants: $(VARIANTS)"; } | tee $(RES2)/flag_probe.txt

clean:
	rm -rf $(BUILD)

# ===========================================================================
# Part 3: autotuned dense transpose. Kernels are generated and compiled by
# part3/scripts/autotune.py (GCC -O3 -march=native, -fopenmp for OpenMP
# kernels) and linked with the unchanged Part 1 harness.
# ===========================================================================
PYTHON ?= python3

.PHONY: part3-test part3-variants
part3-test:
	$(PYTHON) part3/scripts/autotune.py selftest

part3-variants:
	@echo "baseline_naive|$(CXX_GCC)|-O3 -march=native (part1/src/transpose.cpp)||1|build/part3/bin/baseline_naive"
	@echo "generated|$(CXX_GCC)|-O3 -march=native [-fopenmp] (part3/scripts/gen_kernel.py)||1-6|build/part3/bin/<kernel_id>"
