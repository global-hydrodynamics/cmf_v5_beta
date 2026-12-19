# Reservoir Operation Scheme — Authoritative Design Specification

**Project:** CaMa-Flood v5 β04 reservoir operation refactoring
**Maintained branch:** `feature/package-builder`
**Current phase:** Phases 0–6 implementation and focused integration are complete; Phase 7 is future work.
**Previous phases:** Phases 0–6 and the focused Phase 3 follow-up are complete; Phase 6 evidence and limits are recorded below.

## 1. Purpose and scope

The project makes reservoir parameter preparation, model interfaces, diagnostics, temporal behavior, and reproducible workflows maintainable in v5 while preserving the existing reservoir operation algorithms. This document is the current approved design specification. Historical findings and implementation evidence remain in the linked Phase 0/1 reports and research records.

The phases are gated. Completion of a design decision does not imply implementation or runtime validation. Scientific algorithm changes require separate maintainer approval.

## 2. Approved design decisions

### Data organization and provenance

- Store shared global GRSAD and ReGeom source data once under `map/data/reservoir/`, in their original formats, independently of maps and resolution. Keep the explanatory README and package metadata under Git; keep the large source trees Git-ignored.
- Package Additional Data selects GRSAD time-series source files plus its original README and selects ReGeom source curves/metadata. GRSAD redistribution for the locally supplied edition is maintainer-approved under CC0; ReGeom requires CC BY 4.0 attribution. The supplied local GRSAD edition has not been independently matched to a published edition. Do not modify the external data store without a separately assigned task.
- Keep map-specific allocations and derived `dam_params.csv` with their map. The shared allocation workflow is `map/tools/script_reservoir/s01-allocate_dams.sh`. The Mekong extension remains separate at `map/mekong_15min/data/GRanD_alloc+Mekong.csv`; it is not merged with the allocator-compatible global input.

### Standard source-data representation

The local GRSAD and ReGeom editions are preserved in separate `GRSAD.tar.gz`
and `ReGeom.tar.gz` source archives. CaMa-Flood users and the reservoir
parameter-estimation workflow use `GRSAD.nc` and `ReGeom.nc` directly. The
archives and NetCDF products are four independently selectable Package
Additional Data files at `map/data/reservoir/`; extracted source directories
are not distributed. Their external store is synchronized separately and is
not modified by the Git-managed workflow. The conversion entry point is
`map/data/reservoir/s01-convert_to_netcdf.sh`; it reads archive members
directly and is independent of map resolution and scientific estimation.

`GRSAD.nc` has `reservoir` and `time` dimensions, stable `grand_id`, the 418
monthly source date labels, and five Float64 source fields. Blank numeric
observations are NetCDF missing values; zero is retained. The CF time coordinate
does not assert time bounds or monthly averaging semantics. The source
`cloud_pct` values are preserved (observed local range 0–1) without conversion;
their precise meaning remains unresolved. `ReGeom.nc` has `reservoir` and
`curve_point` dimensions, stable `grand_id`, source-row `npoints`, Float64
depth/area/storage curves, and all 21 dataset-wide metadata fields. Original
curve row order and repeated areas are preserved. Source missing values within
`npoints` remain distinguishable from padding after `npoints`. Per-curve name,
mean depth, and dam-height header values are retained; `DAM_H_m` in the
dataset-wide table remains a separate field. Variable metadata is defined in
[`variable_table/reservoir_source_variables.csv`](../variable_table/reservoir_source_variables.csv).

The estimator reads these NetCDF products as its standard inputs and does not
trigger conversion automatically. Conversion changes representation only;
the GRSAD filtering, ReGeom repeated-area regularization, interpolation,
scaling, fallbacks, and final parameter schema remain unchanged.

### Scientific behavior to preserve

- Preserve the current Hanazaki et al. (2022) and Yamazaki–Funato operation branches and the existing v4 parameter-estimation formulas, thresholds, and fallbacks during the interface refactor. These are compatibility requirements, not a claim of universal scientific calibration.
- Reservoir operation is disabled in the naturalized-flow simulation used to estimate discharge statistics. Use ordinary daily gridded `outflw`, not a custom reservoir-site-only model output.
- Use standard v5 NetCDF map, forcing, output, and Restart interfaces. Annual output products remain in a tutorial-owned directory and are not written into shared inputs or maps.

### Runtime module organization

The optional model-side reservoir operation extension is implemented in
[`src_main/cmf_ext_damout_mod.F90`](../src_main/cmf_ext_damout_mod.F90)
(`CMF_EXT_DAMOUT_MOD`). Its six public procedures expose namelist reading,
initialization, annual activation, operation calculation, water-balance
accounting, and configured diagnostics. CSV/map preparation and CSV/NetCDF
diagnostic helpers are private `DAMOUT_UTIL_*` procedures grouped after that
principal workflow. This organization documents the existing interfaces; it
does not change the approved science or runtime contract.

