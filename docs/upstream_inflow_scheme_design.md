# Upstream Inflow Scheme — Legacy Survey and Confirmed v5 Design

**Design status:** Phase 0 specifications below were confirmed by the maintainer on 2026-12-08. They define intended behavior; they do not imply implementation or validation.

**Implementation and Tutorial status:** The maintainer considers development of the Upstream Inflow Scheme and its reference Tutorial complete for this stage. The scientific design, Map preprocessing, CSV/NetCDF tools, Fortran runtime, representative Mekong experiments and L1 validation, visualizations, Manual Design, explanatory schematics, and general-user Tutorial User Guide are complete. The User Guide's scientific and educational review is approved. Phase 1 point setup and Map preprocessing are recorded in [DT-0265](../research/records/DT-0265.md) and [VR-0313](../research/records/validation_runs/VR-0313.md), with follow-ups [DT-0266](../research/records/DT-0266.md)/[VR-0314](../research/records/validation_runs/VR-0314.md) and [DT-0267](../research/records/DT-0267.md)/[VR-0315](../research/records/validation_runs/VR-0315.md). Phase 2 CTRL execution and dataset preparation are recorded in [DT-0268](../research/records/DT-0268.md)/[VR-0316](../research/records/validation_runs/VR-0316.md) and the full-`nextxy.nc` follow-up [DT-0269](../research/records/DT-0269.md)/[VR-0317](../research/records/validation_runs/VR-0317.md). Phase 3 runtime and refinements are recorded in [DT-0270](../research/records/DT-0270.md)/[VR-0318](../research/records/validation_runs/VR-0318.md), [DT-0271](../research/records/DT-0271.md)/[VR-0319](../research/records/validation_runs/VR-0319.md), and [DT-0272](../research/records/DT-0272.md)/[VR-0320](../research/records/validation_runs/VR-0320.md). Phase 4 replaced the current Tutorial reference with 731 Daily SEQ records, retained generic Hourly runtime support, and completed four annual experiments plus initial hydrograph comparisons ([DT-0273](../research/records/DT-0273.md)/[VR-0321](../research/records/validation_runs/VR-0321.md)). These records remain the evidence for the representative validation scope. Tutorial package assembly/distribution validation, a learner-owned modified-Q activity, detailed network-wide flow analysis, detailed water-budget assessment and observational validation, and MPI runtime support are future independent work. They are not blockers to this development completion. No release validation is claimed.

This document preserves the legacy survey, states the confirmed v5 contract, and separates implementation checks from design decisions. The old implementation is historical evidence, not a requirement for binary or script compatibility.

## A. Legacy survey

### A1. Components and data path

