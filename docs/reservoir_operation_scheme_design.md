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
2. Package Additional Data includes global GRSAD and ReGeom directory-level selections. The maintainer confirms CC0 redistribution for the locally supplied GRSAD and CC BY 4.0 attribution for ReGeom; the GRSAD local edition is not independently matched to the published record. The external store remains separate and must not be changed by repository-side implementation.
3. Keep map-dependent allocations and derived `dam_params.csv` with the map. The reusable dam-location allocation wrapper is maintained in `map/tools/script_reservoir/s01-allocate_dams.sh`; it remains distinct from parameter estimation. The Mekong-specific extension is map-local under `map/mekong_15min/data/` and is not merged with the global list.
4. The standard parameter file is header-first `dam_params.csv`, with no leading record-count line. Legacy parameter-file compatibility is not required for this migration. Keep physical fields and units explicit; distinguish GRanD ID, one-based grid IX/IY, and runtime-only internal sequence indices.
5. Preserve the existing algorithmic choices, thresholds, fallback values, and dam-per-cell selection behavior while refactoring. Any scientific change requires a separate maintainer decision.
6. Naturalized discharge statistics use ordinary daily `outflw` output over a long record (target at least about 30 complete years); do not create custom dam-only simulation output for estimation.
7. The output direction is CSV and NetCDF. Storage is a state snapshot; inflow and outflow diagnostics represent interval means. Reservoir-only arrays use reservoir identity/dimension semantics and must remain distinct from gridded map variables. Restart continues to preserve storage.
8. A Mekong-based Tutorial is the representative learner workflow. Use the existing `test-glb_1deg` runoff dataset used in maintained mek01/mek02 examples; Phase 2 must confirm its actual available period and fix a spin-up plus approximately 30-year-or-longer estimation period before running.
9. Preserve both Hanazaki et al. (2022) and Yamazaki–Funato operation branches. Continuous Year-by-Year activation is the approved later design, using a dedicated annual activation routine; numerical and runtime behavior remain to be implemented and tested. For MPI, the maintainer confirms cells in one river basin share an MPI region; retain rank-local operation and existing ownership/output/Restart paths, with focused runtime confirmation deferred. Do not add reservoir-specific MPI communication or MPI CSV/NetCDF reservoir output absent a demonstrated need.

## 3. Local source-data survey

### 3.1 GRSAD

The Phase 0 snapshot was 562 MB and contained a v2-named archive, extracted monthly time-series files, a `tmp/` copy, README, plotting helper, and figures. Phase 1 established exact byte identity for all 7,246 archive and `tmp/` series versus the extracted data, then removed those duplicate copies and `.DS_Store`; 7,246 source series remain unchanged. Numeric GRanD IDs span 1–7,320 with gaps. Inspected time-series files use tab-separated columns:

`1month`, `2cloud_pct`, `3water_enh`, `4water_noenh`, `5water_enh_raw`, `6water_noenh_raw`.

The local records have ISO date strings and 418 monthly slots from 1984-03-01 through 2018-12-01. Water-area fields are documented as km². Missing observations are blank, not sentinel numbers. Observed `cloud_pct` values range from 0 to 1, which does not resolve the field’s scale/units. The README’s Excel-date description and 6,817-reservoir count conflict with the actual inspected files; archive name indicates v2 while the supplied v3 citation/license statement is not evidence for this local edition. A few `tmp/` pairs were byte-compared and matched, but no complete duplicate comparison was done.

The v4 estimator uses `3water_enh`; it drops rows with any blank field and has a repeated-value filter. Preserve those behaviors until scientifically reviewed. Treat their implications for incomplete cloud/area data as an explicit limitation.

### 3.2 ReGeom