### Parameter and allocation interfaces

- The target reservoir parameter interface is header-first `dam_params.csv`; do not retain the legacy leading record-count line. Use stable GRanD IDs, explicit units, and one-based map `IX/IY`. Internal sequence indices are runtime-derived and are not persistent identifiers.
- Preserve the GRSAD filters, percentile, Qf branches, and 37% storage fallback. For competing reservoirs in one model cell, select in this order: greatest total storage, greatest flood storage, then greatest valid `area_Input` from the allocation table. The maintainer accepts input drainage area as a practical proxy for downstream position within a cell. It does not prove strict upstream/downstream connectivity for reservoirs on different tributaries; missing/invalid values or remaining ties are reported as ambiguous. `area_CaMa` remains the final `UpArea_km2` value.
- For the GRSAD/ReGeom estimate, retain the original observed percentile area, scale it to the ReGeom maximum area, interpolate once, scale the interpolated storage once from the ReGeom maximum storage to GRanD total capacity, and derive flood storage as total minus conservation storage. Repeated ReGeom area values are regularized in memory only: original rows, depths, storage values, and order are preserved; only duplicate area coordinates receive a small strictly increasing offset bounded by neighboring distinct areas. The source area precision is 0.01 km²; the default offset span is one-millionth of the smaller of that precision and adjacent spacing. This is numerical regularization, not evidence that a repeated-area storage value is uniquely observed.
- Retain the v4 executable's `Qf=2*Qn` fallback when `0.4*Q100` remains below `Qn`. v4 PR #105 changed the former `1.1*Qn` value because it could fall below the scheme's effective normal-flow threshold and invert the storage–outflow relationship. This records the historical rationale; it is not a claim of universal operation-scheme validity.

### Temporal operation and MPI

- Continuous Year-by-Year reservoir activation uses the `ConstructionYear` field and occurs at January 1 boundaries without requiring a model restart at each boundary, provided another integration step remains. Not-yet-active dams retain ordinary river behavior; activation initializes the reservoir accounting ledger from the water already present in the river and floodplain cell and leaves those hydraulic storage arrays unchanged. The terminal boundary is left for a subsequent Restart segment to reconstruct. Cold-start `LiVnorm` remains a separate external initialization adjustment and is not counted as physical inflow.
- Reservoir operation remains rank-local under the existing MPI ownership map. Reservoirs outside a rank's region are skipped; active reservoir cells are assigned to one owning rank. Standard gridded output and Restart remain supported in MPI. Dedicated reservoir CSV/NetCDF diagnostics are serial-only and fail fast if requested in MPI.

### Diagnostic contract

- Storage is a state snapshot at the established model output time. Inflow and outflow diagnostics are interval means. The reservoir `damsto` account follows the cell's reservoir-operation storage ledger and must not be added to the gridded `storge`, which already represents river/floodplain water at that cell.
- Preserve the existing `daminf` meaning as operation-scheme inflow. It is distinct from the physical water-balance inflow assembled from river, floodplain, and runoff components. If both are needed, give them separate names and definitions.
- Reservoir-only output uses stable reservoir IDs and a reservoir dimension, not map-grid coordinates. CSV offers COMBINED (all variables with dam-variable columns) and SEPARATE (one file per variable with reservoirs as columns) layouts with identical values and order. NetCDF uses a shared reservoir × time structure. Keep static reservoir metadata separate from time-varying values. Exact filenames, option names, and segmentation limits are fixed with the Phase 5 implementation.

## 3. Long-term naturalized simulation contract

The selected forcing is the repository-tracked `inp/repo-mek_1deg/` sample: annual NetCDF files `runoff1979.nc` through `runoff2010.nc`, 32 years and 11,688 daily records. The grid is 20 × 30 over 90–110°E and 5–35°N. The float32 `runoff(time, latitude, longitude)` variable is in `mm day-1`, uses `-999` for missing values, and has daily CF time bounds with a `proleptic_gregorian` calendar. Use the matching Mekong `inpmat_repo-mek_1deg.nc` and `diminfo_repo-mek_1deg.nml`. The annual NetCDF input interface is `LINPCDF=.TRUE.`, `CROFFREQ="YEAR"`, `CROFPRE="runoff"`, `CROFSUF=".nc"`, with runoff and time variables named `runoff` and `time`.

The matching model map is `map/mekong_15min/`, with 80 × 120 cells at 15 arc-minutes (0.25°).

