# Reservoir Operation Scheme — Authoritative Design Specification

**Project:** CaMa-Flood v5 β04 reservoir operation refactoring
**Maintained branch:** `feature/package-builder`
**Current phase:** Phase 3 — reservoir parameter estimation complete; Phase 4 model-reader integration is next
**Previous phases:** Phases 0–3 are complete; model operation integration and later diagnostics remain separate gates.

## 1. Purpose and scope

The project makes reservoir parameter preparation, model interfaces, diagnostics, temporal behavior, and reproducible workflows maintainable in v5 while preserving the existing reservoir operation algorithms. This document is the current approved design specification. Historical findings and implementation evidence remain in the linked Phase 0/1 reports and research records.

The phases are gated. Completion of a design decision does not imply implementation or runtime validation. Scientific algorithm changes require separate maintainer approval.

## 2. Approved design decisions

### Data organization and provenance

- Store shared global GRSAD and ReGeom source data once under `map/data/reservoir/`, in their original formats, independently of maps and resolution. Keep the explanatory README and package metadata under Git; keep the large source trees Git-ignored.
- Package Additional Data selects GRSAD time-series source files plus its original README and selects ReGeom source curves/metadata. GRSAD redistribution for the locally supplied edition is maintainer-approved under CC0; ReGeom requires CC BY 4.0 attribution. The supplied local GRSAD edition has not been independently matched to a published edition. Do not modify the external data store without a separately assigned task.
- Keep map-specific allocations and derived `dam_params.csv` with their map. The shared allocation workflow is `map/tools/script_reservoir/s01-allocate_dams.sh`. The Mekong extension remains separate at `map/mekong_15min/data/GRanD_alloc+Mekong.csv`; it is not merged with the allocator-compatible global input.

### Scientific behavior to preserve

- Preserve the current Hanazaki et al. (2022) and Yamazaki–Funato operation branches and the existing v4 parameter-estimation formulas, thresholds, and fallbacks during the interface refactor. These are compatibility requirements, not a claim of universal scientific calibration.
- Reservoir operation is disabled in the naturalized-flow simulation used to estimate discharge statistics. Use ordinary daily gridded `outflw`, not a custom reservoir-site-only model output.
- Use standard v5 NetCDF map, forcing, output, and Restart interfaces. Annual output products remain in a tutorial-owned directory and are not written into shared inputs or maps.

### Parameter and allocation interfaces

- The target reservoir parameter interface is header-first `dam_params.csv`; do not retain the legacy leading record-count line. Use stable GRanD IDs, explicit units, and one-based map `IX/IY`. Internal sequence indices are runtime-derived and are not persistent identifiers.
- Preserve the existing estimator formulas, data filters, and missing-value behavior until reviewed scientifically. For competing reservoirs in one model cell, select in this order: greatest total storage, greatest flood storage, then downstream position when established by the river network. If connectivity cannot determine tributary ordering, report ambiguity rather than infer from drainage area.

### Temporal operation and MPI

- Continuous Year-by-Year reservoir activation is approved for Phase 6. Implement a dedicated annual activation routine and keep initialization, annual activation, and ordinary operation as distinct responsibilities. Continuous transitions must preserve storage and water balance; implementation and boundary/Restart validation remain pending.
- Retain rank-local reservoir operation and current map ownership, standard map output, and Restart. The maintainer confirms that cells within a river basin belong to one MPI region. Do not add reservoir-specific MPI communication without evidence of cross-region dependencies. Reservoir-specific CSV/NetCDF output need not support MPI in this project. Focused runtime confirmation of these assumptions remains required.

### Diagnostic contract

- Storage is a state snapshot at the established model output time. Inflow and outflow diagnostics are interval means.
- Preserve the existing `daminf` meaning as operation-scheme inflow. It is distinct from the physical water-balance inflow assembled from river, floodplain, and runoff components. If both are needed, give them separate names and definitions.
- Reservoir-only output uses stable reservoir IDs and a reservoir dimension, not map-grid coordinates. CSV offers COMBINED (all variables with dam-variable columns) and SEPARATE (one file per variable with reservoirs as columns) layouts with identical values and order. NetCDF uses a shared reservoir × time structure. Keep static reservoir metadata separate from time-varying values. Exact filenames, option names, and segmentation limits are fixed with the Phase 5 implementation.

## 3. Long-term naturalized simulation contract

The selected forcing is the repository-tracked `inp/repo-mek_1deg/` sample: annual NetCDF files `runoff1979.nc` through `runoff2010.nc`, 32 years and 11,688 daily records. The grid is 20 × 30 over 90–110°E and 5–35°N. The float32 `runoff(time, latitude, longitude)` variable is in `mm day-1`, uses `-999` for missing values, and has daily CF time bounds with a `proleptic_gregorian` calendar. Use the matching Mekong `inpmat_repo-mek_1deg.nc` and `diminfo_repo-mek_1deg.nml`. The annual NetCDF input interface is `LINPCDF=.TRUE.`, `CROFFREQ="YEAR"`, `CROFPRE="runoff"`, `CROFSUF=".nc"`, with runoff and time variables named `runoff` and `time`.

The matching model map is `map/mekong_15min/`, with 80 × 120 cells at 15 arc-minutes (0.25°).

Use 1979–1980 for spin-up and retain 1981–2010 as the 30-year interval for subsequent discharge-statistics work. The complete naturalized simulation has been run, with all 32 annual outputs and Restart handoffs checked. This confirms execution and product integrity, not hydrological accuracy or estimator/return-period validity. A separate 2000–2001 run remains a focused forcing/mapping interface check.

