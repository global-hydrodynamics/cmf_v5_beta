# ext03 — Reservoir Operation Scheme: Tutorial Design

**Status:** Phases 2–6 are implemented and focused Mekong checks pass. Phase 7 Tutorial visualization and learner-facing manual remain future work.

## Purpose

This Extension Tutorial will document a reproducible reservoir-operation research workflow: allocate reservoirs to a model map, prepare long-term naturalized discharge, estimate reservoir parameters, run operation experiments, and compare results. Phase 2 prepares only naturalized discharge. It does not estimate parameters or enable reservoir operation.

## Phase 2 experiment

| Item | Specification |
| --- | --- |
| Map | `map/mekong_15min`, individual NetCDF products |
| Runoff | Repository-tracked `inp/repo-mek_1deg/` annual NetCDF files |
| Runoff coverage | 1979-01-01 through 2010-12-31 (32 calendar years; 11,688 daily records) |
| Model grid / input grid | Mekong 80 × 120 at 15 arc-minutes / 20 × 30 at 1 degree |
| Mapping metadata | `map/mekong_15min/inpmat_repo-mek_1deg.nc` and `diminfo_repo-mek_1deg.nml` |
| Runoff variable | float32 `runoff(time, latitude, longitude)`, `mm day-1`; `DROFUNIT=86400000` converts to m/s |
| Time metadata | Annual NetCDF, daily CF time coordinate and midnight-to-midnight bounds; `proleptic_gregorian` calendar |
| Execution | Non-MPI, OpenMP, 4 threads by default; `LDAMOUT=.FALSE.` |
| Model output | Daily gridded NetCDF `outflw` only, units `m3/s` |
| Restart | Standard NetCDF final Restart at each annual boundary |

The forcing dataset has 20 longitude centers (90.5–109.5°E) and 30 descending latitude centers (34.5–5.5°N), bounded by 90–110°E and 5–35°N. Each year is stored as `runoffYYYY.nc`; leap years contain 366 daily intervals. Missing values use `-999`. The data are an existing repository sample and are not modified by this workflow.

The corresponding Mekong mapping pair is used without modification. Its DIMINFO describes the 80 × 120 model grid and the 20 × 30 runoff grid; the NetCDF matrix contains four source weights per model cell in `inpx`, `inpy`, and `inpa`.

## Periods and annual continuity

The available record supports the planned 32-year naturalized simulation. Defaults are 1979–2010, with 1979–1980 as spin-up and 1981–2010 as the 30-year interval retained for later discharge-statistics work. The full model series has been generated and checked against the annual output/Restart contract. This is an execution and data-integrity result; hydrological accuracy, estimator performance, and return-period results have not been scientifically validated.

Each model run starts at January 1 00:00 and ends exclusively at January 1 of the next year. From the second year onward, it reads the previous year's final NetCDF Restart. Daily model outputs are labeled at interval ends; therefore output for leap year 2000 has 366 records labeled 2000-01-02 through 2001-01-01. The annual input files use CF bounds to represent their daily intervals.

The first year, spin-up end, estimation start, and last year can be configured in the Shell script. The full 1979–2010 run has been completed: 1979–1980 are spin-up outputs and 1981–2010 are the retained 30-year estimation-period series. A separate 2000–2001 run remains a focused interface and Restart-chain check.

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

`RUN_MODE=fresh` refuses a nonempty output root and never deletes or replaces prior products. `RUN_MODE=resume` requires a saved run configuration matching the map, forcing path, year range, OpenMP count, and executable. It validates and skips marked years in order, then replaces only the first incomplete year’s exact output, Restart, and year-specific work directory after confirming all earlier years and their Restart handoff are valid. It refuses to proceed if products for any later year exist after a gap. The preceding year must have a valid completion marker, daily output, and following-January-1 Restart. Completion markers are written only after the annual model and output/Restart validation succeed.

The default output root is `out/naturalized/`, with this layout:

```text
out/naturalized/
  run_config.txt
  spinup/o_outflw1979.nc ... o_outflw1980.nc
  estimation/o_outflw1981.nc ... o_outflw2010.nc
  restart/restart1980010100.nc ... restart2011010100.nc
  runs/YYYY/{input_cmf_YYYY.nam,console_YYYY.log,log_CaMa_YYYY.txt,year.complete,...}
```