Use 1979–1980 for spin-up and retain 1981–2010 as the 30-year interval for subsequent discharge-statistics work. The complete naturalized simulation has been run, with all 32 annual outputs and Restart handoffs checked. This confirms execution and product integrity, not hydrological accuracy or estimator/return-period validity. A separate 2000–2001 run remains a focused forcing/mapping interface check.

Run non-MPI with OpenMP, `LDAMOUT=.FALSE.`, standard daily NetCDF `outflw`, and standard annual NetCDF Restarts. Annual runs must be continuous, use the prior year’s final Restart, respect leap years, and emit one correctly dated daily output file per year. Keep annual namelists and logs. The generated full-period products and annual work logs remain in the ignored Tutorial output directory.

The Tutorial Shell workflow is a simple sequential annual run. It passes each
year's final Restart to the following year and refuses to use an existing run
directory, preserving earlier and partial results. It does not provide
automatic resume, recovery, run manifests, or completion markers. To rerun or
change an experiment, select a new Tutorial-owned output directory. Keep the
Namelist and model's own failure reporting visible; do not add a general
scheduler or checkpoint framework.

## 4. Phased implementation and evidence

| Phase | Scope and approved outcome | Status/evidence gate |
| --- | --- | --- |
| 0 — Survey and design | Inspect legacy science, local source data, v5 interfaces, package policy, and candidate inputs. | Complete; historical survey and Work Report linked below. |
| 1 — Data and preprocessing organization | Centralize shared reservoir sources, register package selections, remove only byte-identical GRSAD duplicates, and separate the allocation workflow. | Complete; DT-0301/VR-0347. The external store was not synchronized. |
| 2 — Naturalized discharge simulation | Confirm forcing coverage and matrix compatibility; choose spin-up and estimation dates; run annual daily `outflw` with NetCDF Restarts. | Simple sequential annual workflow implemented; the full 1979–2010 annual NetCDF `outflw`/Restart series was previously generated and validated. The 1981–2010 statistical input contains 10,957 daily records. The current wrapper refuses an existing output root and has no automatic resume/recovery. No hydrological or estimator validation is claimed. See the [Phase 2 Work Report](reservoir_operation_phase2_work_report.md). |
| 3 — Parameter-estimation refactor | Port v4 estimation steps, preserve current calculations, create header-first `dam_params.csv`, apply the approved tie-break. | Complete with focused follow-up corrections and scientific-readability documentation; all 30 Mekong estimation years processed and corrected storage/selection outputs regenerated. The five Python estimation modules now explain their current inputs, methods, assumptions, and limitations. A repeat of the parameter pipeline matched the saved pre-change products exactly in scientific values and data contracts. See the [Phase 3 Work Report](reservoir_operation_phase3_work_report.md), [follow-up Work Report](reservoir_operation_phase3_followup_work_report.md), and [code-quality Work Report](reservoir_parameter_estimation_code_quality_work_report.md). |
| 4 — Model parameter interface | Read named CSV columns; validate units, ranges, missing data, IDs, and one-based indices; preserve both operation schemes. | Complete for the serial Mekong fixed-reservoir workflow: all 234 rows parse, 231 rows have a downstream river link and are operable, both schemes and the disabled path ran. See the [Phase 4 Work Report](reservoir_operation_phase4_work_report.md). |
| 5 — Reservoir diagnostics | Add reservoir-specific CSV/NetCDF output under the approved contract. | Complete: COMBINED/SEPARATE CSV and NetCDF agreed for 234 reservoirs × 366 daily records, with six-hour bounds checked; disabling dedicated files left ordinary gridded output available. See the [Phase 5 Work Report](reservoir_operation_phase5_work_report.md). |
| 6 — Annual activation and bounded parallel support | Implement approved continuous year activation and verify Restart/storage; retain rank-local MPI. | Complete for focused Mekong evidence: 2000–2010 annual Restart workflow; 2000–2002 continuous and split outputs matched; storage-balance residuals were within Float32 diagnostic precision; four-rank ownership and Restart continuation passed. See the [Phase 6 Work Report](reservoir_operation_phase6_work_report.md). |
| 7 — Mekong Extension Tutorial | Document allocation, simulation, estimation, operation, outputs, Restart, and limits. | Future; validate the documented user workflow after preceding phases. |
| 8 — Integration and package | Integrate completed phases and synchronize the registered reservoir archives and NetCDF products through the separate Additional Data store. | Conversion and catalog integration complete; external-store synchronization, L2 integration, and L3 distribution checks remain future gates. |

## 5. Open technical details

