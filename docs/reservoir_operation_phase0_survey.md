# Reservoir Operation Refactoring — Phase 0 Survey

**Milestone:** CaMa-Flood v5 beta04
**Branch surveyed:** `feature/package-builder`
**Survey date:** 2026-12-18
**Scope:** Read-only source, documentation, and locally available data inspection. No source/data edits, conversions, simulation, build, or tests were performed.

## 1. Executive findings

CaMa-Flood v5 already contains the reservoir operation algorithm, parameter reader, standard gridded outputs for `damsto` and `daminf`, and reservoir storage in the standard Restart. Phase 0 therefore recommends preserving the scientific routine and modernizing its interfaces and workflow around it.

The largest gaps are the legacy count-prefixed parameter file and fixed-width TXT diagnostics; the parameter-preparation workflow still assumes Binary daily discharge and emits undocumented Binary intermediates; active v5 examples disable reservoir operation. The approved directory and data plan can be implemented without moving global reservoir data into map-resolution folders.

Local GRSAD and ReGeom data are present and excluded from Git. They can be inspected without downloading. Their identifiers correspond directly to the GRanD ID convention, but the local GRSAD release and its internal README disagree on inventory counts, so its exact provenance and redistribution eligibility must be tied to the actual files before publication.

## 2. Evidence boundary and sources

Source findings below come from the current v5 files, the preserved v4 workflow and manual, and local dataset metadata. Static inspection is not runtime evidence. This survey does not claim that a reservoir simulation, model build, CSV reader, NetCDF writer, MPI run, or scientific estimate was executed.

Principal sources:

- `src_main/cmf_ctrl_damout_mod.F90`
- `src_main/cmf_ctrl_output_mod.F90`, `src_main/cmf_ctrl_restart_mod.F90`, `src_main/cmf_calc_diag_mod.F90`, `src_main/cmf_drv_advance_mod.F90`
- `map/src/src_dam/ReadMe.md`, `s00-link.sh`, `s01-calc_damparam.sh`, `script/p01_*`–`p04_*`
- `map/tools/code/allocate_dam.py`, `map/tools/script_params/t02-alloc_dams.sh`
- `gosh_test/legacy/test6-reservoir_glb15min.sh`, `gosh_test/legacy/options_full.sh`; current `gosh_test/mek01-default_run.sh` and `mek02-2year_netcdf.sh`
- `variable_table/output_variables.csv`, `restart_variables.csv`
- `doc/Manual_ReservoirOperation_v420.docx`
- Local files below `map/data/reservoir/`, `map/data/GRanD_allocated.csv`, and `map/data/GRanD_alloc+Mekong.csv`

## 3. Current data and tracking status

### 3.1 Local datasets

The actual local inventory is:

| Dataset | Local contents inspected | Size / count | Identifiers and coverage |
|---|---|---:|---|
| GRSAD | `GRSAD_timeseries/` with `*_intp` text files, a `.tgz` archive, `tmp/`, a README, one Python script, and five PNG figures | 562 MB; 7,246 time-series files and 7,246 files in `tmp/` | File names encode GRanD IDs, from 1 to 7,320 with gaps. Every time-series file inspected has 418 monthly rows from 1984-03-01 to 2018-12-01. |
| ReGeom | `Area_Strg_Dp/<GRanD_ID>.csv`, `ReGeomData_WOW_V1.csv`, `ReGeomData_WOW_V1.xlsx`, and `Readme.txt` | 63 MB; 6,824 curve CSVs | Curve IDs 1–6,824. Per-file metadata identifies the GRanD ID, name, geometry approximation, dimensions, mean depth, and dam height. |

GRSAD tab-separated time-series columns in the local files are `1month`, `2cloud_pct`, `3water_enh`, `4water_noenh`, `5water_enh_raw`, and `6water_noenh_raw`. Dates are ISO strings, not Excel serial dates as the local README says. The README describes the water-area fields in km². The cloud field values observed range from 0 to 1 despite the `pct` name and README wording “percentage”; treat its precise interpretation as unresolved. Missing monthly observations are blank in all five non-date columns, not a numeric sentinel. The old v4 estimator uses the enhanced interpolated area, `3water_enh`, and its `dropna()` drops rows if any field is blank. The estimator also filters repeated values using a legacy heuristic. These are preserved behaviors pending scientific review.

