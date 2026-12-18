# Reservoir Operation Scheme Refactoring — Phase 0 Design

**Development baseline:** CaMa-Flood v5 β04 (`feature/package-builder`)
**Phase:** 0 — Survey and design
**Status:** Survey complete; implementation decisions and validation remain phase-gated.
**Scope:** Modernize data preparation, parameter interfaces, diagnostics, and reproducible workflows while retaining the existing reservoir operation science.

## 1. Purpose and design boundary

CaMa-Flood v5 already contains the reservoir operation schemes, parameter reading, standard `damsto`/`daminf` diagnostics, and Restart storage. This work is a controlled refactoring around that implementation, not a replacement of the scientific algorithms. Phase 0 inspected the actual local v4 GRSAD/ReGeom data, current v5 source, preserved v4 preparation scripts, package policy, and representative runoff/map availability. It did not modify code or datasets, build the model, run a simulation, or execute parameter estimation.

The principal objectives are to make parameter preparation reproducible from standard v5 outputs; use a documented, header-first CSV contract; separate map-local allocated/estimated products from global source datasets; expose reservoir diagnostics in standard output formats; and make the supported temporal, restart, and execution limits explicit.

## 2. Maintainer-approved decisions

The following are approved scope decisions and are not proposals:

1. Shared source datasets reside once under `map/data/reservoir/`, independently of model map and resolution. Retain their original formats. Documentation and distribution metadata stay Git-managed; the GRSAD/ReGeom dataset files stay excluded from Git.
2. Package Additional Data should include both GRSAD and ReGeom after the exact local editions, provenance, and applicable redistribution permissions have been confirmed. Package selection is directory-level; individual raw files do not need catalog rows. Do not modify the external Package Additional Data store during this Phase 0 task.
3. Keep map-dependent allocations and derived `dam_params.csv` with the map. Consolidate the reusable estimation workflow in `map/tools/script_reservoir/`; move the existing `map/tools/script_params/t02-alloc_dams.sh` entry point there in the implementation phase, keeping its allocation role distinct from parameter estimation.
4. The standard parameter file is header-first `dam_params.csv`, with no leading record-count line. Legacy parameter-file compatibility is not required for this migration. Keep physical fields and units explicit; distinguish GRanD ID, one-based grid IX/IY, and runtime-only internal sequence indices.
5. Preserve the existing algorithmic choices, thresholds, fallback values, and dam-per-cell selection behavior while refactoring. Any scientific change requires a separate maintainer decision.
6. Naturalized discharge statistics use ordinary daily `outflw` output over a long record (target at least about 30 complete years); do not create custom dam-only simulation output for estimation.
7. The output direction is CSV and NetCDF. Storage is a state snapshot; inflow and outflow diagnostics represent interval means. Reservoir-only arrays use reservoir identity/dimension semantics and must remain distinct from gridded map variables. Restart continues to preserve storage.
8. A Mekong-based Tutorial is the representative learner workflow. Current candidate forcing exists for 1979–2010; the eventual estimation period and spin-up must be fixed in the phase-specific design before running.
9. Preserve both Hanazaki et al. (2022) and Yamazaki–Funato operation branches. Year-by-Year activation and MPI support need explicit bounded decisions and evidence; do not assume they work from source inspection alone.

## 3. Local source-data survey

### 3.1 GRSAD

The local tree is 562 MB and contains a v2-named archive, extracted monthly time-series files, a `tmp/` copy, README, plotting helper, and figures. The archive and extracted series contain 7,246 reservoir files; numeric GRanD IDs span 1–7,320 with gaps. Inspected time-series files use tab-separated columns:

`1month`, `2cloud_pct`, `3water_enh`, `4water_noenh`, `5water_enh_raw`, `6water_noenh_raw`.

The local records have ISO date strings and 418 monthly slots from 1984-03-01 through 2018-12-01. Water-area fields are documented as km². Missing observations are blank, not sentinel numbers. Observed `cloud_pct` values range from 0 to 1, which does not resolve the field’s scale/units. The README’s Excel-date description and 6,817-reservoir count conflict with the actual inspected files; archive name indicates v2 while the supplied v3 citation/license statement is not evidence for this local edition. A few `tmp/` pairs were byte-compared and matched, but no complete duplicate comparison was done.

The v4 estimator uses `3water_enh`; it drops rows with any blank field and has a repeated-value filter. Preserve those behaviors until scientifically reviewed. Treat their implications for incomplete cloud/area data as an explicit limitation.

### 3.2 ReGeom

The local tree is 63 MB and identifies ReGeomData_WOW_V1: 6,824 per-reservoir curve CSVs plus a static summary CSV/XLSX and README. Each curve starts with seven metadata lines and then columns `Depth(m)`, `Area(skm)`, `Storage(mcm)` (metres, km², and million m³). Metadata includes GRanD ID/name and geometric estimates. A read-only scan found between 1 and 3,400 curve rows, with no blank/nonnumeric values or monotonic decreases; a one-row curve is present and needs deliberate downstream handling. Missing curve coverage is represented by no per-ID file.

