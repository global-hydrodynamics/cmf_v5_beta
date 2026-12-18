# Reservoir Operation Scheme — Phase 5 Work Report

**Task:** DT-0308  
**Validation:** VR-0354  
**Level:** L1; focused output-interface validation  
**Scientific risk:** Moderate for temporal aggregation and meaning of diagnostics

## Outcome

Replaced the maintained fixed-width `damtxt-YYYY.txt` writer with optional
reservoir-specific CSV and NetCDF diagnostics. Dedicated output is independent
of ordinary gridded output. The `&NDAMOUT` options are `LDAMCSV` (default
`.FALSE.`), `LDAMCDF` (default `.FALSE.`), `CDAMOUTDIR` (default `./`), and
`CDAMCSV_LAYOUT` (`COMBINED` by default, or `SEPARATE`). The Tutorial wrapper
enables both formats by default and exposes corresponding settings.

`reservoir_info.csv` holds stable GRanD IDs, names, locations, one-based map
indices, upstream area, capacities, input and effective Qn, Qf, construction
year, and map operability. `reservoir.nc` has shared reservoir/time dimensions,
static reservoir metadata, a time coordinate and interval bounds. CSV output is
either `reservoir_combined.csv` or five files (`reservoir_damsto.csv`,
`reservoir_daminf.csv`, `reservoir_damout.csv`, `reservoir_physin.csv`,
`reservoir_damact.csv`). The COMBINED layout is rejected when its time column
plus five fields per reservoir exceed Excel's 16,384-column limit.

`damsto` is a storage snapshot. `daminf` is the operation-scheme inflow
estimate; `damout` is the interval-mean release; `physin` is the separately
named interval-mean physical inflow used in reservoir water balance; `damact`
distinguishes inactive from active reservoirs. Inactive reservoirs use
`damact=0` and missing-value sentinels in their time-series fields;
unavailable/out-of-domain rows use `damact=-9999` and missing flux/storage
values. The reservoir storage account is initialized from the river/floodplain
storage in the dam cell, so reservoir `damsto` is not an additional volume to
sum with gridded `storge`.

Dedicated CSV and NetCDF output rejects MPI execution to prevent multiple
ranks from writing conflicting files. Ordinary gridded output and Restart
continue to use the existing model infrastructure in MPI mode. Dedicated
diagnostics remain disabled by default in general model runs.

## Validation performed

- Rebuilt `src_main/MAIN_cmf` with gfortran/OpenMP and NetCDF-Fortran.
- Ran the 2000 Mekong Yamazaki–Funato workflow to year end in both COMBINED
  and SEPARATE CSV layouts. Each produced 366 daily records and a readable
  2001-01-01 NetCDF Restart.
- Compared COMBINED and SEPARATE NetCDF output: 234 stable reservoir IDs and
  all five time-series variables were identical for 366 timestamps. Combined
  CSV values and Separate CSV ID ordering matched NetCDF. There were 231
  operable reservoirs; three terminal-cell rows were retained as unavailable.
- Ran a one-day simulation at six-hour output frequency. Four timestamps were
  2000-01-01 06:00, 12:00, 18:00, and 2000-01-02 00:00 UTC; bounds were four
  contiguous six-hour intervals ending at 86,400 seconds.
- Repeated the annual run with both dedicated diagnostics disabled. No
  `reservoir_*` time-series or static metadata files were created, while
  ordinary `outflw`, `rivdph`, gridded `damsto`/`daminf`, and the standard
  Restart were produced and validated.
- The Phase 4 two-day test already exercised the Hanazaki operation branch;
  this Phase 5 full-year format comparison used Yamazaki–Funato.

All run products were written under `/tmp/cmf_res_phase5*` and are not Git
artifacts. This verifies the output interfaces and model execution, not the
hydrological validity or calibration of either operation scheme. MPI behavior
for ordinary gridded outputs is not revalidated here; dedicated reservoir
diagnostics explicitly reject MPI.

## Files changed

- `src_main/cmf_ctrl_damout_mod.F90`
- `tutorial/ext03-reservoir_operation/s06-reservoir_simulation.sh`
- `tutorial/ext03-reservoir_operation/tutorial_design.md`
- `variable_table/reservoir_output_variables.csv`
- `variable_table/README.md`
- `docs/reservoir_operation_scheme_design.md`
- `docs/dev_status.md`

Phase 6 continuous activation, Restart equivalence, and MPI operation are
separate follow-on validation objectives.
