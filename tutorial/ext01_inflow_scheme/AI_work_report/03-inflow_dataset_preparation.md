# Step 3 — Work report

## Implementation

- Added `s03-ctrl_simulation.sh`, `s04-inflow_csv_setup.sh`,
  `s05-inflow_netcdf_setup.sh`, and `f04-inflow_hydrograph.sh`.
- Added reusable `inflow/tools/extract_inflow_csv.py`,
  `convert_inflow_csv_to_netcdf.py`, and the focused shared module
  `inflow_dataset_common.py`.
- Added the Tutorial renderer `script/f04-inflow_hydrograph.py`, the dataset
  README, the p03 workflow, and `inflow.csv`, `inflow.nc`, and the reviewed
  Figure 4. CTRL outputs remain in the Tutorial's ignored `out/` directory.
- Updated the Tutorial design, confirmed design implementation status,
  requirements row, status proposal, Survey Report, and research records.

## Run and data

Commands were run from the v5 repository root using its `.venv` environment
and `CMF_V50_ROOT="$PWD"`:

```bash
bash tutorial/ext01_inflow_scheme/s03-ctrl_simulation.sh
bash tutorial/ext01_inflow_scheme/s04-inflow_csv_setup.sh
bash tutorial/ext01_inflow_scheme/s05-inflow_netcdf_setup.sh
bash tutorial/ext01_inflow_scheme/f04-inflow_hydrograph.sh
```

`s03` used `map/mekong_15min/`, `inp/repo-mek_1deg/runoff2000.nc` and
`runoff2001.nc`, `inpmat_repo-mek_1deg.nc`, DT=600 s, Local Inertial,
floodplain and bifurcation enabled, and the Tutorial02 Default model settings.
2000 initialized the state and wrote a NetCDF Restart for 2001; 2001 produced
`out/CTRL/o_outflw2001.nc` with hourly `outflw`. It contains 8760 records,
131,339,316 bytes, with end-stamp CF labels from 2001-01-01 01:00 to
2002-01-01 00:00. Restart files were generated for 2001-01-01 and 2002-01-01.
The one-year output is ignored by Git.

`s04` sampled the CSV's Fortran 1-based indices (52,69) and (60,80). It wrote
8760 rows in `[2001-01-01T00:00, 2002-01-01T00:00)` interval-start labels.
The first attempt exposed an incorrect assumption that the point CSV coordinates
must equal regular grid-center axes. That comparison was removed: the confirmed
point coordinates are site/outlet metadata while the point indices select the
output cells. The CSV serializer uses 17 significant digits so source Float32
values survive decimal serialization without rounding.

`s05` wrote `inflow.nc` with `time=8760`, `point=2`, `inflow(time,point)`
Float32 m³/s, CF proleptic Gregorian time, `time_bounds`, point IDs/names/cells,
and available lat/lon/uparea. `inflow.csv` is 471,217 bytes; `inflow.nc` is
142,908 bytes; the Figure is 124,855 bytes. The dataset files and Figure are
small and Git-tracked by the Tutorial.

## Validation

- `bash -n` passed for all four Shells; Python AST syntax checks passed for all
  new Python programs and tests.
- Five focused tests passed, covering all SEQ/YEAR/MON/DAY CSV/NetCDF partition
  modes across year/month/day boundaries, ID-based Q mapping, CF bounds,
  optional metadata missing values, malformed time coverage, timezone rejection,
  and negative-Q rejection.
- The 8760-by-2 extracted CSV series matched the sampled source `outflw`
  elementwise with maximum absolute difference 0. The converted NetCDF Float32
  values also matched source exactly; integrated hourly-volume difference was
  0 m³. No sampled Q was negative.
- The PNG was visually inspected: both labeled panels cover the full 2001 year,
  use independent flow scales, and show continuous CTRL series with units.
- No Fortran source, Base Map, runoff data, Phase 1 overlay, or other Tutorial
  outputs were changed. The existing model executable was reused; it was not
  rebuilt.

## Limits and knowledge-gap review

L1 evidence is limited to the configured serial/OpenMP Mekong run and dataset
path. No Fortran inflow reader, MASK/INFLOW experiment, water-budget check,
Restart inflow record selection, MPI, or scientific validation was performed.
These are explicitly Phase 3 or later. No material new design gap was found;
the confirmed time contract was applied to the actual output.
