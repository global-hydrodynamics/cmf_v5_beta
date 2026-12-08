# Phase 4 — Daily Inflow Tutorial Experiment Work Report

## Changes

- Updated `s03-ctrl_simulation.sh` to regenerate a 2000 spin-up and 2001 target CTRL with daily `outflw,rivdph,pthflw`. The effective CTRL configuration has `LUPSINF=.FALSE.` and uses the full Base Map `nextxy.nc`.
- Updated `s04-inflow_csv_setup.sh` and `s05-inflow_netcdf_setup.sh` to use 24-hour SEQ input over `[2000-01-01, 2002-01-01)`. Updated `f04-inflow_hydrograph.sh` and its Python plot to show daily interval-start labels for 2001.
- Added separate `s06-mask_simulation.sh`, `s07-inflow_csv_simulation.sh`, and `s08-inflow_nc_simulation.sh`. Each clears only its own generated run products, cold-starts 2000, and uses its own 2001 Restart. Each emits daily `outflw`, `rivdph`, and `pthflw`.
- Added `metadata/04_comparison_stations.csv`, `f08-discharge_comparison.sh`, and `script/f08-discharge_comparison.py`. The configuration uses the existing allocated cells for Vientiane and Ubon, plus the verified downstream Stung Treng cell. The Python script writes the 2001 comparison CSV and a JSON summary alongside the three-panel Figure.
- Added [p05](../development_prompts/p05-daily_inflow_tutorial.md) and updated the Tutorial design, Scheme design status, Phase 3 runtime workflow's current interval example, and `inflow/README.md`. Historical Phase 2/3 Hourly records remain unchanged and are labeled as earlier evidence.

## Commands run

Using repository `.venv` for Python, with `CMF_V50_ROOT="$PWD"`:

```bash
bash tutorial/ext01_inflow_scheme/s03-ctrl_simulation.sh
bash tutorial/ext01_inflow_scheme/s04-inflow_csv_setup.sh
bash tutorial/ext01_inflow_scheme/s05-inflow_netcdf_setup.sh
bash tutorial/ext01_inflow_scheme/f04-inflow_hydrograph.sh
bash tutorial/ext01_inflow_scheme/s06-mask_simulation.sh
bash tutorial/ext01_inflow_scheme/s07-inflow_csv_simulation.sh
bash tutorial/ext01_inflow_scheme/s08-inflow_nc_simulation.sh
bash tutorial/ext01_inflow_scheme/f08-discharge_comparison.sh
```

The existing NetCDF-enabled `src_main/MAIN_cmf` was used; no new build was needed. Annual outputs, Restarts, copied executables, and logs remain under ignored `tutorial/ext01_inflow_scheme/out/`. The four experiment directories total approximately 639 MB locally and are not Git-tracked.

## Observed outputs and checks

- Each experiment completed both annual segments and produced `restart2001010100.nc` and `restart2002010100.nc` in its own output directory.
- For 2000 and 2001, all four experiments have 366 and 365 time records in each of the three expected output products. Units and `cell_methods` were checked: `outflw` m³/s interval mean, `rivdph` m snapshot, and `pthflw` m³/s interval mean.
- CTRL-derived CSV contains 731 point-pair records, from `2000-01-01T00:00` through `2001-12-31T00:00`, including leap day. Extracted Q agrees with rounded CTRL daily means at the configured Fortran cells. Values use one decimal place; timestamp labels alone shift back one day from source interval ends.
- The NetCDF inflow contains 731 records, CF `standard` calendar and 24-hour bounds. Conversion adds no decimal rounding.
- INFLOW-CSV and INFLOW-NC match exactly, including masks and values, for `outflw`, `rivdph`, and `pthflw` in both years. At the three comparison stations, the 2001 `outflw` arrays match exactly with 365 valid records each.
- The first comparison render used Tutorial02's older Vientiane cell `(51,69)` and exposed a fully masked series under the upstream overlay. It was corrected to the designated `inflow_points.csv` cell `(52,69)`; the regenerated plot contains 365 valid records for all three sites and each experiment. The actual model-cell center is recorded separately from the site's longitude in the station configuration.
- Stung Treng `(64,86)` is a valid Base Map and overlay cell. `nextxy` paths from the configured Vientiane and Ubon cells reach it in 33 and 12 links.
- Both Figures were inspected. The comparison legend was moved above the panel area; all panels share the 2001 represented-day axis. CSV/NC curves are distinguished by line style/markers without artificial displacement.
- Shell syntax, Python compilation, and `git diff --check` passed. The full eight-case Phase 3 format/partition matrix was not rerun; earlier Phase 3 evidence remains in VR-0318–VR-0320. Its interval setting now reads the Daily dataset at 24 hours.

## Limits

The comparison is exploratory. No observed discharge is plotted; no annual water-budget closure, parameter tuning, hydrological skill score, hourly reconstruction, or Phase 5 assessment was performed. The daily tutorial change does not remove generic hourly input support. Historical Phase 2/3 records continue to document the earlier hourly runs and tests.