The retained legacy documentation and preprocessing examples are archived in [`etc/legacy_migrated/upstream_inflow/`](../etc/legacy_migrated/upstream_inflow/). The maintained runtime module is [`cmf_ext_upsinf_mod.F90`](../src_main/cmf_ext_upsinf_mod.F90); it implements the current format-neutral interface summarized in B6 and detailed in [`inflow/README.md`](../inflow/README.md). Representative v5 workflows and current status are documented in the [Extension Tutorial](../tutorial/ext01_inflow_scheme/tutorial_design.md) and the [legacy archive index](../etc/legacy_migrated/README.md#upstream-inflow). The runtime applies external discharge at configured point cells while the scenario-local routing overlay is generated separately.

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

Each overlay is a single NetCDF map product containing `nextx`, `nexty`, and diagnostic `upst_mask`, with dimensions, coordinates, type, missing values, and attributes consistent with current v5 Map NetCDF conventions. The model reads `nextx`/`nexty`; the mask supports inspection and diagnostics. Record Base Map identity, mode, and point metadata in the overlay metadata. The Phase 1 implementation added this product to the current variable registry.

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

For the representative CTRL-derived Tutorial dataset, extraction writes CSV Q values to one decimal place (maximum decimal-rounding error 0.05 m³/s). This precision rule is specific to that extracted example; it does not constrain user-created CSV datasets. CSV readers and CSV-to-NetCDF conversion do not apply decimal-place rounding, and the implemented Fortran runtime consumes supplied values without such rounding. NetCDF represents Q using its declared Float32 type.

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

Keep `LUPSINF`, `NUPSINF`, and `IFRQ_INF`; the runtime replaces CSV-only `CINFCSV` with `CINFFMT`, `CINFREQ`, `CINFDIR`, `CINFPOINT`, `CINFPRE`, and `CINFSUF`. `IFRQ_INF` defaults to 24 hours. CSV uses the shared point table; NetCDF carries `point_id`, `ix`, and `iy` in each data file. `SEQ`, `YEAR`, `MON`, and `DAY` form the filenames shown above using an underscore before date tags. The current partition file is read into memory; records are selected by their CF/model-calendar interval start. Restart reselects the correct file/record from model time. The implemented GOSH/Namelist contract is documented in [inflow/README.md](../inflow/README.md) and evidenced by DT-0270/VR-0318.

The scheme is disabled by default. Serial and OpenMP are supported. An MPI build aborts clearly if the scheme is enabled; the MPI build/runtime rejection path is code-reviewed but not executed in the available validation environment. This decision applies to this feature, not all optional schemes.

## C. Extension Tutorial design outline

Formal directory: `tutorial/ext01_inflow_scheme/`; design document: [`tutorial_design.md`](../tutorial/ext01_inflow_scheme/tutorial_design.md); reviewed User Guide: [`README.md`](../tutorial/ext01_inflow_scheme/README.md). The confirmed specification, Map preprocessing, CSV/NetCDF dataset tools, fixed-interval Fortran runtime, representative Daily CTRL/MASK/INFLOW experiments, Manual Design, and User Guide are complete for this stage. The current Tutorial reference is Daily `SEQ`; the model runtime retains Hourly and other fixed intervals and all `SEQ`, `YEAR`, `MON`, and `DAY` partitions. The current example writes daily `outflw`, `rivdph`, and `pthflw`; CSV and NetCDF runs were numerically identical for these products in the tested case. Phase 4 results, limits, and the learner-owned Q-edit instructions are documented in DT-0273/VR-0321. Package assembly/distribution validation and additional learner or scientific activities remain future work.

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
| 2 | CTRL simulation; CSV standard and optional NetCDF dataset tools, splits, and hydrograph | Complete for representative Mekong case; VR-0316 and DT-0269/VR-0317 cover full-`nextxy` CTRL and data conventions; the Phase 2 example used hourly 2000 spin-up and 2001 target records; Phase 4 replaced the current tracked reference with Daily records |
| 3 | Fortran reader, time selection, channel injection and water accounting; GOSH interface | Complete for L1 functional scope; see DT-0270/VR-0318. All CSV/NetCDF × DAY/MON/YEAR/SEQ paths, default-off, input checks, restart selection, Serial/OpenMP and supply-volume diagnostics were exercised. MPI is explicitly rejected at runtime but MPI build/runtime was not available for execution. The Phase 4 tutorial experiments are recorded separately in DT-0273/VR-0321. |
| 4 | Daily Tutorial experiments and initial comparison | Complete for the representative Mekong case; see DT-0273/VR-0321. Four annual experiment runs, CSV/NC equivalence, and initial hydrographs were checked. |
| Future | Independent research, learner extensions, and package distribution | Not blockers: package assembly/distribution validation, learner-run modified-Q scenario, network-wide flow analysis, detailed water-budget assessment, observational validation, and MPI runtime support |
| Release | Distribution/reproducibility qualification, if requested | L3 in a separate task |

Do not demand L3 qualification during exploratory component work. Add high-risk checks when routing topology, water accounting, time boundaries, or restart handling is touched. Tutorial execution demonstrates the configured workflow; it does not alone prove conservation or scientific equivalence.

## E. Implementation checks (not unresolved specification)

The following are checks required during later work; they do not reopen the confirmed contract:

Phase 1 map-preprocessing checks are complete for the representative two-point Mekong case: current NetCDF point allocation, both mask modes, required basin-group handling, invalid/out-of-range/duplicate/nested point input handling, combined NetCDF structure, upstream-mask agreement, active-link integrity, and unchanged Base Map. The existing bifprm runtime endpoint behavior and water-budget effects remain untested and belong to later integration work; see VR-0313.

Phase 2 dataset-preparation checks are complete for the representative Mekong CTRL case: a 2000 spin-up and 2001 target-year run produced 8,784 and 8,760 hourly `outflw` means, respectively, using the full Base Map `nextxy.nc`; the original hourly annual series served as the matching inflow source at that time; Phase 4 replaced the current tracked reference with Daily records. Compared with `nextxy.nc`, `nextxy_noedge.nc` masks 3,113 edge-connected cells as `-9999`. Source interval-end labels are converted to interval-start labels; CTRL extraction rounds Q to 0.1 m³/s, while the generic CSV reader and CSV-to-NetCDF conversion do not impose that decimal rounding. NetCDF uses the model-compatible CF `standard` calendar. Focused tests and the regenerated hydrograph were reviewed; see [VR-0316](../research/records/validation_runs/VR-0316.md) and [VR-0317](../research/records/validation_runs/VR-0317.md). These checks do not prove hydrological accuracy.

Phase 3 L1 checks are complete for fixed-interval record selection, CF time reading, CSV and NetCDF partitions, restart continuation, point/Q ID mapping, default-off behavior, zero/negative discharge, adaptive-substep supply volume, `runoff` diagnostics, and a representative bifurcation-enabled map. See [DT-0270](../research/records/DT-0270.md) and [VR-0318](../research/records/validation_runs/VR-0318.md). These checks confirm functional behavior for the tested Mekong configuration; they are not annual MASK/INFLOW experiments or scientific validation.

A final localized review found that model `KMIN`/`KMINNEXT` are elapsed minutes from `YYYY0` January 1, while `INF_TIME` and `NOW_MIN` use absolute minutes in the selected CF calendar. Boundary checks therefore convert the step duration to the CF basis (`NOW_MIN + KMINNEXT - KMIN`) before comparing with the selected interval end. Restart-inside-interval, exact-end, and crossing behavior were rechecked at L1; see [DT-0272](../research/records/DT-0272.md) and [VR-0320](../research/records/validation_runs/VR-0320.md).

Phase 4 L1 evidence covers the 2000 spin-up/2001 runs, three daily output products, 731-record Daily Q data, and exact CSV/NetCDF output agreement for the tested experiment pair; see [VR-0321](../research/records/validation_runs/VR-0321.md). It does not establish annual water-budget closure, observational skill, or the quantitative effect of bifurcation flux across the routing cut. These are non-blocking future scientific assessments. The learner Q-edit instructions exist, but a learner-owned modified-Q run remains future work. The reviewed User Guide is complete; package assembly and distribution validation have not been performed. Recheck point allocation when a different Base Map or coordinates are selected.

No Phase 0 decision remains blocked. These implementation checks must be recorded as evidence in the phase that performs them. No feature implementation or scientific/runtime validation was done in Phase 0. See [DT-0264](../research/records/DT-0264.md); the original legacy/source survey is retained in [DT-0263](../research/records/DT-0263.md).