The local tree is 63 MB and identifies ReGeomData_WOW_V1: 6,824 per-reservoir curve CSVs plus a static summary CSV/XLSX and README. Each curve starts with seven metadata lines and then columns `Depth(m)`, `Area(skm)`, `Storage(mcm)` (metres, km², and million m³). Metadata includes GRanD ID/name and geometric estimates. A read-only scan found between 1 and 3,400 curve rows, with no blank/nonnumeric values or monotonic decreases; a one-row curve is present and needs deliberate downstream handling. Missing curve coverage is represented by no per-ID file.

The local edition matches the ReGeom v1.0.0 public inventory and is identified as CC BY 4.0; package documentation must attribute the source. The maintainer confirms CC0 redistribution for the supplied GRSAD data and approves package selection. The local GRSAD edition remains unmatched to published metadata; do not claim independent version verification.

### 3.3 GRanD identifiers and package policy

The local GRSAD filenames and ReGeom headers use GRanD IDs. Comparison with `map/data/reservoir/GRanD_allocated.csv` and the map-local `map/mekong_15min/data/GRanD_alloc+Mekong.csv` shows 7,246 GRSAD IDs, 6,824 ReGeom IDs, and 6,815 present in both; 74 allocation IDs lack GRSAD, 496 lack ReGeom, 431 have only GRSAD, and 9 have only ReGeom. These are file-coverage counts, not a scientific validation or an instruction to impute. The Mekong extension has a distinct 16-column layout and is not the input contract for `allocate_dam.py`; the moved wrapper continues using the global processed list.

Phase 1 keeps GRSAD and ReGeom source trees Git-ignored, tracks the reservoir README and processed global allocation list, and catalogs the two directories separately. GRSAD package selection includes only extracted `*_intp` series; ReGeom includes source curves and useful metadata while excluding `.DS_Store`. The external data store is separate and is not modified by this repository task.

## 4. Existing preparation science to preserve

The v4 workflow under `map/src/src_dam/` has four stages:

1. Extract daily dam-cell `outflw` series from yearly float32 Binary maps; calculate annual means and annual maxima (local maxima with order 56, or annual maximum fallback).
2. Fit a Gumbel return level from annual maxima using Weibull plotting positions and L-moments. The old README recommends more than 30 years; its two-year sample is only a smoke example and cannot substantiate a 100-year return estimate.
3. Derive normal storage using the 75th percentile of enhanced GRSAD area, ReGeom depth/area/storage curves, and scaling to GRanD capacity; derive flood storage as total minus normal storage.
4. Set Qf initially to 0.3×Q100; apply the legacy Qf/Qn adjustment (0.4×Q100 or 2×Qn); use a 37% total-capacity flood-storage fallback where the old estimator does; filter by minimum upstream area; and select between dams in one model cell by capacity then flood-storage tie-break.

These formulas, filters, and fallbacks are compatibility requirements for the refactor, not a statement that their scientific calibration is universally valid. For same-cell reservoirs tied on total and flood storage, prefer the downstream reservoir. Phase 3 must determine this through river-network relationships; upstream area alone is not proof. If different tributaries cannot be ordered, report the ambiguity rather than guessing. The count-prefixed legacy table and undocumented Binary intermediates are interface debt to address without altering the calculations.

## 5. Existing v5 interface findings

`map/tools/code/allocate_dam.py` and `map/tools/script_reservoir/s01-allocate_dams.sh` allocate dam locations from a GRanD-based list; they do not estimate operating parameters. Preserve that distinction in naming and documentation.

`src_main/cmf_ctrl_damout_mod.F90` currently reads a count-prefixed file, skips its header, and reads fields in a fixed order. Storage input is million m³ and converted internally to m³; discharges are m³/s; grid coordinates are one-based. Internal model sequence indices are runtime-derived and are not stable identifiers. The model contains both operation schemes and currently defaults to `CDAMFILE=./dam_params.csv`, TXT output enabled, Hanazaki 2022 disabled, Year-by-Year disabled, and normal-volume initialization disabled.

