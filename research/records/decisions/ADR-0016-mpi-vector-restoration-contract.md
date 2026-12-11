# ADR-0016: Restore MPI output maps from uniquely owned rank vectors

- Status: accepted by maintainer instruction
- Date: 2026-12-11
- Event IDs: `EV-1072`
- Decision owner: Dai Yamazaki

## Context

The Phase 1 source survey found that MPI map output converts each rank's local vector to a full `(NX,NY)` map, fills non-owned cells with an undefined sentinel, and uses `MPI_MIN` to extract values. It also found that `NSEQRIV`, `NSEQALL`, and `NSEQMAX` have distinct source roles, and that the exact ownership/vector contract needed maintainer interpretation before replacing the map collective. See the [survey](../../../docs/mpi_module_refactoring_survey.md) and [Phase 1 specification](../../../docs/mpi_module_refactoring_spec.md).

## Alternatives considered

- Gather local vector values and retain the current sentinel-plus-MIN merge.
- Gather values and coordinates to root and directly assign after validating unique ownership.
- Keep the replicated whole-map AllReduce path.
- Distribute Global Path arrays as well as river vectors.

## Decision and rationale

- `NSEQRIV` is the count of river cells with downstream connections; `NSEQALL` counts registered river and mouth cells; `NSEQMAX` is the allocation capacity retained for future cell types. The three variables remain distinct. The current model satisfies `NSEQRIV <= NSEQALL` and `NSEQALL == NSEQMAX`; the implementation verifies the current equality and uses the active current vector extent.
- Each current river/mouth coordinate is owned by one MPI Region. The implementation checks coordinate bounds, uniqueness and rank-to-region/vector correspondence. If this contract fails, stop and report rather than introducing an unapproved duplicate merge.
- The old map `MPI_MIN` is a sentinel-based value-extraction technique, not a scientific merge rule. The new root-only Global Vector restoration fills unassigned cells with the appropriate undefined value and directly assigns gathered unique coordinates. It preserves output precision and conversion order. This decision does not alter Path MIN or adaptive-timestep MIN.
- Path arrays remain global and replicated on all ranks with existing IDs, layers, and validity decisions. Root-only `MPI_Reduce` is used only for Output/Restart call sites where root is the sole consumer.
- Generic interfaces replace precision-specific in-repository calls. Preserve a legacy specific name only if a concrete external Coupler dependency is found.

## Consequences and compatibility constraints

The restoration must preserve map coordinates, assigned values, missing cells, output/restart precision, and restart continuation for the same MPI Map and scientific conditions. The old undefined-sentinel assumption must be checked against the actual valid-value ranges. No routing, partition science, Path distribution, adaptive timestep behavior, or I/O format changes are authorized.

IFS/MPL gather, rank numbering, and lifecycle are not confirmed by this record. Keep the existing MPL allreduce path when appropriate and do not claim IFS runtime validation without the actual environment.

## Evidence and implementation links

- Phase 1 source survey: [survey report](../../../docs/mpi_module_refactoring_survey.md)
- Maintainer-approved implementation contract: [specification](../../../docs/mpi_module_refactoring_spec.md)
- Implementation and focused standalone validation are recorded in [VR-0338](../validation_runs/VR-0338.md). The maintainer-led branch policy in root `AGENTS.md` supersedes the earlier registration prerequisite for this refactoring period.

## Supersedes / superseded by

None.
