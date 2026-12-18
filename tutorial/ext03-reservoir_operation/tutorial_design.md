# ext03 — Reservoir Operation Scheme: Tutorial Design

**Status:** Phase 2 annual naturalized-flow workflow implemented; the full tutorial is not yet complete.

## Purpose

This Extension Tutorial will document a reproducible reservoir-operation research workflow: allocate reservoirs to a model map, prepare long-term naturalized discharge, estimate reservoir parameters, run operation experiments, and compare results. Phase 2 prepares only naturalized discharge. It does not estimate parameters or enable reservoir operation.

## Phase 2 experiment

| Item | Specification |
| --- | --- |
| Map | `map/mekong_15min`, individual NetCDF products |
| Runoff | Repository-tracked `inp/repo-mek_1deg/` annual NetCDF files |
| Runoff coverage | 1979-01-01 through 2010-12-31 (32 calendar years; 11,688 daily records) |
| Model grid / input grid | Mekong 80 × 120 at 15 arc-seconds / 20 × 30 at 1 degree |
| Mapping metadata | `map/mekong_15min/inpmat_repo-mek_1deg.nc` and `diminfo_repo-mek_1deg.nml` |
| Runoff variable | float32 `runoff(time, latitude, longitude)`, `mm day-1`; `DROFUNIT=86400000` converts to m/s |
| Time metadata | Annual NetCDF, daily CF time coordinate and midnight-to-midnight bounds; `proleptic_gregorian` calendar |
| Execution | Non-MPI, OpenMP, 4 threads by default; `LDAMOUT=.FALSE.` |
| Model output | Daily gridded NetCDF `outflw` only, units `m3/s` |
| Restart | Standard NetCDF final Restart at each annual boundary |

The forcing dataset has 20 longitude centers (90.5–109.5°E) and 30 descending latitude centers (34.5–5.5°N), bounded by 90–110°E and 5–35°N. Each year is stored as `runoffYYYY.nc`; leap years contain 366 daily intervals. Missing values use `-999`. The data are an existing repository sample and are not modified by this workflow.

The corresponding Mekong mapping pair is used without modification. Its DIMINFO describes the 80 × 120 model grid and the 20 × 30 runoff grid; the NetCDF matrix contains four source weights per model cell in `inpx`, `inpy`, and `inpa`.

## Periods and annual continuity

The available record supports the planned 32-year naturalized simulation. Defaults are 1979–2010, with 1979–1980 as spin-up and 1981–2010 as the 30-year interval retained for later discharge-statistics work. This is a data-coverage plan, not a claim that the full simulation has been run or that any estimator or return-period result has been scientifically validated.

Each model run starts at January 1 00:00 and ends exclusively at January 1 of the next year. From the second year onward, it reads the previous year's final NetCDF Restart. Daily model outputs are labeled at interval ends; therefore output for leap year 2000 has 366 records labeled 2000-01-02 through 2001-01-01. The annual input files use CF bounds to represent their daily intervals.

The first year, spin-up end, estimation start, and last year can be configured in the Shell script. A short functional validation used 2000 as spin-up and 2001 as a separate one-year output interval. That two-year run tests annual NetCDF forcing and Restart continuity only; it is not the planned long-term data product.

## Execution, ownership, and resumption

Run from any directory after setting `CMF_V50_ROOT`:

```sh
# Full configured 1979–2010 naturalized simulation.
sh "$CMF_V50_ROOT/tutorial/ext03-reservoir_operation/s01-naturalized_simulation.sh"

# Continue a matching run after an interruption.
RUN_MODE=resume sh "$CMF_V50_ROOT/tutorial/ext03-reservoir_operation/s01-naturalized_simulation.sh"

# Focused 2000–2001 workflow check in a separate output root.
RUN_MODE=fresh FIRST_YEAR=2000 SPINUP_END_YEAR=2000 ESTIMATION_START_YEAR=2001 LAST_YEAR=2001 \
  RUN_ROOT="$CMF_V50_ROOT/tutorial/ext03-reservoir_operation/out/smoke_repo-mek_2000_2001" \
  sh "$CMF_V50_ROOT/tutorial/ext03-reservoir_operation/s01-naturalized_simulation.sh"
```

`RUN_MODE=fresh` refuses a nonempty output root and never deletes or replaces prior products. `RUN_MODE=resume` requires a saved run configuration matching the map, forcing path, year range, OpenMP count, and executable. Each year has its own working directory, namelist, model log, runtime note, and completion marker. Marked years are revalidated before they are skipped; partial or unmarked products are rejected rather than overwritten.

The default output root is `out/naturalized/`, with this layout:

```text
out/naturalized/
  run_config.txt
  spinup/o_outflw1979.nc ... o_outflw1980.nc
  estimation/o_outflw1981.nc ... o_outflw2010.nc
  restart/restart1980010100.nc ... restart2011010100.nc
  runs/YYYY/{input_cmf_YYYY.nam,console_YYYY.log,log_CaMa_YYYY.txt,year.complete,...}
```

The workflow requires the existing NetCDF-enabled `src_main/MAIN_cmf`, the Mekong map/mapping files, annual NetCDF files for the selected years, and Python with `netCDF4` for forcing and product checks. It does not build the model, download/regenerate runoff, modify shared inputs, or automatically launch the 32-year simulation during validation.

## Later tutorial phases

Phase 2 prepares ordinary daily `outflw` data for later sampling at allocated reservoir cells. Parameter estimation, named `dam_params.csv` model input, reservoir-specific CSV/NetCDF diagnostics, continuous Year-by-Year activation, and MPI behavior belong to later approved phases. Their completion is not implied by the Phase 2 workflow or its short functional validation. See the [authoritative reservoir scheme design](../../docs/reservoir_operation_scheme_design.md).