The archive named `GRSAD_area_time_series_v2_1984-2018.tgz` contains 7,246 `*_intp` members. The README describes 6,817 reservoirs, which does not match this archive or local extracted series count. The archive’s recorded filesystem metadata is from 2020. The `tmp/` directory has the same 7,246 numeric IDs as `GRSAD_timeseries/`; three sample pairs compared byte-for-byte equal, but a complete content comparison was not run. Leave `tmp/` untouched; confirm whether it is a redundant working copy before deciding package selection.

ReGeom individual files have seven metadata lines followed by a three-column curve header and rows. Column names/units are `Depth(m)`, `Area(skm)`, and `Storage(mcm)`: metres, square kilometres, and million cubic metres. Local README defines the workbook’s static fields, including GRanD ID, geometry shape, estimated total storage/surface area, and GRanD comparison values. The 6,824 curve files have consistent headers; a read-only scan found 1–3,400 data rows per curve, no nonnumeric/blank curve values, and no decreases in depth, area, or storage. Some one-row curves require explicit handling in later preprocessing. Missing curves are represented by an absent per-ID file, not a sentinel row.

The local ReGeom files are consistent with the published ReGeom v1.0.0 inventory (6,824 reservoirs); the source record specifies CC BY 4.0 and should be cited/attributed in the package ([Zenodo record](https://zenodo.org/records/1322884)). The local README identifies the same ReGeomData_WOW_V1 product and paper. The local GRSAD tree names a v2 archive, whereas the maintainer-provided v3 DOI/license identification refers to a different stated release. Do not infer that the v3 license metadata alone proves the provenance or redistribution status of these v2-named local files. Confirm the precise source/version and terms for this local copy before external distribution ([Texas Data Repository identifier](https://doi.org/10.18738/T8/DF80WG)).

### 3.2 GRanD identifier correspondence

The GRSAD local README states that each time-series filename is the GRanD ID; ReGeom curve headers state “GRanD ID.” Counts matched against the currently tracked GRanD allocation CSVs:

| File | Rows / unique IDs | IDs with GRSAD | IDs with ReGeom | IDs with both |
|---|---:|---:|---:|---:|
| `map/data/GRanD_allocated.csv` | 7,320 / 7,320 | 7,246 | 6,824 | 6,815 |
| `map/data/GRanD_alloc+Mekong.csv` | 7,325 / 7,325 | 7,246 | 6,824 | 6,815 |

Within these tables, 74 IDs have no local GRSAD file, 496 have no local ReGeom curve, 431 have GRSAD but no ReGeom, and 9 have ReGeom but no GRSAD. These are file-presence relationships, not proof that an ID is scientifically valid or that missing data should be imputed. The existing GRanD-derived allocation CSVs are Git-tracked; KG-0013 records maintainer confirmation of redistribution for `GRanD_allocated.csv` and the broader tracking policy. It does not grant permission for the source GRanD database.

### 3.3 Git and package policy

Root `.gitignore` contains `/map/data/*`; both local dataset directories are ignored by this broad rule, and `git ls-files map/data/reservoir` returned no tracked files. Do not add either data tree to Git. A tracked dataset README requires a narrow exception for that documentation and its directory ancestors, while keeping `GRSAD/` and `ReGeom/` ignored. Current `package/package_data.csv` has no reservoir dataset row. It is the authoritative selection catalog; the external Package Additional Data store is separately maintained and was not changed. The next data-management implementation should add explicit directory-level selection for these global shared datasets, record each source/license separately, exclude incidental OS metadata, and must not accidentally import local dataset binaries into Git.

The user-approved placement is `map/data/reservoir/`, independent of map resolution. Use the local datasets as historical v4 workflow references; do not replace them with a newer public edition during this project. Keep data documentation and package selection metadata Git-managed.

## 4. Existing workflow and scientific contracts

### 4.1 v4 parameter preparation

The preserved workflow in `map/src/src_dam/` currently performs:

1. `p01_get_annualmax_mean.py`: reads yearly `outflwYYYY.bin` as float32 grids; gathers dam-cell daily series; computes annual mean discharge and a one-per-year maximum based on local maxima (`argrelmax` order 56), falling back to the annual absolute maximum if none are found.
2. `p02_get_100yrDischarge.py`: estimates a Gumbel return level from the annual maxima using Weibull plotting positions and L-moments. The sample README says 2000–2001 is only a script smoke sample and recommends over 30 years.
3. `p03_est_fldsto_surfacearea.py`: selects the 75th percentile of GRSAD enhanced interpolated area as normal-level area, scales it against the final ReGeom area, interpolates the corresponding storage, scales to the GRanD capacity, and derives flood-control storage as total minus normal storage.
4. `p04_complete_damcsv.py`: starts with Qf=0.3×Q100; if Qf<Qn it tries 0.4×Q100 when that reaches Qn, otherwise 2×Qn. Missing/invalid storage estimates fall back to 37% of total capacity for flood storage. It filters by drainage area and removes smaller dams sharing an `(ix,iy)` cell by maximum capacity, then maximum flood storage as tie-break.
5. `s01-calc_damparam.sh`: prepends a count line and writes the result as `dam_param.csv`, although the model’s default `CDAMFILE` is `./dam_params.csv`.

Temporary annual arrays and the 100-year return-level arrays are plain Binary. The final table is comma-separated but begins with a dam count, then a header. This is the legacy format intentionally replaced by the approved header-first format. The listed formulas, thresholds, fallback, and duplicate-cell selection are behavior to preserve through refactoring; this survey does not validate their scientific adequacy. For short naturalized records, a 100-year extrapolation remains uncertain.

### 4.2 Existing v5 functionality

- `map/tools/code/allocate_dam.py` is the maintained v5 allocation tool; `map/tools/script_params/t02-alloc_dams.sh` is the current wrapper. It accepts the preallocated GRanD CSV and creates separate river/small/error allocation CSVs. This is distinct from the subsequent runoff-statistics and storage-parameter estimation workflow.
- `CMF_CTRL_DAMOUT_MOD` remains implemented. `LDAMOUT` enables the feature; `NDAMOUT` reads `CDAMFILE`, `LDAMTXT`, `LDAMH22`, `LDAMYBY`, and `LiVnorm`. Defaults are `./dam_params.csv`, TXT enabled, Hanazaki 2022 disabled (the Yamazaki–Funato branch enabled), Year-by-Year disabled, and normal-volume initialization disabled.
- The current parameter reader first reads a count line, skips a header, then reads fields in fixed order. Storage columns in million m³ are converted to m³; Qn/Qf are m³/s; DamIX/DamIY are one-based grid indices. Internal sequence indices are computed after mapping and must never be exported as stable external IDs.
- Both operation schemes (Hanazaki et al. 2022 and Yamazaki–Funato) are present. Preserve their calculations, thresholds, outflow limiting, upstream kinematic-flow treatment, bifurcation suppression near dams, and water-balance correction.
- The standard output registry already includes gridded `damsto` (snapshot, m³) and `daminf` (interval mean, m³/s). `damout` is absent. The ordinary output writer routes these through map-grid arrays, so reservoir-only fields need explicit non-grid scope; they must not be treated as ordinary gridded variables.
- The dedicated `damtxt-YYYY.txt` writer runs only at standard output events. It writes storage and instantaneous inflow/outflow, unlike interval-mean standard diagnostics. The WRTE inflow is `P2DAMINF`, assembled from local runoff and previous-step upstream discharge used by the scheme; the reservoir water-balance routine separately forms inflow from `D2RIVINF + D2FLDINF + D2RUNOFF`. Do not conflate those two definitions. Restart already writes and reads `damsto` when reservoir operation is enabled.

Current maintained GOSH and Tutorial examples set `LDAMOUT=.FALSE.`; a reservoir-enabled example remains in `gosh_test/legacy/`. It is evidence of historical configuration, not proof of current v5 runtime behavior. No simulation/build was run.

## 5. Material compatibility findings

### Year-by-Year

`CMF_DAMOUT_INIT` sets `DamStat`, reservoir masks, and capacity adjustments using `ISYYYY` during initialization. The source inspection finds no subsequent construction-year transition routine. Thus a continuous multi-year run that crosses a listed construction year is not established to activate that reservoir at the year boundary; yearly restart/reinitialization does reevaluate the year. Any continuous-run implementation must explicitly reconcile storage, water balance, masks, and upstream-cell behavior with the historical annual-restart path and `LiVnorm`. This is a source-level finding, not a runtime reproduction.

### MPI

Each MPI process loads the parameter table and uses its local `I2VECTOR` to derive local dam ownership and sequence indices. The dam operation loops use local map sequence ranges. The dedicated TXT writer has no visible gather/ownership-aware output path and opens the same `damtxt-YYYY.txt` name; no reservoir-specific MPI gathering was found in the reviewed module. Cross-partition upstream cells, cascades, inflow communication, water-balance reduction, and output ownership therefore remain unproven and may be unsafe. Do not claim MPI reservoir support from the present source inspection. Do not redesign GEDATSU; defer or clearly reject unsupported MPI reservoir operation until a bounded ownership/communication path and evidence are approved.

### Multiple dams per model cell

The estimator removes the smaller total-capacity dam, using flood storage to break a capacity tie. If both tie-break values are also equal, the code does not select one and may retain duplicates. Preserve existing selection now; resolve a deterministic tie policy before changing scientific selection or claiming one-reservoir-per-cell output.

## 6. Implementation blockers and open questions

1. **Package redistribution/version gate:** Exact local GRSAD version, provenance, license match and README discrepancy; confirm before package release. ReGeom v1.0.0 is identifiable as CC BY 4.0 and requires attribution. The processed `GRanD_allocated.csv` redistribution permission is already maintainer-confirmed in KG-0013.
2. **Continuous Year-by-Year activation:** Source suggests annual restart is the established path. Decide whether to support continuous crossing now or document annual restart as the supported behavior; maintain water balance.
3. **MPI ownership and output:** Confirm the desired minimal supported behavior. First target serial/OpenMP; consider current MPI only if the fixes are narrow. Reservoir-only outputs need not support MPI in this development stage, per approved scope.
4. **Output variable semantics:** Use storage snapshots and interval-mean inflow/outflow for new output. Keep the operation inflow definition separate from the mass-balance inflow. Decide one reservoir dimension/identifier scheme and a registry boundary distinct from grid fields.
5. **Allocation ties:** The fully tied same-cell case is not resolved by present selection code. Preserve current behavior pending an explicit decision.
6. **GRSAD internal README:** Date representation, “6,817” count, cloud-field scale/units, and current local v2 archive count conflict. Treat observed files as the Phase 0 reference; do not normalize or infer values.

## 7. Recommended implementation architecture

Use one global ancillary-data home `map/data/reservoir/`; keep map-specific allocated dam and final parameter products with their map. Consolidate reusable parameter-estimation recipes under `map/tools/script_reservoir/`; move the allocation wrapper there as approved, while retaining the shared `allocate_dam.py` implementation and following the standard Shell wrapper conventions.

Naturalized discharge processing should consume standard daily NetCDF `outflw` through an explicit existing I/O helper rather than requiring a custom output or writing undocumented Binary intermediates. Preserve p01–p04 formulas and fallbacks. Use header-first `dam_params.csv`, no count line, map-cell IX/IY fields, and external GRanD ID. Keep construction year optional for non-Year-by-Year runs but required and validated if `LDAMYBY` is enabled.

Keep ordinary map-grid `damsto`/`daminf` registry entries distinct from the reservoir-only record layout. For reservoir-specific output, define one `dam` dimension with stable `grand_id` coordinate, time, per-dam attributes, snapshot storage and interval-mean flows. Use the existing standard output and Restart timing/segmentation where possible. For CSV, a per-variable time-by-reservoir table plus a static reservoir-attributes table is preferable to one row per reservoir-time for global Excel use; confirm file segmentation and Excel-size scope in Phase 5. Keep scientific operation routine separate from output serialization. Defer continuous Year-by-Year and MPI until explicitly specified and tested.

## References

- [ReGeom v1.0.0 Zenodo record, including CC BY 4.0 metadata](https://zenodo.org/records/1322884)
- [GRSAD Texas Data Repository identifier](https://doi.org/10.18738/T8/DF80WG)
- [KG-0013: GRanD allocation provenance and redistribution scope](../research/records/knowledge_gaps/KG-0013.md)
- [Map parameter migration plan](map_params_migration_plan.md)
- [Package Additional Data policy](../package/PACKAGE_DATA_README.md)
