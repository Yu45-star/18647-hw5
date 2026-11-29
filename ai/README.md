# Generative AI usage (HW5)

This is a summary of how generative AI tools were used in this homework. All final decisions, every remote run on ece000, and all submissions were made by the student. Every reported number comes from measurements on ece000.

## Tools

| Tool | Used for |
|---|---|
| OpenAI ChatGPT | Drafting the initial development plans: `docs/development_plan.md` (Part 1) and `docs/development_plan_part2.md` (Part 2), and the prompts given to Claude Code |
| Anthropic Claude Code (CLI/VS Code) | Reviewing the plans; implementing code, scripts and Makefile; local (macOS) testing; reading ece000 results; drafting the `analysis.md` files |

## Prompt list (chronological, condensed)

1. **Part 1 plan review.** "Read `development_plan.md` … perform a technical review (C++17 portability, timing methodology, dead-code elimination, fair comparison, compiler flags, CPU affinity/NUMA, MKL linking, reproducibility, handout compliance) … do not modify files until approved." The plan was approved after Q&A on `__restrict`, how to present auto-parallelization, and the handout/template.
2. **Part 1 implementation.** Skeleton, kernel, harness, Makefile, then experiment and analysis scripts. Remote outputs were pasted back at each step: build/test, assembly remarks, smoke/tune/final runs.
3. **Part 1 analysis.** Assembly interpretation, compiler-selection rule fixes, plot layout, `part1/analysis.md`.
4. **Part 2.** "Read `docs/development_plan_part2.md` … implement Part 2 (deterministic CSR generation, column-scan baseline, compiler variants, MKL sparse transpose, verification, timing) … do not fabricate results or commit without approval." Follow-ups covered:
   - the MKL timing bug (a reused handle gave about 0.5 µs per call), fixed with a fresh handle per call;
   - process-to-process variability (the SMT-sibling and time-slicing hypotheses were tested and rejected);
   - `part2/analysis.md`.
5. **Part 1 note and Part 3.** "Add the Part 1 variability note, then start Part 3." Design choices were made by the student: GCC `-O3 -march=native`, 1–6 threads on one socket, MKL reference curves. Then the kernel generator, autotuner, analysis and `part3/analysis.md`.
6. **Packaging.** This summary, the submission zip command and the Canvas text.