The generated dataset is in the ignored `out/naturalized/` directory and is not committed. The workflow requires the existing NetCDF-enabled `src_main/MAIN_cmf`, the Mekong map/mapping files, annual NetCDF files for the selected years, and Python with `netCDF4` for forcing and product checks. It does not build the model, download/regenerate runoff, or modify shared inputs.

## Phase 3 parameter estimation

The Phase 3 workflow uses only the 1981–2010 annual estimation outputs and the
existing Mekong river-reservoir allocation table. It runs these Tutorial-local
wrappers in order:

Before s04, the distributed `GRSAD.nc` and `ReGeom.nc` must be available under
`map/data/reservoir/` from Package Additional Data. The Tutorial reads these
ready-to-use datasets directly; it does not require the learner to run a
conversion script. Maintainers regenerating the data can use
`sh "$CMF_V50_ROOT/map/data/reservoir/s01-convert_to_netcdf.sh"` from the
repository root after obtaining the source archives. This conversion is
independent of the Mekong map and does not change parameter-estimation
algorithms.

```sh
sh "$CMF_V50_ROOT/tutorial/ext03-reservoir_operation/s02-flow_statistics.sh"
sh "$CMF_V50_ROOT/tutorial/ext03-reservoir_operation/s03-return_period_discharge.sh"
sh "$CMF_V50_ROOT/tutorial/ext03-reservoir_operation/s04-storage_estimates.sh"
sh "$CMF_V50_ROOT/tutorial/ext03-reservoir_operation/s05-build_dam_params.sh"
```

The wrappers call reusable implementations under `map/tools/code/`. All
generated products remain under the ignored
`out/reservoir_parameters/` directory:

| Product | Content |
| --- | --- |
| `discharge_statistics.nc` | GRanD IDs, simulation years, annual selected peaks, annual mean flow, long-term mean flow, and valid daily counts. Annual-file names define year membership; interval-end timestamps are not regrouped by their calendar year. |
| `return_period_discharge.csv` | Header-first Q100 estimates, Qn, valid year count, status, and invalid-estimate reason, keyed by GRanD ID. |
| `storage_estimates.csv` | Keyed GRSAD/ReGeom diagnostics: unscaled `ObservedArea75_km2`, ReGeom-scaled `ScaledArea75_km2`, flood and total storage, method, fallback reason, and `RepeatedAreaRegularized`. Missing area diagnostics are blank; negative flood-storage values are documented fallback sentinels consumed by s05. |
| `dam_params.csv` | Header-first model-parameter candidate table, with explicit units and one-based map indices. |
| `selection_report.csv` | Selected, excluded, and ambiguous same-cell allocations with reasons. |

The calculations use the legacy 56-day-order local peak selection, Gumbel
L-moment Q100 estimator, GRSAD 75th-percentile area and ReGeom storage curve,
37% capacity fallback, and Qf thresholds. GRSAD area is scaled to the ReGeom
maximum-area range before one linear interpolation. The interpolated ReGeom
storage is then scaled once to GRanD total capacity; flood-control storage is
the remainder. Duplicate ReGeom area coordinates receive a tiny in-memory
strictly increasing adjustment proportional to storage increments (with a
small row-order component only to resolve equal storage values). Source depth,
storage, row ordering, and distinct area values are retained. The adjustment
span is one-millionth of the smaller of the documented 0.01 km² source area
precision and neighboring distinct-area gap, and does not modify the source
files. It is a numerical regularization of an underdetermined area-storage
curve, not additional observational information.

For same-cell selection, the workflow prefers greatest total storage, then
greatest flood-control storage, then greatest valid `area_Input`. Input drainage
area is a practical proxy for downstream position within a cell, but does not
prove river-network connectivity across tributaries. Missing/invalid or equal
values leave candidates ambiguous. The final `UpArea_km2` remains the allocated
CaMa `area_CaMa`. The Qf fallback is `2*Qn` if `0.4*Q100` remains below Qn,
following the historical v4 correction documented in PR #105.

