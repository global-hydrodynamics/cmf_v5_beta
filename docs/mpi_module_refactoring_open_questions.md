# MPI Module Refactoring — Decisions and Remaining Questions

## Maintainer decisions recorded

The decisions below were supplied with the approved final specification and are recorded as maintainer-confirmed design knowledge.

| Topic | Decision | Implementation consequence |
|---|---|---|
| Vector dimensions | `NSEQRIV` is downstream-connected river cells; `NSEQALL` is registered river plus mouth cells; `NSEQMAX` is vector allocation capacity retained for future cell types. Today `NSEQRIV <= NSEQALL` and `NSEQALL == NSEQMAX`. | Keep all three distinct; verify the present equality and use the current active vector extent. Do not implement future Lake support. |
| River ownership | Each river/mouth coordinate belongs to one MPI Region and therefore one rank in the supported MPI Map contract. | Check coordinate bounds, sizes, uniqueness, and region/vector correspondence. On failure, report; do not invent conflict resolution. |
| Purpose of map `MPI_MIN` | The current whole-map MIN is a sentinel-based extraction technique, not a scientific MIN merge rule. | For new Global Vector map restoration, initialize missing cells and directly assign unique coordinates; do not use MIN. Confirm existing sentinel/value assumptions. Keep other MIN reductions by their distinct semantics. |
| Path layout | Every rank keeps the full global Path array, IDs, layers, and current validity decisions. Path arrays are not distributed. | Preserve Path data layout and MIN/missing-value aggregation; use root Reduce only for root-only Output/Restart consumers. |
| Legacy specific procedures | Replace old precision-specific procedures by generics; preserve a specific name only if a real external Coupler dependency is found. | Repository callers migrate; investigate external dependency before removal. |
| IFS/MPL scope | Common interfaces and implementation are encouraged where supported. If MPL gather/reduce or lifecycle contracts cannot be verified, keep the existing MPL allreduce path. IFS runtime absence does not stop standalone work. | Do not invent MPL APIs or report unperformed IFS validation. |
| MPI initialization and consistency | Improve standalone hybrid initialization consistently with the smoke test; check actual MPI process count against the Map's Region count; reject mismatch safely. | Verify calls remain outside OpenMP regions before requesting `MPI_THREAD_FUNNELED`; avoid rank-local STOP before collective-safe failure. |
| Project branch/scope | The maintainer approved the model-source MPI refactoring on `feature/package-builder`; registration must be published to `origin/main` before any Fortran implementation. | A branch-local registration proposal is prepared. Implementation remains paused at this gate. |

## Remaining questions that do not change the approved design

- Can every supported current MPI Map satisfy `NSEQALL==NSEQMAX` and unique one-rank coordinate ownership in actual source/data setup? The maintainer defines this as the contract; focused implementation checks must verify it. A violation blocks vector-gather implementation and must be reported.
- What is the reason for the different endpoint masks in `D1PTH`/`P1PTH` versus `R1PTH`, and are all Path call sites already honoring their data contracts? Inspect actual callers before refactoring; do not unify behavior by precision.
- Which IFS caller, if any, invokes `CMF_MPI_END`, and who owns MPI finalization and MPL rank numbering? The external IFS implementation is absent here; leave its lifecycle untouched absent direct evidence.
- Does a supported IFS/MPL version offer an appropriate gather or root-reduce API? If not verified, retain MPL_ALLREDUCE compatibility behavior.
- Are any legacy concrete `CMF_MPI_*` specifics called by an external Coupler? Keep compatibility only when a concrete dependency is found.
- What maximum dimensions/counts do supported present-day Maps require? Use explicit overflow checks for current map/count representation; do not add large-count or chunked communication without need and approval.
- Does the historical macOS `mpif90` note for `D2MAP`/`P2MAP` still apply to a supported compiler? Verify before changing that comment or associated code.
- Before code work: publish the branch-local project-registration proposal to `origin/main`. Codex must not publish directly to `main`; the maintainer must complete the registry publication, after which the branch/head and scope are rechecked.

See the [Phase 1 survey and clarification history](mpi_module_refactoring_survey.md), [approved specification](mpi_module_refactoring_spec.md), and [implementation plan](mpi_module_refactoring_plan.md).