Run non-MPI with OpenMP, `LDAMOUT=.FALSE.`, standard daily NetCDF `outflw`, and standard annual NetCDF Restarts. Annual runs must be continuous, use the prior year’s final Restart, respect leap years, and emit one correctly dated daily output file per year. Keep annual namelists and logs. The generated full-period products and annual work logs remain in the ignored Tutorial output directory.

The execution workflow distinguishes a fresh run from resume, protects existing results, rejects missing/incomplete outputs or Restarts, and retains completed years after interruption. Do not add a general scheduler or checkpoint framework.

## 4. Phased implementation and evidence

| Phase | Scope and approved outcome | Status/evidence gate |
| --- | --- | --- |
| 0 — Survey and design | Inspect legacy science, local source data, v5 interfaces, package policy, and candidate inputs. | Complete; historical survey and Work Report linked below. |
| 1 — Data and preprocessing organization | Centralize shared reservoir sources, register package selections, remove only byte-identical GRSAD duplicates, and separate the allocation workflow. | Complete; DT-0301/VR-0347. The external store was not synchronized. |
| 2 — Naturalized discharge simulation | Confirm forcing coverage and matrix compatibility; choose spin-up and estimation dates; run annual daily `outflw` with NetCDF Restarts. | Workflow and safe resume implemented; full 1979–2010 annual NetCDF `outflw`/Restart series generated and validated. The 1981–2010 statistical input contains 10,957 daily records. No hydrological or estimator validation is claimed. See the [Phase 2 Work Report](reservoir_operation_phase2_work_report.md). |
| 3 — Parameter-estimation refactor | Port v4 estimation steps, preserve current calculations, create header-first `dam_params.csv`, apply the approved tie-break. | Complete; all 30 Mekong estimation years processed. Controlled legacy comparison reproduced annual peaks, storage estimates and selected IDs; modest Qn/Qf differences reflect float32 legacy intermediates. See the [Phase 3 Work Report](reservoir_operation_phase3_work_report.md). |
| 4 — Model parameter interface | Read named CSV columns; validate units, ranges, missing data, IDs, and one-based indices; preserve both operation schemes. | Future; focused parser and representative serial/OpenMP runtime checks. |
| 5 — Reservoir diagnostics | Add reservoir-specific CSV/NetCDF output under the approved contract. | Future; verify dimensions, timestamps, units, values, and layouts. |
| 6 — Annual activation and bounded parallel support | Implement approved continuous year activation and verify Restart/storage; retain rank-local MPI. | Future; test year boundaries, conservation, Restart, and representative ownership. |
| 7 — Mekong Extension Tutorial | Document allocation, simulation, estimation, operation, outputs, Restart, and limits. | Future; validate the documented user workflow after preceding phases. |
| 8 — Integration and package | Integrate completed phases and prepare source datasets through the separate Additional Data store. | Future; L2 integration and L3 distribution checks are separate gates. |

## 5. Open technical details

- The Phase 3 Q100 estimate extrapolates a 30-year record to 100 years. Compatibility with the legacy estimator does not establish the statistical reliability of this return period or hydrological validity.
- The v4 executable's Qf fallback (`2*Qn`) differs from the Reservoir Operation manual (`1.1*Qn`). Phase 3 follows the executable for compatibility; the scientific specification remains open in [KG-0049](../research/records/knowledge_gaps/KG-0049.md).
- The Phase 3 header-first `dam_params.csv` is a future Phase 4 interface contract; the current Fortran reader still expects the legacy count-prefixed positional format. Do not pass the Phase 3 file to the existing model reader.
- The Phase 3 same-cell screen resolved all Mekong candidates by total capacity and then flood storage. Exact ties remaining after those criteria are reported as ambiguous; no order is inferred from drainage area.
- The local GRSAD README’s record/date description differs from the retained local inventory; the exact local edition remains unmatched. Preserve this provenance limitation even though redistribution approval is recorded.
- GRSAD cloud-fraction scale and the treatment of single-point ReGeom curves require explicit downstream handling if those fields affect estimation.
- Final reservoir-output option names, filenames, and CSV segmentation limits are implementation details for Phase 5.
- Year activation, Restart storage conservation across construction dates, and MPI ownership remain unverified until their respective implementation phases.

## References

- [Phase 0 survey](reservoir_operation_phase0_survey.md) and [Phase 0 Work Report](reservoir_operation_phase0_work_report.md)
- [Phase 1 Work Report](reservoir_operation_phase1_work_report.md)
- [Phase 2 Work Report](reservoir_operation_phase2_work_report.md)
- [Phase 3 survey](reservoir_operation_phase3_survey.md) and [Phase 3 Work Report](reservoir_operation_phase3_work_report.md)
- [Phase 1 design decisions, ADR-0019](../research/records/decisions/ADR-0019-reservoir-phase-1-decisions.md)
- [Phase 1 data contract](../map/data/reservoir/README.md)
- [Package Additional Data policy](../package/PACKAGE_DATA_README.md)
- [Phase 0 task DT-0300](../research/records/DT-0300.md), [Phase 1 task DT-0301](../research/records/DT-0301.md), and [Phase 1 validation VR-0347](../research/records/validation_runs/VR-0347.md), [Phase 2 task DT-0302](../research/records/DT-0302.md) and historical [VR-0348](../research/records/validation_runs/VR-0348.md); [forcing correction DT-0303](../research/records/DT-0303.md) and [VR-0349](../research/records/validation_runs/VR-0349.md)