The standard output table registers gridded `damsto` (snapshot, m³) and `daminf` (interval mean, m³/s); `damout` is absent. The old `damtxt-YYYY.txt` reports instantaneous inflow/outflow and storage. Its operation inflow (`P2DAMINF`) is not identical to the separate water-balance inflow assembled from river, floodplain, and runoff components. New diagnostics must define and document their temporal/statistical meanings and must not register reservoir-only arrays as map-grid variables. Restart already saves and restores dam storage when reservoir operation is enabled.

## 6. Material questions and compatibility boundaries

### Year-by-Year activation

Source inspection shows construction-year status and masks are established in `CMF_DAMOUT_INIT`; no later transition handler was found in the reviewed module. A continuous run crossing a construction year is therefore unproven, while annual restart/reinitialization reevaluates the year. Before implementation, decide whether annual-restart-only operation is the supported contract or whether continuous transitions are in scope. Any transition must preserve storage and water balance and be tested at the boundary.

### MPI

The maintainer confirms that cells within one river basin are assigned to the same MPI region, so ordinary basin river links and reservoir cascades are not expected to cross region boundaries. Preserve rank-local reservoir operation and reuse existing ownership, standard map output, and Restart. Focused runtime confirmation is still required. Reservoir-specific CSV/NetCDF output need not support MPI in this project stage. Do not add communication or redesign GEDATSU unless a concrete counterexample/requirement is found.

### Diagnostic contract

For new outputs, storage should be sampled as a state at the established output time. Inflow/outflow should be interval means consistent with standard diagnostics. Define whether the reported inflow is scheme-operation inflow or full budget inflow; provide separate names/variables if both are needed. Use stable GRanD IDs as coordinates/keys and a reservoir dimension, not map-grid coordinates, for reservoir-only records. CSV should include static reservoir metadata separately from time-varying values; decide segmentation and spreadsheet-scale limits during the output design phase.

## 7. Phased implementation plan

| Phase | Work | Gate and evidence |
|---|---|---|
| 0 — Survey/design (complete) | Inspect local source data, v4 algorithms, v5 runtime/output/Restart interfaces, package policy, and candidate Tutorial inputs. | This report and the Phase 0 Work Report; source/data inspection only. No model or estimator runtime claim. |
| 1 — Data contract and preparation layout | Complete. Centralize reservoir sources, retain raw formats outside Git, register approved package selections, reduce byte-identical GRSAD duplicates, and maintain the dedicated allocation wrapper. | GRSAD identity comparisons, ignored-file and package-selection checks, tracked-input preservation, and focused allocation-wrapper output comparison. No package build or external-store synchronization. |
| 2 — Naturalized discharge sample | Use the maintained `test-glb_1deg` runoff; confirm its available period, choose spin-up and approximately 30 years or more for estimation, and produce ordinary daily gridded NetCDF `outflw`. | Run the selected naturalized simulation once; verify the daily record count/time span and representative `outflw` extraction. Do not create dam-only model output. |
| 3 — Parameter-estimation refactor | Port p01–p04 to documented v5 interfaces; preserve established formulas, thresholds and fallbacks. Write header-first `dam_params.csv`. Apply same-cell priority: largest total storage, largest flood storage, then downstream dam where river connectivity establishes the order. | Compare against v4 on controlled equivalent inputs. Report cases where same-cell tributary dams cannot be ordered from verified connectivity; do not infer downstream solely from area. |
| 4 — Model parameter interface | Read header-first CSV by names, validate required fields, units, ranges, missing values, IDs and one-based grid coordinates; preserve both operation algorithms. Keep internal sequence indices internal. | Focused parser/initialization and representative serial/OpenMP operation checks; no legacy count-line requirement. Confirm Restart continuation and budgets. |
| 5 — Reservoir output contract | Add reservoir-specific CSV and NetCDF output using stable IDs, storage snapshots, interval-mean diagnostics, and static metadata separately. CSV offers COMBINED (all variables, dam-variable columns) and SEPARATE (one file per variable, reservoir columns) layouts; values and ordering are identical. NetCDF uses a shared reservoir × time structure. Preserve `daminf` operation-inflow meaning and consider a distinct water-budget inflow diagnostic. | Verify dimensions, time labels, units, values and segmentation; preserve standard map output. Final option name/default and filenames are set during implementation using v5 conventions. |
| 6 — Time/restart and bounded parallel support | Implement the approved annual activation routine, verify annual Restart and `LiVnorm`, and retain rank-local MPI under the same-basin/same-region partition contract. | Test year transitions, Restart/storage conservation, and representative MPI ownership. Add MPI communication only if evidence identifies a real cross-region requirement. |
| 7 — Tutorial and documentation | Build a Mekong Tutorial from the selected forcing/map and parameter workflow; explain allocation, estimation, operation, outputs, restart and limitations. | A learner can execute the documented path and inspect outputs; distinguish demonstration-length data from statistically defensible long records. |
| 8 — Integration and package | Integrate completed phases and package the source datasets through the separate Additional Data store, preserving Git exclusion. | L2 integration and L3 distribution checks occur after implementation; Phase 1 catalog registration does not claim a completed package build or external-store transfer. |

