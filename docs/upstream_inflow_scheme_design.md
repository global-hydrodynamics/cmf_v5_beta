# Upstream Inflow Scheme — Legacy Survey and Confirmed v5 Design

**Design status:** Phase 0 specifications below were confirmed by the maintainer on 2026-12-08. They define intended behavior; they do not imply implementation or validation.

**Implementation status:** Phases 1 and 2 are implemented and L1-validated for the representative Mekong 15-minute case. Phase 1 point setup and Map preprocessing are recorded in [DT-0265](../research/records/DT-0265.md) and [VR-0313](../research/records/validation_runs/VR-0313.md); Phase 2 CTRL execution and dataset preparation are recorded in [DT-0268](../research/records/DT-0268.md) and [VR-0316](../research/records/validation_runs/VR-0316.md). The Phase 2 follow-up selected the full `nextxy.nc` Base Map for CTRL, documented the difference from `nextxy_noedge.nc`, and aligned output precision/calendar handling; see [DT-0269](../research/records/DT-0269.md) and [VR-0317](../research/records/validation_runs/VR-0317.md). Phase 2 provides a one-year hourly example dataset from a CTRL run. The Fortran inflow runtime, MASK/INFLOW experiments, water-budget integration, and full Tutorial scientific evaluation remain unimplemented or unvalidated.

This document preserves the legacy survey, states the confirmed v5 contract, and separates implementation checks from design decisions. The old implementation is historical evidence, not a requirement for binary or script compatibility.

## A. Legacy survey

### A1. Components and data path

The retained legacy material is in [`etc/upstream_inflow/`](../etc/upstream_inflow/): a manual, Fortran `mask_upbasin` preprocessor, Shell examples, and the runtime module [`cmf_ctrl_upsinf_mod.F90`](../src_main/cmf_ctrl_upsinf_mod.F90). The runtime source remains in v5. Legacy preprocessing reads point locations and routing/basin arrays, then creates a diagnostic mask and modified `nextxy`; the model reads CSV discharge and supplies it at each configured point cell.

Legacy `s01-mask_upbasin.sh` selects `nextxy.bin` and `bifbsn.bin` by default (with `basin.bin` as an alternative). Its traversal follows a single `nextxy` chain rather than a full bifurcation graph. The sample `g02-upst_inflow.sh` can enable `LPTHOUT` while selecting a modified `nextxy` and the original `bifprm`; the resulting behavior was not independently validated.

### A2. Point and mask semantics

Legacy point metadata uses Fortran **1-based** `IX,IY`; the runtime maps these through `I2VECTOR(IX,IY)`. The legacy manual lists point name, grid indices, latitude, longitude and upstream area; sample Q values are m³/s and timestamps resemble `YYYY-MM-DDThh:mm`.

The source and manual disagree on final mask values. Source code uses `-1` as an intermediate “inside selected basin” value, then resolves it to `-2`, `0`, or a point ID. The manual describes excluded upstream cells as `-1`; this is not the source code's final output. The v5 mask contract is explicitly set in Section B and does not preserve this ambiguity.

Legacy `default` retains the basin group associated with listed points; `keep` changes the initial mask assignment. The preprocessor has weak point bounds/validity checks, a fixed-size point array, and stops if one listed point is downstream of another. The v5 specification below replaces these user-facing modes and requires clearer input checks.

### A3. Runtime time and flux behavior

Legacy `LUPSINF` defaults false. `NUPSINF` contains CSV path `CINFCSV` and `IFRQ_INF` in hours. Initialization reads point indices and maps them to sequence indices. At selected whole-hour times, the updater reads sequential timestamp/Q rows and assigns values to `D2UPSINF`; values persist between updates and are not interpolated. The timestamp comparison and read-error handling are fragile, and the legacy files do not establish a timezone/calendar contract.

