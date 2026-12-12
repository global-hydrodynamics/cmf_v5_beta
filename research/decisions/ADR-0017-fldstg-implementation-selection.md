# ADR-0017: Keep DEF as the standard FLDSTG implementation

- **Status:** accepted
- **Date:** 2026-12-12
- **Event IDs:** EV-1088–EV-1089
- **Decision owner:** Dai Yamazaki (maintainer)

## Context

Three FLDSTG implementations exist: `CMF_CALC_FLDSTG_DEF`, `CMF_OPT_FLDSTG_SIMD`, and `CMF_OPT_FLDSTG_ES`. The alternatives were benchmarked after an earlier SIMD depth-calculation bug fix. The purpose was to decide whether the alternative implementations should be adopted for v5 use, not to add another optimization feature.

The measured effect depended on platform and domain. Cloud's three-year Mekong measurements showed both SIMD and ES slower than DEF for cumulative FLDSTG time under the reported GNU Fortran settings. Apple Silicon showed a favorable SIMD result for Mekong but no whole-run advantage for the one-run global case. Numerical comparisons also showed unresolved local flood-fraction differences, including an ES flat-layer case with floating-point exception flags.

## Alternatives considered

1. Adopt SIMD as a general CPU optimization or expose a new Namelist option.
2. Adopt ES as a general CPU optimization.
3. Remove the alternatives.
4. Keep DEF as standard while retaining SIMD and ES as inactive, architecture-specific implementations for future evaluation.

## Decision and rationale

Choose alternative 4:

- Keep `CMF_CALC_FLDSTG_DEF` as the standard implementation.
- Preserve `CMF_OPT_FLDSTG_SIMD` for possible future optimization work.
- Preserve `CMF_OPT_FLDSTG_ES` for vector processors and maintain the existing `LSTG_ES` option.
- Do not add a SIMD Namelist option or call path.
- Do not recommend SIMD or ES as generally faster implementations on CPU environments at this time.
- Reevaluate alternatives on other hardware or compilers when there is a concrete use case.
- Resolve the observed numerical inconsistencies before using an alternative broadly for scientific calculations.

This decision is architecture-specific rather than a claim that ES is ineffective on vector processors. The maintainer confirms prior acceleration on the Earth Simulator; no quantitative historical result was available for this record, so no speedup is stated.

## Consequences and compatibility constraints

No implementation, runtime behavior, numerical algorithm, or public interface is changed by this record. Existing alternatives remain available in source as before; DEF remains the default, and `LSTG_ES` remains the ES selector. Successful execution and finite output values are not treated as proof of numerical equivalence.

## Evidence and implementation links

- [Benchmark and numerical evidence, VR-0343](../records/validation_runs/VR-0343.md)
- [Development task, DT-0297](../records/DT-0297.md)
- [Earlier SIMD bug-fix discussion, DR-0059](../records/discussions/DR-0059.md)
- Maintainer decision: EV-1088

## Supersedes / superseded by

None.
