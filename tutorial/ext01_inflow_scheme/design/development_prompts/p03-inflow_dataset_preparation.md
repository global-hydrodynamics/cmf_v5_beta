# p03 — CTRL simulation and inflow dataset preparation

## Workflow Summary

- **Inputs:** Mekong 15-minute Base Map, repository `repo-mek_1deg` daily NetCDF runoff, NetCDF-enabled model executable, and the Phase 1 `inflow_points.csv`.
- **Tasks:** Run a Base Map CTRL with 2000 spin-up and 2001 target periods, retaining hourly `outflw` for both; sample the configured cells; convert the standard CSV dataset to optional NetCDF; plot the prepared Q series.
- **Outputs:** `out/CTRL/` (ignored run products), `inflow/vientiane_ubon/inflow.csv`, `inflow.nc`, and `figure/f04-inflow_hydrograph.png`.
- **Status:** Implemented and L1-validated for the representative two-point Mekong case. This step does not implement or activate the Phase 3 Fortran inflow reader.

## Agent Workflow

1. Read repository/Tutorial instructions, the confirmed inflow design, Phase 1 point metadata, and the Tutorial02 Default workflow. Preserve the shared Base Map and existing forcing.
2. Run `s03-ctrl_simulation.sh`. It uses the Base Map with the inflow scheme disabled and Tutorial02 Default routing/parameter settings. It retains the 2000 spin-up and 2001 target hourly `outflw` outputs as the source for the two-year inflow example.
3. Confirm the actual output dimensions, units, `cell_methods`, CF time units, record count, and interval-end timestamps. Use the point CSV's 1-based `ix/iy` to sample the model output. Preserve its lat/lon as point metadata; they need not equal the gridded map-axis cell centers.
4. Run `s04-inflow_csv_setup.sh`. Shift each source end-stamp back by the configured fixed interval to label the represented inflow interval start. CTRL-extracted Q is formatted to one decimal place (maximum rounding error 0.05 m³/s, subject to floating-point representation). Do not interpolate, smooth, clip, or scale Q. Reject incomplete/noncontinuous data and negative or non-finite Q rather than silently repairing it.
5. Run `s05-inflow_netcdf_setup.sh` to create a self-contained CF NetCDF dataset from the standard CSV. Preserve point IDs and optional metadata; include interval-start time bounds and `time: mean` semantics. The CSV remains the standard dataset and is not overwritten by conversion.
6. Run `f04-inflow_hydrograph.sh` to plot the CSV actually prepared as model input. Visually inspect panel labels, units, annual span, and continuity.
7. Compare every extracted point value with the source `outflw` allowing the documented one-decimal rounding bound; check that CSV/NetCDF values and interval labels match, test partition boundary behavior with small data, and record remaining Phase 3 reader/time/accounting checks.

## Reproducible commands

From the repository root:

```bash
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s03-ctrl_simulation.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s04-inflow_csv_setup.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s05-inflow_netcdf_setup.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/f04-inflow_hydrograph.sh
```

The Shell files contain the editable run period, cadence, partition mode, and paths. Activate the repository Python environment before running the scripts; they invoke `python3` and do not discover or install environments. The common tools also expose CLI options for annual source filename patterns and all four partition modes. `s03` uses the Base Map's full `nextxy.nc` routing network and removes only outputs owned by this isolated CTRL workflow under `out/CTRL/` before regenerating the spin-up and target year. Generated simulation products remain ignored.

## Expected outputs and interpretation

The target-year sample contains 8760 hourly interval means per point, from `2001-01-01T00:00` through `2001-12-31T23:00`. Phase 3 also retains 8,784 hourly records for the 2000 spin-up year; the combined SEQ CSV/NetCDF contains 17,544 hourly records per point, covering `2000-01-01T00:00` through `2001-12-31T23:00`. Source `outflw` is labeled at interval end, so source labels run from `2001-01-01 01:00` through `2002-01-01 00:00`. CTRL extraction stores one decimal place; the generic CSV reader and CSV-to-NetCDF conversion do not apply additional decimal-place rounding. This example-specific output precision does not constrain user CSV input, and the Fortran runtime does not round supplied CSV values. NetCDF Q is stored as Float32 and CF time uses the `standard` calendar, consistent with the model's `LLEAPYR=.TRUE.` run. `inflow_points.csv` defines point IDs and the meaning of Q columns.

`f04-inflow_hydrograph.png` is a model-generated inflow input example, not observed discharge. The Fortran Reader, Restart selection, and focused supply-accounting behavior are documented in [Phase 3](p04-inflow_runtime.md) and [VR-0318](../../../../research/records/validation_runs/VR-0318.md). Annual CTRL/INFLOW comparison, conservation across the routing cut, and hydrological validity remain later-phase questions.

## Task metadata

- **Task:** DT-0268
- **Branch:** `feature/package-builder`
- **Starting commit:** `29d472da`
- **Validation:** VR-0316
- **Level:** L1; functional dataset and visualization completion on one configured Mekong case.

The Phase 2 follow-up's Map choice, precision, calendar, and regenerated outputs are recorded separately in [DT-0269](../../../../research/records/DT-0269.md) and [VR-0317](../../../../research/records/validation_runs/VR-0317.md).