- The Phase 3 Q100 estimate extrapolates a 30-year record to 100 years. Compatibility with the legacy estimator does not establish the statistical reliability of this return period or hydrological validity.
- Annual discharge peaks follow the legacy strict local-maximum rule (56-day order), selecting the highest identified local peak and using the annual maximum only when no local peak is found. A flat peak is not strict; the selected value can therefore differ from the absolute annual maximum. The reader counts finite values but does not independently check the expected number of calendar-day records. The maintained Mekong source files were complete in the focused pipeline reproduction.
- GRSAD observations occurring more than 12 times are excluded by a retained legacy rule whose historical scientific rationale is not documented. The Selection Report retains the source storage-estimate fields; for fallback cases it records the fallback method/reason, while the effective 37%-of-total flood capacity is written to `dam_params.csv`. This reporting distinction was documented without changing the report contract.
- The regularization resolves an interpolation-coordinate ambiguity numerically but cannot make repeated-area storage uniquely observable. No current Mekong GRSAD percentile target exactly coincided with a repeated source area; targets near such groups remain dependent on this explicit regularization convention.
- The Phase 3 header-first `dam_params.csv` is now the maintained model parameter input. The reader resolves named columns, supports reordering and quoted names, and rejects duplicate IDs and invalid values. Three Mekong records are excluded from operation because their allocated terminal cells have no downstream river link; this matches the previous operability rule.
- The Phase 3 follow-up selection screen applies total storage, flood storage, then valid `area_Input`. The Mekong sample selected the same 234 IDs; the third criterion remains covered by controlled cases because the actual sample's same-cell candidates were already resolved by total storage.
- The local GRSAD README’s record/date description differs from the retained local inventory; the exact local edition remains unmatched. Preserve this provenance limitation even though redistribution approval is recorded.
- GRSAD cloud-fraction scale remains uncertain. Single-row or otherwise invalid ReGeom curves are explicitly unavailable estimates and use the existing 37%-of-total fallback in final assembly.
- The dedicated reservoir diagnostics use `LDAMCSV`, `LDAMCDF`, `CDAMOUTDIR`, and `CDAMCSV_LAYOUT` in `&NDAMOUT`. The files are `reservoir_info.csv`, `reservoir.nc`, and either `reservoir_combined.csv` or the five `reservoir_<variable>.csv` files. Combined CSV is limited to 16,384 columns (one time column plus five values per reservoir); use Separate beyond that limit. Dedicated diagnostics reject MPI runs to avoid conflicting writers; ordinary gridded output and Restart remain supported.
- Restart segments must use the same reservoir parameter content and operation settings. The current Tutorial wrapper performs one sequential run and does not resume interrupted runs; separate Restart segments must be configured consistently by the user.
- Year activation and Restart consistency were checked on the representative Mekong case; this does not establish hydrological validity of either operation scheme. The storage ledger reconciliation at activation records a difference between prior ledger state and current hydraulic cell storage; it does not add or remove water from the hydraulic model state. Float32 diagnostic output limits the precision of calculated storage-balance residuals. See the Phase 6 Work Report for scope and limitations.

## References

- [Phase 0 survey](reservoir_operation_phase0_survey.md) and [Phase 0 Work Report](reservoir_operation_phase0_work_report.md)
- [Phase 1 Work Report](reservoir_operation_phase1_work_report.md)
- [Phase 2 Work Report](reservoir_operation_phase2_work_report.md)
- [Phase 3 survey](reservoir_operation_phase3_survey.md) and [Phase 3 Work Report](reservoir_operation_phase3_work_report.md)
- [Phase 4 Work Report](reservoir_operation_phase4_work_report.md)
- [Phase 1 design decisions, ADR-0019](../research/records/decisions/ADR-0019-reservoir-phase-1-decisions.md)
- [Phase 1 data contract](../map/data/reservoir/README.md)
- [Phase 3 follow-up task DT-0306](../research/records/DT-0306.md), [decision ADR-0020](../research/records/decisions/ADR-0020-reservoir-phase-3-follow-up-scientific-and-numerical-corrections.md), and [validation VR-0352](../research/records/validation_runs/VR-0352.md)
- [Parameter-estimation code-quality Work Report](reservoir_parameter_estimation_code_quality_work_report.md) and its focused validation record (VR-0358 in [the validation index](../research/validation_runs.csv))
- [Package Additional Data policy](../package/PACKAGE_DATA_README.md)
- [Phase 0 task DT-0300](../research/records/DT-0300.md), [Phase 1 task DT-0301](../research/records/DT-0301.md), and [Phase 1 validation VR-0347](../research/records/validation_runs/VR-0347.md), [Phase 2 task DT-0302](../research/records/DT-0302.md) and historical [VR-0348](../research/records/validation_runs/VR-0348.md); [forcing correction DT-0303](../research/records/DT-0303.md) and [VR-0349](../research/records/validation_runs/VR-0349.md)