The local edition matches the ReGeom v1.0.0 public inventory and is identified as CC BY 4.0; package documentation must attribute the source. The exact local GRSAD edition/provenance/license must be confirmed separately before distribution. Do not infer the local v2 files are covered by a stated v3 license.

### 3.3 GRanD identifiers and package policy

The local GRSAD filenames and ReGeom headers use GRanD IDs. Comparison with tracked `map/data/GRanD_allocated.csv` and `GRanD_alloc+Mekong.csv` shows 7,246 GRSAD IDs, 6,824 ReGeom IDs, and 6,815 present in both; 74 allocation IDs lack GRSAD, 496 lack ReGeom, 431 have only GRSAD, and 9 have only ReGeom. These are file-coverage counts, not a scientific validation or an instruction to impute.

The existing `/map/data/*` ignore rule excludes both dataset directories and currently leaves their files untracked. Preserve this. The implementation should add only narrowly scoped Git exceptions for the tracked dataset documentation, not for raw files. `package/package_data.csv` is the maintained selection catalog and has no reservoir entry yet. Add directory-level GRSAD and ReGeom selections in a later package-metadata phase after license clearance, excluding `.DS_Store`, figures, and incidental working files unless their inclusion is explicitly justified. The external data store is separate and must not be synchronized by this work without explicit authorization.

## 4. Existing preparation science to preserve

The v4 workflow under `map/src/src_dam/` has four stages:

1. Extract daily dam-cell `outflw` series from yearly float32 Binary maps; calculate annual means and annual maxima (local maxima with order 56, or annual maximum fallback).
2. Fit a Gumbel return level from annual maxima using Weibull plotting positions and L-moments. The old README recommends more than 30 years; its two-year sample is only a smoke example and cannot substantiate a 100-year return estimate.
3. Derive normal storage using the 75th percentile of enhanced GRSAD area, ReGeom depth/area/storage curves, and scaling to GRanD capacity; derive flood storage as total minus normal storage.
4. Set Qf initially to 0.3×Q100; apply the legacy Qf/Qn adjustment (0.4×Q100 or 2×Qn); use a 37% total-capacity flood-storage fallback where the old estimator does; filter by minimum upstream area; and select between dams in one model cell by capacity then flood-storage tie-break.

These formulas, filters, and fallbacks are compatibility requirements for the refactor, not a statement that their scientific calibration is universally valid. The exact fully tied same-cell case currently has no deterministic final tie-break and should remain unchanged until the maintainer chooses a policy. The count-prefixed legacy table and undocumented Binary intermediates are interface debt to address without altering the calculations.

## 5. Existing v5 interface findings

`map/tools/code/allocate_dam.py` and `map/tools/script_params/t02-alloc_dams.sh` allocate dam locations from a GRanD-based list; they do not estimate operating parameters. Preserve that distinction in naming and documentation.

`src_main/cmf_ctrl_damout_mod.F90` currently reads a count-prefixed file, skips its header, and reads fields in a fixed order. Storage input is million m³ and converted internally to m³; discharges are m³/s; grid coordinates are one-based. Internal model sequence indices are runtime-derived and are not stable identifiers. The model contains both operation schemes and currently defaults to `CDAMFILE=./dam_params.csv`, TXT output enabled, Hanazaki 2022 disabled, Year-by-Year disabled, and normal-volume initialization disabled.

The standard output table registers gridded `damsto` (snapshot, m³) and `daminf` (interval mean, m³/s); `damout` is absent. The old `damtxt-YYYY.txt` reports instantaneous inflow/outflow and storage. Its operation inflow (`P2DAMINF`) is not identical to the separate water-balance inflow assembled from river, floodplain, and runoff components. New diagnostics must define and document their temporal/statistical meanings and must not register reservoir-only arrays as map-grid variables. Restart already saves and restores dam storage when reservoir operation is enabled.

## 6. Material questions and compatibility boundaries

### Year-by-Year activation

Source inspection shows construction-year status and masks are established in `CMF_DAMOUT_INIT`; no later transition handler was found in the reviewed module. A continuous run crossing a construction year is therefore unproven, while annual restart/reinitialization reevaluates the year. Before implementation, decide whether annual-restart-only operation is the supported contract or whether continuous transitions are in scope. Any transition must preserve storage and water balance and be tested at the boundary.

### MPI

Each MPI rank reads the parameter list but operation uses local map-vector ownership. The reviewed dam TXT writer does not show rank gathering or ownership-aware file output. Cross-partition cascades/upstream flow, budget reductions, and file ownership are unverified. First establish serial/OpenMP behavior. Keep the existing MPI model infrastructure; do not redesign GEDATSU. Include reservoir MPI operation only if a focused ownership/communication solution can be bounded and validated. Reservoir-specific CSV/NetCDF output may remain unsupported in MPI for this phase, as authorized.

