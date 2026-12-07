# Step 3 — Phase 2 follow-up work report

## Changes

- Changed only the Tutorial CTRL `CNEXTXY` setting to the full Base Map `nextxy.nc`; retained the upstream-inflow-disabled configuration and other simulation settings.
- Simplified rerun handling in `s03-ctrl_simulation.sh`: only files owned by its dedicated `out/CTRL/` workflow are removed before a fresh spin-up and target run. The shared Base Map, runoff, Tutorial overlay, and files outside that directory are untouched.
- CTRL extraction writes the standard CSV with one decimal place. The general CSV writer defaults to full-precision serialization, so generic CSV input is not rounded during read or CSV-to-NetCDF conversion. NetCDF retains its defined Float32 data type.
- Generated CF time values with `calendar="standard"` to match the model configuration (`LLEAPYR=.TRUE.`). No custom calendar framework or Fortran change was introduced.
- Changed s04, s05, and f04 to use `PYTHON_CMD="python3"`; activate the required environment before execution rather than relying on environment discovery.

## Commands and outputs

Commands were run from the repository root with its `.venv` on `PATH`:

```bash
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s03-ctrl_simulation.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s04-inflow_csv_setup.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s05-inflow_netcdf_setup.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/f04-inflow_hydrograph.sh
```

The regenerated namelists for 2000 and 2001 both point to `map/mekong_15min/nextxy.nc`. The existing NetCDF-enabled executable completed 2000 spin-up and the 2001 target year. The source `out/CTRL/o_outflw2001.nc` contains 8,760 hourly records and is Git-ignored by the Tutorial policy. Both interval-start CSV and NetCDF files were regenerated, as was `figure/f04-inflow_hydrograph.png`.

## Verification

- `nextxy.nc` and `nextxy_noedge.nc` have the same grid dimensions. Each of the `nextx` and `nexty` arrays differs at 3,113 cells; every differing value in `nextxy_noedge.nc` is `-9999`, identifying the edge-connected routing paths masked by the no-edge product.
- CSV has 8,760 records for two points, with interval-start labels from `2001-01-01T00:00` through `2001-12-31T23:00`; all written Q values have one decimal place. Ranges are 174.1–21,957.6 m³/s at Vientiane and 0.2–4,548.8 m³/s at Ubon Ratchathani.
- Compared with the source Float32 values at the configured Fortran cells (52,69) and (60,80), maximum absolute difference after decimal formatting was 0.0500000000002 m³/s (floating-point representation of the 0.05 rounding limit).
- NetCDF has 8,760 times, two points, Float32 `inflow(time,point)`, time bounds, and `calendar="standard"`. Values exactly match the CSV when represented as Float32; summed hourly-volume difference is 0.
- Seven focused inflow dataset unit tests passed. `bash -n` passed for s03/s04/s05/f04. The Figure was visually inspected and shows both full-year series with labels, interval-start axis, and m³/s units.
- `out/CTRL/` remains Git-ignored; only the small dataset, Figure, scripts, docs, and records are intended for version control.

## Remaining limits

No MASK/INFLOW simulation, Fortran inflow reader, restart-time selection, MPI path, bifurcation endpoint effect, water-budget integration, or scientific skill evaluation was performed. These remain Phase 3 or later work. The full-map CTRL configuration is now the Tutorial default; no quantitative comparison with the prior no-edge CTRL run is claimed.
