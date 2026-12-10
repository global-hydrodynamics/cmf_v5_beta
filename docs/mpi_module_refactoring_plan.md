# MPI Module Refactoring — Proposed Implementation Plan

**Status:** Proposed following Phase 1; no implementation phase is authorized by this document alone.

The plan is deliberately staged around correctness contracts before optimization. It may be reordered after maintainer review, but must not broaden into routing or numerical changes.

See the [survey](mpi_module_refactoring_survey.md), [proposed specification](mpi_module_refactoring_spec.md), and [open questions](mpi_module_refactoring_open_questions.md).

## Phase 2 — Public interfaces and runtime contracts (L1)

**Prerequisite decisions:** project/branch registration; legacy API compatibility; Standalone-versus-IFS boundary; local-vector extent contract.

1. Introduce kind-based generic interfaces for map and path operations, plus a clearly named full-map restoration interface. Keep separate concepts separate.
2. Convert internal callers from precision-specific imports/calls to generics. Retain compatibility wrappers if approved.
3. Add non-MPI behavior for the shared call shape only if it can be done without a dependency cycle or broad utility redesign.
4. Separate communicator process count from the loaded map region count and add a collective-safe mismatch check before region-specific work.
5. Request and verify `MPI_THREAD_FUNNELED` only after confirming all model MPI calls are outside OpenMP parallel regions. Keep existing IFS lifecycle untouched until its contract is confirmed.
6. Simplify the remaining scalar/path reductions only where actual consumers establish the required collective scope. Preserve adaptive timestep behavior and all path masks/sentinels.

**Focused checks:** build supported non-MPI and MPI configurations; exercise generic resolution in both `SinglePrec_CMF` modes; verify a rank/map count mismatch exits without a peer hang; preserve existing standalone and coupled compile interfaces where available. No hydrodynamic algorithm change is allowed.

## Phase 3 — Standalone local-vector-to-root-map gather (L1, possibly L2 at integration)

**Prerequisites:** Phase 2 contracts plus an explicit decision on active local vector extent and duplicate coordinate semantics.

If introducing the generic restoration API and migrating the same Output/Restart callers in separate commits would duplicate edits, Phase 2 and 3 may be delivered in one implementation change. The vector-extent and merge contracts remain prerequisites either way.

1. Gather each rank's actual vector count and required map coordinates to root. Use `MPI_Gatherv` for variable payload sizes unless measured code constraints favor a simpler direct alternative.
2. Reuse coordinate metadata across output fields where safe; reuse one root receive buffer rather than storing a full Global Vector per field.
3. Reconstruct the `(NX,NY)` map on root only. Initialize with the established missing sentinel and apply `MIN` for duplicate coordinates to reproduce current AllReduce results.
4. Preserve conversions at the same stage and precision as the existing `vec*_map*` plus allreduce flow.
5. Route only root-written full-map Output/Restart paths through this interface. Preserve rank-local vector Binary output and distinct Path handling.
6. Check count, displacement, index, and allocation arithmetic before allocation/communication. Do not claim support beyond checked limits; add chunking only if approved and needed.

**Focused checks:** compare old and new map values for a representative fixed MPI map, including duplicate/overlap coordinates, missing cells and representative valid values; compare single/double precision; check restart map values and continuation; confirm only root allocates the full restored map. Measure target buffer sizes analytically and record observed runtime only if the maintainer requests performance evidence.

## Phase 4 — Focused integration validation (L1/L2 boundary)

Use existing `ext02-mpi_mekong` inputs and identical MPI region assignment. Do not regenerate maps unless required by the approved task.

- Build non-MPI and MPI-enabled targets; include `SinglePrec_CMF` and default precision where supported.
- Compare changed Output and Restart fields against the pre-refactor executable/source for the same configuration and region map, with exact or tolerance criteria chosen per preserved conversion path.
- Include missing values, duplicate coordinate merges, Path ID/layer and endpoint-mask behavior, and restart continuation.
- Exercise rank-count/map-region mismatch and verify coordinated failure.
- For any changed IFS source, validate only with the real supported coupling build/runtime; absence of IFS/MPL dependencies must be reported, not replaced by guessed stubs.
- Keep scientific validation distinct from software compatibility. Do not require bitwise equivalence across different MPI region maps.

## Excluded unless separately approved

No changes to routing, MPI region assignment science, bifurcation exclusion criteria, adaptive timestep formula or synchronization frequency, hydrodynamic equations, NetCDF parallel I/O, or externally owned IFS interfaces. No broad backend abstraction or global MPI framework.
