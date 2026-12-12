# MPI Module Refactoring — Implementation Plan

**Status:** Phases 2a–4 implementation and focused standalone validation are complete on `feature/package-builder`. The maintainer-approved final cleanup simplifies Path collectives and public interfaces; its evidence is recorded separately. IFS/MPL runtime validation remains unperformed.

The plan preserves established scientific and I/O behavior. Phase 1 survey findings remain historical evidence; later maintainer clarifications are recorded separately in the approved specification and decision records.

See the [survey](mpi_module_refactoring_survey.md), [approved specification](mpi_module_refactoring_spec.md), and [open questions](mpi_module_refactoring_open_questions.md).

## Authorization and branch

The maintainer has authorized implementation on the existing `feature/package-builder` branch under the maintainer-led v5 refactoring policy now recorded in root `AGENTS.md`. The branch-local status and task records manage progress; publication of a project row to `origin/main` is not a prerequisite. Continue to avoid direct pushes or merges to `main`.

## Phase 2a — Generic interfaces and runtime contracts (L1)

1. Introduce kind-based generics for map operations, map restoration, and semantically distinct Path operations. Keep `JPRB` aliases from creating ambiguous specifics.
2. Migrate in-repository callers from precision-specific names. Remove old specifics unless an actual external Coupler dependency is found.
3. Provide common MPI/non-MPI call forms where feasible without dependency cycles or a new abstraction framework.
4. Retain communicator process count separately from Map region count. Validate the one-rank/one-region correspondence and safe collective failure before region-specific operations.
5. Confirm `NSEQALL==NSEQMAX` on the current supported Maps, the active vector extent, coordinate bounds/uniqueness, and each rank's region ownership. Report a violation; do not patch routing or add a duplicate-merge rule.
6. Request/check `MPI_THREAD_FUNNELED` only after confirming no model MPI call occurs inside an OpenMP parallel region. Preserve externally owned IFS lifecycle.
7. Simplify remaining reductions by consumer. Keep adaptive timestep's all-rank MIN, precision/conversion order, and synchronization point unchanged.

**Focused L1 evidence:** MPI and non-MPI builds; generic resolution under default and `SinglePrec_CMF`; representative coordinate/region and vector-size checks; mismatch failure without rank hang; existing standalone interfaces. Do not run the broad integration matrix here.

## Phase 2b — Local-vector communication and root Map restoration (L1)

1. Gather each rank's active vector count and local values to root using `MPI_Gatherv` unless direct source inspection supports a simpler collective.
2. Gather/retain vector coordinate information once after Map–Vector setup, with checked coordinate, count, displacement, and allocation arithmetic. Avoid flattened-index overflow and do not introduce unnecessary large-count/chunked MPI support.
3. Confirm one owner per river/mouth coordinate, then reconstruct the root `(NX,NY)` map by direct assignment. Do not use `MPI_MIN` for this restoration. Preserve `RMIS`/`DMIS` for unassigned cells, output kind and conversion order.
4. Reuse one root receive buffer across fields. Keep global receive data/coordinates as communication state, not scientific model state.
5. Apply the new path to root-written Output/Restart map products. Leave rank-local Binary vector outputs unchanged; keep Path aggregation separate.

**Focused L1 evidence:** compare old and new restored maps for a fixed representative MPI map, missing cells and valid values; exercise both precision modes; verify one-owner coordinates, root-only full-map allocation, Restart values and continuation. Check the old sentinel-plus-MIN extraction assumption against actual sentinel and valid-value ranges. If ownership is violated, stop and report instead of adding MIN/last-writer behavior.

## Phase 3 — Path communication and MPI cleanup (L1)

- Keep global Path IDs, `NPTHOUT`/`NPTHLEV` layout, and replicated all-rank Path arrays.
- Use one `CMF_MPI_ALLREDUCE_PTH` generic with real32/real64 specifics and an explicit optional `MASK_INVALID` argument. Preserve the existing call-specific endpoint masking for Output and each Restart representation; do not infer that this history is caused by precision.
- Use in-place `MPI_Allreduce` for standalone Paths and `MPL_ALLREDUCE` for IFS/MPL. Path arrays are already replicated and Output/Restart collectives are infrequent; prioritize a simple shared interface over the small Root-only Reduce saving and its DUMMY receive buffer. Do not claim measured performance improvement.
- Use `CMF_MPI_ALLREDUCE_MAP` for the JPRB Forcing map reduction; remove the duplicate Fraction interface after confirming JPRB aliases an existing generic kind in both precision modes.
- Remove obsolete precision-specific routines, buffers, debug code and historical comments only after direct-use and compiler evidence confirms they are obsolete.
- Reuse MPL operations available in source. Keep an `MPL_ALLREDUCE` compatibility path when MPL gather/reduce APIs or lifecycle cannot be verified; do not claim IFS runtime validation without the actual environment.

