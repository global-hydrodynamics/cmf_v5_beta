# ADR-0018: Reservoir refactoring Phase 0 approved scope

- **Event ID:** `EV-1100`
- **Task ID:** `DT-0300`
- **Title:** Reservoir refactoring Phase 0 approved scope
- **Status:** accepted
- **Rationale:** Keep GRSAD and ReGeom in their original formats under the single global map/data/reservoir directory, excluded from Git; track documentation and package metadata; include both in Package Additional Data only after exact edition/license clearance. Keep map-dependent outputs map-local, use header-first dam_params.csv without a count line, preserve inherited scientific algorithms, use standard daily outflw for long-record estimation, and keep reservoir-only outputs distinct from grid products. These are scope decisions, not evidence that implementation or runtime validation is complete.

Keep GRSAD and ReGeom in their original formats under the single global map/data/reservoir directory, excluded from Git; track documentation and package metadata; include both in Package Additional Data only after exact edition/license clearance. Keep map-dependent outputs map-local, use header-first dam_params.csv without a count line, preserve inherited scientific algorithms, use standard daily outflw for long-record estimation, and keep reservoir-only outputs distinct from grid products. These are scope decisions, not evidence that implementation or runtime validation is complete.
