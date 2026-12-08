# Phase 3 — Inflow Runtime Survey

## Scope and inputs

The survey examined the Phase 0 contract, the Phase 1 `nextxy_inflow.nc` overlay, and the Phase 2 Vientiane/Ubon CSV and NetCDF datasets. The runtime is implemented in `src_main/cmf_ctrl_upsinf_mod.F90` and integrated with model control, channel routing, output diagnostics, and water-supply logging.

## Confirmed runtime contract

- `LUPSINF` is off by default; enabled runs configure `&NUPSINF` with format, partition, interval, data directory, point table when CSV, and prefix/suffix. `IFRQ_INF` defaults to 24 hours.
- CSV point metadata uses header names. Both CSV and NetCDF associate Q with points by positive point ID, not column/row order. NetCDF carries point IDs and cells in each file.
- CSV and NetCDF support `SEQ`, `YEAR`, `MON`, and `DAY`; filenames use an underscore before date tags. Only the active partition file is read into memory. Q records are fixed-interval means labelled by interval start; interpolation is not performed.
- Restart selects the record using the current model time. External Q enters the receiving river cell and is not folded into the regular runoff field or floodplain runoff partition. The `runoff` output diagnostic includes external supply; `runoffsub` does not. A separate external-supply volume is logged; routing-only `DERROR` is explicitly identified as excluding that supply.
- Serial and OpenMP are supported. MPI is not supported when inflow is enabled; the runtime has an explicit rejection path.

## Evidence boundary

Focused tests demonstrate execution and data/time consistency for the representative Mekong setup; see [VR-0318](../../../../research/records/validation_runs/VR-0318.md). They do not establish annual MASK/INFLOW response, the scientific effect of cut bifurcation links, hydrological accuracy, or full water-balance closure. Those belong to later phases.