The model adds `D2UPSINF * DT` to river runoff at the same sequence cell while retaining that cell’s ordinary runoff ([`cmf_calc_stonxt_mod.F90`](../src_main/cmf_calc_stonxt_mod.F90#L79-L83)). The reviewed global inflow accumulator does not include this term in the corresponding sum. These are observations about the old implementation, not the complete v5 accounting contract.

The reviewed legacy module did not establish MPI distribution, restart cursor handling, or spin-up selection of the active record. These are handled as implementation checks under the confirmed v5 time and support requirements.

### A4. Historical sample and evidence limits

The legacy Mekong sample lists Vientiane (`IX=52`, `IY=69`) and Ubon Ratchathani (`IX=60`, `IY=80`). These are old-map examples only. The v5 `analysis_river_point_info.py` can report one-based and Python zero-based indices, grid center, catchment outlet, drainage area, and network neighbors. The sample wrapper was attempted during the Phase 0 survey, but the active Python lacked NumPy, so no current-map allocation result is claimed. See [the Phase 0 survey record](../research/records/DT-0263.md).

The manual's expectation that an inflow run resembles a control run is a historical hypothesis. The confirmed tutorial instead uses the comparison to teach differences caused by local runoff, cell storage/routing, backwater, input timing, and cut-crossing bifurcation flux; numerical equality is not required.

## B. Confirmed v5 scientific and time contract

### B1. Inflow application and water accounting

- External `Q` supplies the river of its configured calculation cell. The cell itself remains active.
- Ordinary runoff at the inflow cell remains active.
- External inflow enters the river only. It is not divided between river and floodplain by the runoff-area fraction.
- Multiple inflow points are supported. Duplicate cells and pairs where one point is upstream of another on the main-channel network are input errors.
- `Q < 0` is invalid; zero is valid. Withdrawal, negative boundary flux, and complex flow-replacement modes are outside scope.
- External inflow is a model-external water supply and must be represented in runoff-equivalent/global water-balance diagnostics. Do not add it blindly to an ordinary-runoff variable if that sends part of it to the floodplain. Reuse existing accounting pathways without introducing a separate water-balance framework.

The Tutorial's CTRL hydrographs at the selected inflow cells are used directly as Q in the inflow experiments. CTRL and INFLOW are not expected to match exactly: local runoff is retained at the inflow cell, the supplied cell discharge is injected as river inflow, and storage/routing/backwater and cut-crossing bifurcation flux can differ. This is a teaching comparison, not a claim of an exact upstream boundary reconstruction.

### B2. Time-series contract

| Item | Confirmed specification |
|---|---|
| Q quantity | Fixed-interval mean discharge, m³/s |
| Timestamp | Beginning of the represented interval |
| Interval | Fixed; selected with `IFRQ_INF` in hours |
| Within interval | Constant Q; no temporal interpolation |
| Calendar | Follow the model's existing calendar |
| Runoff cadence | Independent of inflow cadence |
| Restart/spin-up | Align record selection with existing runoff input-target-time management |
| Invalid input | Missing/invalid required values, duplicate or missing time records, and inadequate time coverage are errors |

For example, `IFRQ_INF=3` means the `00:00` record represents the mean Q for `[00:00, 03:00)`. CSV and NetCDF have identical time semantics. NetCDF uses CF time; validate that its coordinates agree with `IFRQ_INF`. Irregular intervals and interpolation are out of scope.

### B3. Map preprocessing and routing

- Define upstream exclusion by the main-channel `nextxy` network. Keep the inflow cell active and exclude its upstream cells by setting their `nextx` and `nexty` to `-9999`.
- Use `bifbsn` by default to select the model basin group; use `basin` when basin selection is intended without bifurcation-aware grouping. The upstream search itself follows `nextxy`; no new complex bifurcation-graph upstream search is required.
- Preserve bifurcation pathways whose two endpoint cells remain active; disable pathways connected to excluded cells. Reuse the existing `READ_BIFPARAM` endpoint handling in `src_main/cmf_ctrl_maps_mod.F90` and verify routing, discharge output, and water accounting in implementation.
- A bifurcation flux crossing into an excluded area is lost from the active simulation. Document this as a scientific limitation; do not characterize it as fully conserved flow.
- Reject duplicate cells and main-channel nested point combinations before writing map products.

The final `upst_mask` values are:

| Value | Meaning |
|---:|---|
| `-9999` | Ocean / invalid cell |
| `-3` | Excluded other basin |
| `-2` | Excluded upstream area |
| `0` | Ordinary active cell |
| Positive integer | Inflow point ID |

The legacy `-1` is intermediate only and is not present in final v5 output. Modes are `INFLOW_BASINS` (standard; retain only basin groups containing inflow points) and `ALL_BASINS` (also retain other basins). Both modes exclude the upstream area of inflow points. These names replace legacy `default` and `keep` in user-facing v5 configuration.

### B4. Modular Map products

Use the selected Base Map read-only; do not copy its full product set or generate overlays in the shared base-map directory. Tutorial base: `map/mekong_15min/`. Tutorial-generated overlays live under `tutorial/ext01_inflow_scheme/map/`, for example:

```text
tutorial/ext01_inflow_scheme/map/
├── vientiane_ubon/nextxy_inflow.nc
└── vientiane_ubon_all_basins/nextxy_inflow.nc
```

Only the scenario actually used by the tutorial is required. Configure ordinary map products from the Base Map and explicitly select the overlay with `CNEXTXY`.

Each overlay is a single NetCDF map product containing `nextx`, `nexty`, and diagnostic `upst_mask`, with dimensions, coordinates, type, missing values, and attributes consistent with current v5 Map NetCDF conventions. The model reads `nextx`/`nexty`; the mask supports inspection and diagnostics. Record Base Map identity, mode, and point metadata in the overlay metadata. Do not change the current variable registry to mark this product implemented during Phase 0; update provisional entries with the map-preprocessing implementation.

### B5. Inflow datasets

Keep inflow data separate from runoff under `inflow/`. One dataset consists of point metadata and its Q series. CSV is the standard; NetCDF is optional.

```text
inflow/
├── README.md
├── <dataset_csv>/
│   ├── inflow_points.csv
│   └── inflow.csv
└── <dataset_nc>/
    └── inflow.nc
```

CSV point metadata uses this required/optional schema; optional extra columns may follow:

| Column | Type | Required | Meaning |
|---|---|---:|---|
| `id` | integer | yes | unique positive point ID |
| `name` | string | no | point name |
| `ix`, `iy` | integer | yes | Fortran 1-based map indices |
| `lat`, `lon` | real | no | degrees north/east |
| `uparea` | real | no | km² |

Example only (the indices and areas are old-map sample values, not preverified for the current v5 map):

```csv
id,name,ix,iy,lat,lon,uparea
1,Vientiane,52,69,17.92,102.62,305453.1
2,Ubon,60,80,15.22,104.86,106544.1
```

The Q table has an initial `time` column and one `Q<ID>` column per point. Map values by ID, not by column order. Values are m³/s and follow B2. No additional required metadata sidecar is introduced.

For the representative CTRL-derived Tutorial dataset, extraction writes CSV Q values to one decimal place (maximum decimal-rounding error 0.05 m³/s). This precision rule is specific to that extracted example; it does not constrain user-created CSV datasets. CSV readers and CSV-to-NetCDF conversion do not apply decimal-place rounding, and a future Fortran reader must consume the supplied values without such rounding. NetCDF represents Q using its declared Float32 type.

```csv
time,Q1,Q2
2000-01-01T00:00,801.07,47.68
2000-01-01T01:00,800.30,47.51
```

Optional NetCDF stores point metadata and Q together in one file: `time(time)` Float64, `point_id(point)` Int32, `name(point)` String, `ix(point)`/`iy(point)` Int32, `lat(point)`/`lon(point)`/`uparea(point)` Float64, and `inflow(time,point)` Float32. Keep the same IDs, units, and time meaning as CSV; use CF time and check it against the configured fixed interval. NetCDF string storage and Fortran dimension ordering follow existing v5 I/O conventions.

Both formats support file partitions `DAY`, `MON`, `YEAR`, and `SEQ`; default is `SEQ`. Partitioning is independent of interval length. CSV splits share `inflow_points.csv`; each NetCDF split contains its point metadata.

| Partition | CSV filename | NetCDF filename |
|---|---|---|
| `SEQ` | `inflow.csv` | `inflow.nc` |
| `YEAR` | `inflow_2000.csv` | `inflow_2000.nc` |
| `MON` | `inflow_200001.csv` | `inflow_200001.nc` |
| `DAY` | `inflow_20000101.csv` | `inflow_20000101.nc` |

### B6. Model and GOSH interface

Keep `LUPSINF`, `NUPSINF`, and `IFRQ_INF`. Replace CSV-only `CINFCSV` with a format-neutral dataset configuration. GOSH/Namelist must specify the dataset directory, format, file partition, interval, CSV point table when applicable, and time-series filename pattern. Exact new key names, prefix/suffix syntax, and reader decomposition are implementation details; preserve the contract above and reuse existing Fortran CSV, NetCDF, and time-management facilities.

Keep the scheme disabled by default. Support Serial and OpenMP. MPI is out of scope; configuration or execution must clearly communicate that MPI is unsupported for this scheme. This decision applies to this feature, not all optional schemes.

## C. Extension Tutorial design outline

Formal directory: `tutorial/ext01_inflow_scheme/`; design document: [`tutorial_design.md`](../tutorial/ext01_inflow_scheme/tutorial_design.md). Phase 0 established a developer design outline, not a learner manual. Phase 1 provides point inspection, confirmed Mekong point metadata, a scenario-local Map overlay, and its diagnostic Figure. Phase 2 provides the CTRL simulation on full `nextxy.nc`, hourly CSV/optional NetCDF dataset preparation, and a hydrograph Figure for the representative Mekong case. CTRL extraction writes one decimal place; generic CSV-to-NetCDF conversion does not apply that decimal rounding, and the generated CF time calendar is `standard`. See DT-0269/VR-0317 for the follow-up evidence. The Fortran runtime, MASK/INFLOW experiments, experiment comparison, and learner materials remain incomplete.

Learning objectives: understand upstream inflow and upstream-area exclusion; allocate inflow points and prepare a scenario-local Map overlay; prepare and use CSV/NetCDF datasets; and assess downstream effects of changing external Q.

Four reference experiments use the Mekong 15-minute map with Vientiane and Ubon as example points (verify against the current Map during implementation):

| Experiment | Map | Inflow data |
|---|---|---|
| `CTRL` | Base Map | none |
| `MASK` | upstream-masked overlay | none |
| `INFLOW-CSV` | same overlay | CSV |
| `INFLOW-NC` | same overlay | NetCDF |

Use CTRL `outflw` at the selected cells directly as the INFLOW Q. Do not require exact CTRL/INFLOW equality. Compare hydrographs and water budgets, and explain the confirmed reasons for differences in B1. Require CSV/NetCDF results for identical records to agree within a tolerance appropriate to their numeric precision. The learner creates and runs a modified-Q dataset; do not include a completed learner exercise dataset in the learner package.

Overall learning sequence: inspect/allocate points; create the upstream mask and overlay; run CTRL and extract Q; run MASK; run CSV and NetCDF inflow cases; compare the four reference experiments; then modify Q and compare again. Keep each activity's detailed contract, scripts, figures, and verification in its own later task. Tutorial runs are the integration/functional evidence for this feature; do not create a separate `gosh_test/` solely for it. Small focused tests are allowed. This approach is specific to this scheme, not a rule for every optional feature.

## D. Development and validation plan

| Phase | Scope | Default development level and focused evidence |
|---|---|---|
| 0 | Confirm specification and document design | Documentation only; complete here |
| 1 | Point validation/allocation, mask, combined scenario overlay | L1; invalid/duplicate/nested point checks, synthetic routing cases, current Mekong review, Base Map unchanged, bifurcation endpoint behavior |
| 2 | CTRL simulation; CSV standard and optional NetCDF dataset tools, splits, and hydrograph | Complete for representative Mekong case; VR-0316 and the DT-0269/VR-0317 follow-up cover full-`nextxy` CTRL, one-year hourly source, one-decimal CTRL CSV precision, standard CF calendar, CSV/NetCDF handoff, focused validation, and Figure |
| 3 | Fortran reader, time selection, channel injection and water accounting; GOSH interface | L1 components then L2 integration; fixed interval and restart/spin-up alignment, external-volume accounting once, zero/negative Q behavior, default-off behavior, Serial/OpenMP, explicit MPI rejection |
| 4 | Tutorial extension activities and reproducible outputs | L1 per activity; do only the checks needed for each deliverable |
| 5 | Cross-component tutorial comparison | L2; run four reference experiments, compare CSV/NC, inspect hydrographs and water budgets, then exercise learner Q modification |
| Release | Distribution/reproducibility qualification, if requested | L3 in a separate task |

Do not demand L3 qualification during exploratory component work. Add high-risk checks when routing topology, water accounting, time boundaries, or restart handling is touched. Tutorial execution demonstrates the configured workflow; it does not alone prove conservation or scientific equivalence.

## E. Implementation checks (not unresolved specification)

The following are checks required during later work; they do not reopen the confirmed contract:

Phase 1 map-preprocessing checks are complete for the representative two-point Mekong case: current NetCDF point allocation, both mask modes, required basin-group handling, invalid/out-of-range/duplicate/nested point input handling, combined NetCDF structure, upstream-mask agreement, active-link integrity, and unchanged Base Map. The existing bifprm runtime endpoint behavior and water-budget effects remain untested and belong to later integration work; see VR-0313.

Phase 2 dataset-preparation checks are complete for the representative Mekong CTRL case: a 2000 spin-up and 2001 target-year run produced 8760 hourly `outflw` means using the full Base Map `nextxy.nc`. Compared with `nextxy.nc`, `nextxy_noedge.nc` masks 3,113 edge-connected cells as `-9999`. Source interval-end labels are converted to interval-start labels; CTRL extraction rounds Q to 0.1 m³/s, while the generic CSV reader and CSV-to-NetCDF conversion do not impose that decimal rounding. NetCDF uses the model-compatible CF `standard` calendar. Focused tests and the regenerated hydrograph were reviewed; see [VR-0316](../research/records/validation_runs/VR-0316.md) and [VR-0317](../research/records/validation_runs/VR-0317.md). These checks do not test a Fortran inflow reader or prove hydrological accuracy.

1. Trace the current runoff input-target-time mechanism and align Fortran inflow updates at model step boundaries, including Restart and spin-up cases. The Phase 2 dataset time labels and generated CTRL source are verified; runtime record selection remains open for Phase 3.
2. Confirm the Fortran Reader's NetCDF CF time decoding, fixed-interval checks, file-split handoff, and model calendar are consistent. Python dataset preparation and split-boundary behavior are covered by Phase 2; Reader integration is not.
3. Verify `READ_BIFPARAM` filters links when one endpoint is excluded and confirm effects on discharge, output, and water-budget accounting. A crossing link is intentionally disabled; quantify/document its effect in the tutorial.
4. Ensure external Q is counted exactly once in global water-supply diagnostics while still entering the river only.
5. Verify Serial/OpenMP support and provide a clear MPI unsupported condition; no MPI implementation is in this scope.
6. Resolve implementation details such as NetCDF strings/dimension order and GOSH filename pattern using current v5 I/O conventions.
7. Recheck Vientiane/Ubon map indices and upstream areas on the current v5 Mekong Map; completed for the Phase 1 sample in DT-0265/VR-0313. Re-evaluate allocation when a different Base Map or coordinates are selected.

No Phase 0 decision remains blocked. These implementation checks must be recorded as evidence in the phase that performs them. No feature implementation or scientific/runtime validation was done in Phase 0. See [DT-0264](../research/records/DT-0264.md); the original legacy/source survey is retained in [DT-0263](../research/records/DT-0263.md).
