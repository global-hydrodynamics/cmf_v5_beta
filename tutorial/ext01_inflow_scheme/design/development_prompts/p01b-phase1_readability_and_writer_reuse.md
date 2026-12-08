# p01b — Phase 1 Readability and Writer Reuse Follow-up

## Workflow Summary

- **Inputs:** Phase 1 implementation and L1 evidence in DT-0265/VR-0313; the maintained inflow Shells, `param_inflow_set_map.py`, the shared Map NetCDF writer, its variable registry, and Tutorial Design.
- **Tasks:** Clarify the scientific purpose of the two Shell workflows; delegate `nextxy_inflow.nc` creation to the shared writer while preserving product metadata; separate CSV parsing from Map consistency checks; align Tutorial Design status with the implemented work.
- **Outputs:** Readable `s01`/`s02` comments, shared-writer overlay creation, focused validation, and current implementation/work/validation records.

## Agent Workflow

1. Read repository and component instructions, Phase 1 design, DT-0265, VR-0313, and the current implementation. Preserve the confirmed science, CLI, output name, point semantics, mask modes, and Map-product values.
2. Explain in `s01` how coordinates are mapped to current network cells, what cell/outlet/drainage evidence users inspect, and that the example Shell reports information but does not create `inflow_points.csv`. Explain in `s02` which upstream cells are cut, why point cells remain active, the two mask modes, and how the local overlay is combined with unchanged Base Map products.
3. Check whether the registered `nextx`, `nexty`, and `upst_mask` product can be emitted with the shared Map writer. Keep Inflow-only provenance and mask semantics in per-call metadata; do not hard-code them into generic writer behavior. Preserve the previous product’s scientific values and necessary metadata.
4. Keep `read_points()` responsible for CSV schema and type parsing. Keep point/map IDs, index range, duplicate cell, invalid cell, group, and network consistency checks in `build_overlay()`; retain the existing rejection behavior without repeating checks.
5. Update only the stale implemented/planned status in Tutorial Design. Do not claim the complete inflow Tutorial, model runtime, or science has been validated.
6. Run focused unit tests, both representative Tutorial Shells on the current Mekong sample, shell/Python syntax checks, and compare the regenerated NetCDF against the saved pre-change product. Do not run Fortran builds or simulations.
7. Record the change, survey findings, exact validation, knowledge-gap review, and limitations in the Tutorial/research records.

## Task metadata

- **Task:** DT-0266
- **Branch:** `feature/package-builder`
- **Starting commit:** `516293442994c6b9dd5cdd03c7fbaf9bf0570d92`
- **Prior Phase 1:** DT-0265; VR-0313
- **Follow-up validation:** VR-0314
- **Scope:** L1 readability and implementation reuse. No scientific specification, public interface, Base Map, or runtime/model behavior change.