**Focused L1 evidence:** Path IDs/layers, valid/invalid paths, output/restart kinds and mask behavior; compare Path Output/Restart values against the prior Reduce implementation for the same Map and fields; compile MPI default/single precision and non-MPI configurations. Report IFS/MPL as unvalidated if its runtime is unavailable.

## Phase 4 — Focused integration validation (L2)

Use existing `ext02-mpi_mekong` inputs and the same MPI region map and scientific conditions. Preserve a pre-refactor executable/source as the comparison baseline.

- Build MPI and non-MPI configurations, including default and single precision where supported.
- Compare representative Output and Restart maps: coordinates, valid values, missing cells and precision.
- Check Path IDs/layers, endpoint masks, Restart creation/readback, and restart continuation.
- Exercise invalid MPI-rank/Map-region counts and verify coordinated failure.
- Preserve rank-local Binary Vector Output behavior.
- Keep equivalence to the same region decomposition distinct from comparison across different decompositions; do not interpret dropped-path differences as refactor noise.
- Run IFS integration only if supported environment/API is available; report absence rather than substituting guessed APIs.

Performance evidence may include exact buffer and communication-volume accounting, and descriptive existing ext02 timings if requested. Do not claim measured speedup or global scalability without appropriate runs.

## Vector–Map interface follow-up — MPI-transparent utility (L1)

The maintainer-approved follow-up introduces `VEC2MAP(VEC,MAP[,SCOPE])` in
`CMF_UTILS_MOD`: `ALL` is the safe default, `ROOT` explicitly selects root-only
restoration, and `LOCAL` performs no communication. It supports all four
real32/real64 vector-to-map precision combinations and keeps `MAP2VEC` as a
concise alias for the existing local `map2vec_catm` generic. The IFS/MPL root
path intentionally keeps its existing all-rank map fallback because no
verified gather API is available. Implementation and focused evidence are
recorded in DT-0295 / VR-0341; this follow-up does not expand Phase 4 into a
full Map/backend audit.

### Final cleanup follow-up (L1)

Before changing sentinel behavior, confirm the independent `RMIS` and `DMIS`
namelist contracts. Keep `VEC2MAP`'s direct rank-1 conversion, preserve the
existing Forcing `DMIS` fill by passing its optional destination-kind
`MISSING_VALUE`, and route standalone invalid-scope failures through
`MPI_Abort` after checking MPI lifecycle state. Retain the existing IFS/MPL
termination path unless its owner provides a confirmed abort API. Validation
is limited to distinct-sentinel scope harnesses, the four precision/build
combinations, and a one-rank-invalid MPI scope case. Sediment memory layout is
explicitly deferred. See DT-0296 / VR-0342.

## Explicit exclusions

No hydrodynamic or adaptive timestep algorithm changes, MPI partition science changes, bifurcation drop-rule changes, Path distribution/local IDs, inter-region water exchange, parallel NetCDF, high-resolution global-scaling features, broad communication-backend abstraction, or unapproved IFS contract change.

## Completion evidence

The standalone implementation passed MPI and non-MPI NetCDF builds in default and `SinglePrec_CMF` precision. On the ext02 Mekong four-region Map, runtime extent/ownership checks passed; a 60-day four-rank run reproduced the maintained `outflw` and Restart state variables exactly; a one-day Restart continuation succeeded; and a four-rank/two-region mismatch was rejected promptly. See [DT-0292](../research/records/DT-0292.md) and [VR-0338](../research/records/validation_runs/VR-0338.md). IFS/MPL runtime behavior and other MPI Maps were not validated.

The later final cleanup supersedes the Root-only Path `MPI_Reduce` choice:
Path `MPI_Allreduce` is used with explicit missing-endpoint policy, and JPRB
Forcing maps use `CMF_MPI_ALLREDUCE_MAP`. Focused final-cleanup evidence is
recorded in [DT-0294](../research/records/DT-0294.md) and [VR-0340](../research/records/validation_runs/VR-0340.md).
