# Step 3 — Phase 2 follow-up survey

## Confirmed routing-map difference

The CTRL workflow now selects the full Mekong Base Map product `map/mekong_15min/nextxy.nc`. The existing `nextxy_noedge.nc` was created by the regional-map edge-mask workflow: it sets routing links of paths connected to the outer two-cell border to `-9999`. Comparing the two products shows 3,113 differing cells in each of `nextx` and `nexty`; at all differing cells, the no-edge product contains `-9999`. This is a routing-topology distinction, not a different grid size or resolution. The CTRL therefore uses the complete Base Map network, while the separate inflow overlay remains a Tutorial product.

## Dataset conventions

The 2000 spin-up and 2001 hourly target simulation were rerun with upstream inflow disabled. The generated 2001 `outflw` has 8,760 hourly records. Its source timestamps label interval ends; the prepared dataset labels the corresponding interval starts from `2001-01-01T00:00` through `2001-12-31T23:00`.

Only the CTRL extraction step writes Q values to one decimal place in `inflow.csv`. Rounding has a maximum theoretical error of 0.05 m³/s. The generic CSV reader and CSV-to-NetCDF conversion do not impose decimal-place rounding, so user-supplied CSV precision is retained up to the NetCDF Float32 storage representation. The output NetCDF time coordinate declares CF `calendar="standard"`, consistent with the model's `LLEAPYR=.TRUE.` configuration. This uses the standard calendar implementation already supported by the model; no custom calendar handling was added.

## Result and limits

The regenerated CSV and NetCDF each contain 8,760 records for Vientiane and Ubon Ratchathani. The rounded CSV differs from source Float32 values by at most 0.05 m³/s within floating-point representation; the NetCDF values exactly match the CSV after Float32 storage, and their summed hourly-volume difference is zero. The regenerated hydrograph was visually inspected.

This survey confirms the configured CTRL and dataset handoff only. It does not validate the Fortran inflow reader, MASK/INFLOW behavior, water-budget accounting, Restart selection during an inflow run, or hydrological accuracy. Detailed commands and validation evidence are in the [work report](../AI_work_report/03-phase2_followup.md) and [VR-0317](../../../../research/records/validation_runs/VR-0317.md).
