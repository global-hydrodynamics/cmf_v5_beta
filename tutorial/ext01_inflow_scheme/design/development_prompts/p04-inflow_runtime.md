# p04 — Upstream Inflow Runtime Integration

## Workflow Summary

| Item | Description |
|---|---|
| Inputs | A scenario-local `nextxy_inflow.nc`, matching remaining Base Map products, point metadata and fixed-interval CSV or NetCDF Q data |
| Tasks | Configure the supported `NUPSINF` interface; run a representative model period; inspect input selection, runtime diagnostics, output handoff, and failures |
| Outputs | Reproducible GOSH/Namelist settings, model output and logs in the Tutorial's ignored run directory, and a concise record of configuration and limitations |
| Scope | Phase 3 runtime exercise only; annual Tutorial experiments are documented in [p05](p05-daily_inflow_tutorial.md); deeper scientific assessment remains later work |

## Purpose

This workflow connects the scenario map and external discharge dataset to the CaMa-Flood Fortran runtime. It teaches how format, partition, interval, point metadata, model time, and map selection fit together. A successful run demonstrates that the configured interface executes; it does not establish hydrological validity.

## Human instructions

Provide the input dataset directory, format, partition mode, model period, selected overlay and matching Base Map directory. The representative Mekong data live under `inflow/vientiane_ubon/`; the processed routing overlay is under `map/vientiane_ubon/`. Do not substitute another event's cells or routing Map without rechecking point allocations. Short periods are sufficient for interface troubleshooting.

The scheme is opt-in. The default model behavior remains unchanged when `LUPSINF=.FALSE.`. The runtime supports Serial and OpenMP; enabled inflow is explicitly unsupported in MPI builds.

## Example AI agent prompt

> Implement or exercise the Upstream Inflow Scheme runtime for the specified CaMa-Flood map and dataset. First inspect the confirmed contract in `docs/upstream_inflow_scheme_design.md`, the dataset schema in `inflow/README.md`, the Tutorial's point/map preparation outputs, and the existing GOSH/Namelist conventions.
>
> 1. Configure `LUPSINF=.TRUE.` and `&NUPSINF` with `CINFFMT`, `CINFREQ`, `IFRQ_INF`, `CINFDIR`, `CINFPOINT` (CSV only), `CINFPRE`, and `CINFSUF`. The interval is fixed; timestamps denote interval starts; Q is held constant and is not interpolated. The default `IFRQ_INF` is 24 h, matching the current Daily Tutorial dataset; other fixed intervals, including hourly input, remain supported.
> 2. Select matching Map products. Use the scenario `nextxy_inflow.nc` for routing and the other products from its Base Map. Do not alter the shared Base Map. Keep the scheme disabled unless explicitly configured.
> 3. Run a representative bounded period and preserve logs/output in the workflow-owned ignored run directory. Test only the configured format and partition unless the task explicitly asks for matrix coverage.
> 4. Check that the dataset covers the run period, point IDs map to the configured cells, time/calendar/interval are accepted, and external Q appears at the inflow cells. Check the distinct supply diagnostic and the `runoff` output semantics. Do not interpret the routing-only `DERROR` as including external supply.
> 5. If Restart behavior is in scope, compare a continuous short run with a restart-resumed run at a date boundary and, if practical, inside a Q interval. State forcing-cadence constraints separately from inflow-reader behavior.
> 6. Record exact settings, files, commands, observed results, and remaining uncertainty in the Survey/Work and research validation records. Do not claim scientific accuracy from execution success.
>
> Do not begin annual MASK/INFLOW comparison, tune parameters, or alter the inflow scientific formulation unless separately authorized.

## Runtime configuration example

CSV daily sequential dataset:

```text
LUPSINF = .TRUE.
&NUPSINF
 CINFFMT = "CSV"
 CINFREQ = "SEQ"
 IFRQ_INF = 24
 CINFDIR = "/path/to/inflow/vientiane_ubon/"
 CINFPOINT = "inflow_points.csv"
 CINFPRE = "inflow"
 CINFSUF = ".csv"
/
```

For NetCDF, use `CINFFMT="NC"`, `CINFSUF=".nc"`; each NetCDF partition contains its point metadata, so `CINFPOINT` is not used. Filenames are `inflow.nc`, `inflow_YYYY.nc`, `inflow_YYYYMM.nc`, or `inflow_YYYYMMDD.nc` according to `CINFREQ`. The full interface and time rules are in the [design specification](../../../../docs/upstream_inflow_scheme_design.md) and [dataset README](../../../../inflow/README.md).

## Focused developer runtime matrix

To reproduce the compact L1 format/partition check after building `src_main/MAIN_cmf`, run `.venv/bin/python tutorial/ext01_inflow_scheme/design/phase3_runtime_matrix.py` from the repository root. It reads the current two-year Daily CSV, selects a four-day window across the 2000/2001 boundary, and runs CSV and NetCDF with `SEQ`, `YEAR`, `MON`, and `DAY` at the matching 24-hour interval; it compares `outflw` and `runoff` exactly against CSV/SEQ. The runner creates all fixtures and model outputs in a temporary directory and removes them on exit. It also checks rejection of invalid NetCDF units and a populated `missing_value`. To compare the current CSV/SEQ case with a separately built pre-change executable, pass `--reference-model /path/to/MAIN_cmf`. This is a focused runtime check, not annual scenario or hydrological validation; details and the observed run are in [VR-0319](../../../../research/records/validation_runs/VR-0319.md).

## Human review and completion

Review is recommended for scientific interpretation and map/data compatibility. A missing or malformed input remains a normal execution error. The result record must distinguish a completed run from a validated scientific conclusion.

The completed runtime's focused code-quality and reproducibility follow-up is documented in [p04b](p04b-inflow_runtime_refinement.md). It refines the Phase 3 reader without changing this workflow's runtime contract.