The final table is read directly by the maintained Fortran header-first reader.
It validates the schema and values, converts MCM to m³ once, and keeps the
input Qn separate from the effective Yamazaki–Funato threshold. All 234 rows
are parsed; three Mekong terminal cells lack a downstream river link and are
excluded from operation, leaving 231 operable reservoirs. A 100-year estimate based on this 30-year
series is an extrapolation and is not evidence of hydrological reliability. The
local GRSAD edition provenance limitation recorded in Phase 0 also remains.

## Phase 5 reservoir diagnostics and Phase 6 operation

Run `s06-reservoir_simulation.sh` after completing Phase 3. It uses the
generated parameter table, the same Mekong map and runoff as the naturalized
experiment, and annual NetCDF Restarts. Select `SCHEME=yamazaki_funato` or
`hanazaki_2022`; choose an inclusive year range with `FIRST_YEAR` and
`LAST_YEAR`. The script's `RUN_ROOT` defaults below this Tutorial's ignored
`out/reservoir_operation/` directory. It protects existing output in `fresh`
mode and checks that parameters and settings match in `resume` mode.

Ordinary gridded `outflw`, `rivdph`, `damsto`, and `daminf` remain available.
Reservoir-specific CSV and NetCDF diagnostics are independently controlled by
`WRITE_RESERVOIR_CSV` and `WRITE_RESERVOIR_NETCDF`; both default to enabled in
this Tutorial. CSV uses `CSV_LAYOUT=COMBINED` or `SEPARATE`. The dedicated
output contains static `reservoir_info.csv`, time series `reservoir.nc`, and
the selected CSV layout. Variables are `damsto` (storage snapshot), `daminf`
(operation-scheme inflow interval mean), `damout` (release interval mean),
`physin` (physical river + floodplain + local-runoff inflow interval mean),
and `damact` (activation status). Inactive and unavailable reservoirs have
distinct status/value encodings. COMBINED CSV is subject to Excel's 16,384
column limit; select SEPARATE for larger tables. Dedicated reservoir
diagnostics are serial-only; ordinary gridded output and standard Restarts
remain supported in MPI runs.

With `YEAR_BY_YEAR=.TRUE.`, reservoirs whose construction year is later than
the simulation start remain inactive and use ordinary river routing until
January 1 of their construction year. Their reservoir accounting ledger is
then initialized from the river and floodplain water already present in the
cell; activation does not alter those hydraulic storage arrays. This supports
continuous runs crossing multiple construction years and annual NetCDF
Restart segments. A restart segment must use the same parameter-file content
and operation settings as the preceding segment; the workflow checks this
using the parameter file's SHA-256 and recorded settings.

The maintained reference experiment defaults to 2000–2010, with
`YEAR_BY_YEAR=.TRUE.` and 2000 serving as a reservoir-operation spin-up year;
2001–2010 are the comparison years. It writes annual gridded NetCDF outputs,
reservoir-specific CSV and NetCDF diagnostics, and annual NetCDF Restarts under
the Tutorial-owned ignored output directory. Reproduce it with:

```sh
CMF_V50_ROOT="$PWD" PYTHON_CMD="$PWD/.venv/bin/python" \
  sh "$PWD/tutorial/ext03-reservoir_operation/s06-reservoir_simulation.sh"
```

The phase-6 Mekong run and focused Restart/MPI checks demonstrate workflow and
interface behavior, not hydrological validation of either reservoir
operation scheme. Reservoir-specific CSV/NetCDF diagnostics are serial-only;
ordinary gridded output and standard Restart remain supported in MPI. At
activation, the ledger is reconciled to existing hydraulic cell storage; the
logged reconciliation amount is bookkeeping and is not physical inflow. The
legacy `LiVnorm` cold-start adjustment, when enabled, remains an explicit
external initialization adjustment.

See the [Phase 4 Work Report](../../docs/reservoir_operation_phase4_work_report.md),
[Phase 5 Work Report](../../docs/reservoir_operation_phase5_work_report.md),
and the [authoritative reservoir scheme design](../../docs/reservoir_operation_scheme_design.md).