The maintainer approved GRSAD CC0 redistribution and ReGeom CC BY 4.0 attribution. The exact GRSAD local archive edition remains unmatched to published metadata; the package selection scope and this provenance limit are recorded in the catalog and data README.

## 8. Phase 0 completion boundary

Phase 0 survey/design and Phase 1 data organization/preprocessing layout are complete within their scopes. No Phase 1 result claims parameter-estimation equivalence, scientific validation of legacy heuristics, continuous Year-by-Year runtime, MPI reservoir runtime, or successful v5 reservoir simulation.

## 9. Phase 1 maintainer decisions and implementation status

The maintainer has additionally confirmed: GRSAD redistribution under CC0 and
approved its Package Additional Data selection; the supplied local edition
remains not independently version-matched. GRSAD working duplicates were
removed only after exact full-inventory comparison. Reservoir CSV diagnostics
will support COMBINED and SEPARATE layouts, with final CLI naming fixed in
Phase 5. Phase 2 will use existing `test-glb_1deg`, with dates set after
coverage confirmation. Same-cell dam ties use total storage, flood storage,
then downstream order; ambiguous tributary relationships remain unresolved.
Operation inflow and physical water-budget inflow remain distinct, and
`daminf` keeps its current meaning.

For MPI, the maintainer confirms each basin is assigned to one MPI region. The
project retains rank-local reservoir operation and existing map-output and
Restart mechanisms; focused runtime evidence is still required. Reservoir-only
CSV/NetCDF output need not run under MPI for this project. For continuous
Year-by-Year operation, a dedicated annual activation routine is approved for
a later phase, with initialization, activation, and operation kept separate.
Water conservation, masks, and Restart consistency remain to be verified.
These clarified designs do not imply that later-phase features are implemented.

Phase 1 relocates the shared dam allocation workflow to
`map/tools/script_reservoir/s01-allocate_dams.sh`. The global processed list is
`map/data/reservoir/GRanD_allocated.csv`; the distinct Mekong extension is
`map/mekong_15min/data/GRanD_alloc+Mekong.csv`.

## References

- [ReGeom v1.0.0 record — Zenodo](https://zenodo.org/records/1322884)
- [GRSAD repository identifier](https://doi.org/10.18738/T8/DF80WG)
- [Phase 0 survey report](reservoir_operation_phase0_survey.md)
- [Phase 0 Work Report](reservoir_operation_phase0_work_report.md)
- [Package Additional Data policy](../package/PACKAGE_DATA_README.md)
- [Map allocation migration plan](map_allocation_migration_plan.md)
- [KG-0013](../research/records/knowledge_gaps/KG-0013.md)