### Diagnostic contract

For new outputs, storage should be sampled as a state at the established output time. Inflow/outflow should be interval means consistent with standard diagnostics. Define whether the reported inflow is scheme-operation inflow or full budget inflow; provide separate names/variables if both are needed. Use stable GRanD IDs as coordinates/keys and a reservoir dimension, not map-grid coordinates, for reservoir-only records. CSV should include static reservoir metadata separately from time-varying values; decide segmentation and spreadsheet-scale limits during the output design phase.

## 7. Phased implementation plan

| Phase | Work | Gate and evidence |
|---|---|---|
| 0 — Survey/design (complete) | Inspect local source data, v4 algorithms, v5 runtime/output/Restart interfaces, package policy, and candidate Tutorial inputs. | This report and the Phase 0 Work Report; source/data inspection only. No model or estimator runtime claim. |
| 1 — Data contract and preparation layout | Add tracked documentation for original datasets, units, missing values, GRanD ID, provenance/license; keep raw files ignored. Create `map/tools/script_reservoir/`, move the dam allocation wrapper, and document allocation versus estimation. | Confirm tracked docs only; package selection remains gated on license. Verify wrapper/path structure and documented data contract. |
| 2 — Naturalized discharge sample | Define Mekong map, runoff, spin-up, and ≥30-year estimation window from available annual NetCDF `outflw` forcing (candidate records 1979–2010). Convert p01 to standard NetCDF I/O with incremental/appropriate memory use. | Run the chosen naturalized simulation once; verify daily record count/time span and `outflw` extraction on representative dam cells. Do not create custom dam-only model output. |
| 3 — Parameter-estimation refactor | Port p01–p04 workflow to documented v5-compatible inputs/outputs; preserve Gumbel/percentile/scaling/threshold/fallback and selection formulas. Write header-first `dam_params.csv`, no count line. | Compare intermediate/parameter values against the v4 workflow on a controlled equivalent fixture, separating format differences from numerical changes. Resolve fully tied same-cell dam behavior before claiming deterministic output. |
| 4 — Model parameter interface | Read header-first CSV by names, validate required fields, units, ranges, missing values, IDs and one-based grid coordinates; preserve both operation algorithms. Keep internal sequence indices internal. | Focused parser/initialization and representative serial/OpenMP operation checks; no legacy count-line requirement. Confirm Restart continuation and budgets. |
| 5 — Reservoir output contract | Add reservoir-specific CSV and NetCDF output with stable reservoir coordinates/IDs, storage snapshots, and interval-mean flow diagnostics. Separate reservoir dimension from map-grid variable table and clarify inflow semantics. | Verify dimensions, time labels, units, values and file segmentation; preserve existing ordinary map output. Excel row limits and output organization decided here. |
| 6 — Time/restart and bounded parallel support | Settle construction-year activation semantics, continuous-run behavior, annual Restart, `LiVnorm`, and supported MPI boundary. Preserve storage and water balance. | Test year boundaries, Restart transitions, and any explicitly supported MPI partition cases. Defer MPI feature if nonlocal communications/gather changes are substantial. |
| 7 — Tutorial and documentation | Build a Mekong Tutorial from the selected forcing/map and parameter workflow; explain allocation, estimation, operation, outputs, restart and limitations. | A learner can execute the documented path and inspect outputs; distinguish demonstration-length data from statistically defensible long records. |
| 8 — Integration and package | Register relevant metadata and package directory-level source datasets after exact license/provenance approval; validate clean package selection without tracking data in Git. | L2 integration and L3 distribution checks only after implementation; no release claim from Phase 0. |

The long-term package selection for GRSAD and ReGeom is approved in principle, but their redistribution terms must be confirmed for the exact local editions before selecting/distributing them. Individual source files need not be listed in the package catalog; the two dataset directories should be represented separately with provenance and license metadata.

## 8. Phase 0 completion boundary

Phase 0 is complete as a read-only survey/design artifact. The next work is Phase 1 only after maintainers review this design and the local GRSAD provenance/license blocker is addressed. Nothing in this plan claims parameter-estimation equivalence, scientific validation of legacy heuristics, current MPI reservoir support, continuous Year-by-Year transitions, or successful v5 reservoir runtime.

## References

- [ReGeom v1.0.0 record — Zenodo](https://zenodo.org/records/1322884)
- [GRSAD repository identifier](https://doi.org/10.18738/T8/DF80WG)
- [Phase 0 survey report](reservoir_operation_phase0_survey.md)
- [Phase 0 Work Report](reservoir_operation_phase0_work_report.md)
- [Package Additional Data policy](../package/PACKAGE_DATA_README.md)
- [Map allocation migration plan](map_allocation_migration_plan.md)
- [KG-0013](../research/records/knowledge_gaps/KG-0013.md)
