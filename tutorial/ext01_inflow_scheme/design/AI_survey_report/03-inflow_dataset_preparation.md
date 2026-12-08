# Step 3 — CTRL simulation and inflow dataset survey

## Inputs and scope

The representative case uses the Mekong 15-minute Base Map, the repository's
`repo-mek_1deg` daily NetCDF runoff, the Phase 1
[`inflow_points.csv`](../../inflow/vientiane_ubon/inflow_points.csv), and the
existing NetCDF-enabled v5 model. Vientiane is ID 1 at Fortran cell (52,69);
Ubon Ratchathani is ID 2 at (60,80). The points CSV's lat/lon are site/outlet
metadata, not the coordinate of the regular model cell center.

A Tutorial-local CTRL workflow ran 2000 as spin-up and 2001 as the target year.
Upstream inflow was disabled and the shared Base Map was used. Only the target
year's `outflw` was retained as the hourly source series.

## Time and output semantics

Inspection of the generated `o_outflw2001.nc` confirmed 8760 records,
`outflw(time,lat,lon)`, units `m3/s`, `cell_methods="time: mean"`, and CF
seconds since `2001-01-01 00:00`. Timestamps run from 2001-01-01 01:00 through
2002-01-01 00:00, representing hourly means stamped at interval end. The
inflow dataset retains the sampled values and labels the corresponding
interval starts: 2001-01-01 00:00 through 2001-12-31 23:00. No timezone
conversion, temporal interpolation, smoothing, or Q adjustment is applied.

## Results

The generated CSV has 8760 records and ID-keyed columns `Q1` and `Q2`. The
NetCDF has the same 8760 time labels, two point records, Float32 `inflow(time,
point)` in `m3/s`, CF `time_bounds`, and the point IDs/names/cells. All extracted
values are finite and nonnegative. Sample ranges are 174.052–21,957.611 m³/s
(Vientiane) and 0.223–4,548.760 m³/s (Ubon Ratchathani).

- ![f04 inflow hydrograph](../../figure/f04-inflow_hydrograph.png)
- The CSV values match the corresponding source NetCDF Float32 values exactly when compared as represented values.
- NetCDF Float32 values match CSV and source exactly; the summed absolute difference in hourly volume is 0 m³ for this conversion.
- The Figure shows the seasonal rise and recession at both selected cells. It is a CTRL-derived model input, not an observation or independent hydrological validation.

## Limits and handoff

This confirms one-year extraction and CSV/NetCDF representation for the configured
Mekong sample. It does not validate the physical accuracy of the CTRL, the
Fortran inflow reader, interval selection in an inflow run, Restart behavior,
water-budget accounting, bifurcation flux across the mask, or MASK/INFLOW
experiments. Those remain Phase 3 or later work. See the detailed commands and
checks in [`AI_work_report/03-inflow_dataset_preparation.md`](../AI_work_report/03-inflow_dataset_preparation.md)
and the reusable workflow in [`p03-inflow_dataset_preparation.md`](../development_prompts/p03-inflow_dataset_preparation.md).
