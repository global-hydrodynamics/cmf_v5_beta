# Reservoir Operation Refactoring — Phase 0 Work Report

**Date:** 2026-12-18
**Branch:** `feature/package-builder`
**Level:** L0 — survey/design only

## Objective and work performed

Inspected the current v5 reservoir model interface, preserved v4 preparation workflow, actual local GRSAD/ReGeom files, relevant Map/package tracking rules, and available Mekong inputs. Recorded source-level behavior, data formats, ID coverage, design decisions, blockers, and an implementation sequence.

The actual local datasets were available at `map/data/reservoir/`: GRSAD (~562 MB) and ReGeom (~63 MB). Both were inspected read-only. No files were converted, moved, overwritten, deleted, downloaded, or staged. Their existing formats and directory placement are retained. `/map/data/*` already excludes them from Git; `git ls-files` showed no reservoir dataset files. The external Package Additional Data store and `package/package_data.csv` were not modified as part of the survey.

## Main findings

- v5 already contains both reservoir operation schemes, storage Restart state, and gridded `damsto`/`daminf`; the main modernization needs are parameter preparation/interface and reservoir-specific outputs.
- The v4 workflow derives annual discharge statistics, a Gumbel Q100, normal/flood storage from GRSAD/ReGeom/GRanD, and Qn/Qf parameters. These algorithms, thresholds, fallbacks, and cell-selection rules should be preserved during a format/workflow refactor.
- Local ReGeom is identifiable as ReGeomData_WOW_V1 / v1.0.0 (6,824 curves; CC BY 4.0 attribution required). The local GRSAD is a v2-named archive with 7,246 series, while its README claims 6,817 records and disagrees with observed date representation. The maintainer-provided v3 license statement does not establish the exact local v2 provenance or redistribution terms. Resolve this before package selection.
- Both dataset directories are ignored by Git. The plan retains raw data outside Git and proposes separate directory-level package-catalog entries once licenses are clear.
- Source review found Year-by-Year construction status initialized at run start and no observed continuous-run year transition; MPI ownership, cascade communication, and reservoir-output gathering are also unverified. These are explicit later gates, not runtime findings.
- Standard `daminf` is an interval mean; the legacy TXT reports instantaneous flows. Operation inflow and full water-budget inflow are distinct quantities and must be named/documented separately.

## Documents and research records

- `docs/reservoir_operation_phase0_survey.md` — detailed evidence and local dataset inventory.
- `docs/reservoir_operation_scheme_design.md` — authoritative design boundary and phased implementation plan.
- `docs/reservoir_operation_phase0_work_report.md` — this report.
- `docs/dev_status.md` — records Phase 0 as a design milestone, not an implemented feature.
- `docs/map_params_migration_plan.md` — historical statement about dam estimation has been clarified as superseded by the dedicated reservoir plan.
- `research/` — Phase 0 task, accepted maintainer decisions, survey validation, and open gaps for exact GRSAD provenance/license, continuous Year-by-Year behavior, and MPI behavior.

## Validation and limits

Read-only inventory/source inspection, Git-ignore/catalog checks, link/path review, `git diff --check`, and `research/validate_records.py` were used. The research archive validator passed at survey start; it reported 12 acknowledged legacy validation references. No runtime tests, build, simulation, estimator execution, complete `tmp/` duplicate comparison, or data modification was performed. The findings do not establish scientific adequacy of the inherited estimator or functional v5 reservoir operation.

## Next step

Maintainer review of the Phase 0 design, especially the exact local GRSAD source/license and the Year-by-Year/MPI contracts. Phase 1 can begin after the data provenance/distribution gate is resolved.
