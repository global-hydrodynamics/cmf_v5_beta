# Reservoir Operation Scheme — Phase 3 Survey

**Task:** DT-0305
**Scope:** Legacy estimator, current Mekong inputs, and v5 tool contracts; no estimator outputs were generated during this survey.

## Scientific calculations to preserve

The reference implementation is `map/src/src_dam/script/p01_get_annualmax_mean.py` through `p04_complete_damcsv.py`; `map/src/src_dam/ReadMe.md` and `doc/Manual_ReservoirOperation_v420.docx` describe its workflow. The actual scripts define the numerical reference for the controlled port comparison.

1. **Annual discharge statistics (`p01`):** For each annual `outflw` file, take the daily series at the allocation cell. Annual mean is calculated separately for each year; long-term `Qn` is the unweighted mean of those annual means, floored to `1e-10 m3/s`. Annual maximum uses `scipy.signal.argrelmax` with `order=8*7` (56 days), selecting the greatest strict local peak. If no local peak is found, the overall annual maximum is used. It is therefore not equivalent to a plain annual maximum in general. The legacy program reads one file per simulation year; the file's final interval-end label on January 1 of the next year remains part of the preceding file/year.
2. **Return-period discharge (`p02`):** Fit a Gumbel distribution from L-moments. Sort the nonnegative annual maxima; use Weibull plotting positions (`alpha=0`), `L1=mean(x)`, `L2=2*b1-L1`, scale `L2/log(2)`, and location `L1-0.5772*scale`. Evaluate at exceedance return period 100 years (`p=0.99`). Legacy output is invalid if any annual value is at least `1e20`, all values are constant, or the estimate is not positive. A Q100 estimated from 30 annual maxima is a statistical extrapolation, not a reliability validation.
3. **Storage (`p03`):** Use GRSAD `3water_enh` surface area; drop rows with any missing field, then remove every `3water_enh` value occurring more than 12 times. Use the 75th percentile and maximum of the remaining area series. Scale the percentile area by `ReGeom`'s final area divided by the GRSAD maximum. Locate the corresponding storage on the ordered area-storage curve, using an exact-area mean or linear interpolation, then scale interpolated storage by `GRanD total capacity / final ReGeom storage`. Flood-control storage is total minus normal/use storage. Missing/short GRSAD or unavailable/one-point ReGeom is marked unusable by `p03`; `p04` applies the existing flood-storage fallback of 37% of total capacity for missing/sentinel storage.
4. **Final values and eligibility (`p04`):** `Qf` begins at `0.3*Q100`. If that is below `Qn`, use `0.4*Q100` when it reaches `Qn`; otherwise use `2*Qn`. The source manual says 110% of mean flow for the last branch, but the executable reference script uses 200%; this port follows the script, preserves the discrepancy in the report, and does not recalibrate it. Exclude `area_CaMa < MINUPAREA` and rows missing required numerical parameters. For cells with competing reservoirs, prefer greatest total storage, then greatest flood storage; do not infer downstream ordering from drainage area. The current Mekong allocation has nine duplicate-cell groups; final Q/storage ties must be evaluated from generated estimates and unresolved groups reported.

The v4 script writes a leading row-count line and positional output. The v5 deliverable is instead header-first, keyed by stable GRanD ID, with no count line, per the approved v5 design. This phase does not change the Fortran reader; Phase 4 must add the named-column interface.

## Current data and interface evidence

- Phase 2 provides `tutorial/ext03-reservoir_operation/out/naturalized/estimation/o_outflw1981.nc` through `o_outflw2010.nc`: 30 annual files and 10,957 daily records. Each has `outflw(time,lat,lon)`, float32, `m3/s`, on the Mekong 80 × 120 grid. Annual files are the temporal grouping; the final January 1 interval-end timestamp belongs to the preceding simulation year.
- `map/mekong_15min/GRanD_river.csv` has 244 river allocations, with `ID`, latitude/longitude, `area_CaMa`, one-based `ix`/`iy`, total capacity (`cap_mcm`), construction year, dam name, and river name. The global `GRanD_allocated.csv` contains all 244 IDs; use IDs, not row order, for joins. Current duplicate allocation groups contain 18 reservoirs across nine cells.
- The local GRSAD tree has per-ID `<ID>_intp` tables under `GRSAD/GRSAD_timeseries/`; Mekong allocation coverage is 242/244. Each inspected series has 418 monthly rows from March 1984 through December 2018 and fields `2cloud_pct`, `3water_enh`, `4water_noenh`, `5water_enh_raw`, `6water_noenh_raw`; area fields are km². Files are read directly and will not be modified.
- The local ReGeom tree stores per-ID curves under `ReGeom/Area_Strg_Dp/<ID>.csv`, with seven metadata rows followed by depth (m), area (km²), and storage (million m³). It covers 114/244 Mekong river allocations. No single-row curve occurs in this Mekong subset, but the implementation must handle that documented source case explicitly. Files are read directly and will not be modified.
- Existing external-data caveats remain: the local GRSAD inventory differs from its supplied README and its exact published edition is unmatched; its redistribution approval and ReGeom attribution are recorded in Phase 0/1 documentation.

## Reusable implementation plan

Implement four reusable Python CLIs under `map/tools/code/`: discharge statistics, Gumbel return-period flow, GRSAD/ReGeom storage estimates, and final parameter assembly. Add map-oriented Shell wrappers in `map/tools/script_reservoir/`; add Mekong path/configuration wrappers in `tutorial/ext03-reservoir_operation/`. Keep intermediate files in NetCDF/CSV under each workflow's output directory. The tutorial output is separate from the map-root `dam_params.csv` destination offered by the generic final wrapper.

Keep annual gridded NetCDF reads year-at-a-time. Carry stable IDs and explicit units in all intermediate data. Record estimate/fallback/exclusion reasons in diagnostic CSVs separate from the final model parameter columns. Preserve the existing scientific formulas and explicitly report unresolved tie groups rather than choosing by drainage area or file order.

## Survey limits

The survey establishes source-code behavior and local file contracts, not hydrological accuracy, reservoir operating performance, parameter calibration, or the scientific reliability of Q100. Full numerical comparison and actual Mekong parameter generation are part of DT-0305 validation.
