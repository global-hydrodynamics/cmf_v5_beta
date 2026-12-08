# Phase 3 Follow-up — Runtime Refinement Work Report

## Changes

- Unified CSV and NetCDF interval starts in `INF_TIME`; removed the separate NetCDF time-axis cursor and unused open-file cache state.
- Replaced per-timestep record scanning with a fixed-interval index calculation. The selected record's actual start/end also governs timestep-boundary validation.
- `D2UPSINF` assignment now occurs only at receiving river cells when the selected record changes. `CMF_PROG_INIT` remains responsible for clearing the full array after this module's setup call, so the inflow module does not touch unallocated storage.
- NetCDF input checks require supported m³/s unit spellings and reject both `_FillValue` and `missing_value` sentinels, alongside the existing finite/nonnegative and time/point checks.
- Restored the module's license header, organized public procedures before `UPSINF_UTIL_*` helpers, documented Namelist/state declarations and processing stages, and kept source lines within 128 characters without semicolon-compressed statements. Added concise WHY comments at river supply and runoff-equivalent accounting sites.
- Added `design/phase3_runtime_matrix.py`, which derives a four-day year-boundary slice from the retained two-year dataset, prepares temporary CSV/NetCDF × SEQ/YEAR/MON/DAY inputs, runs the existing model, and compares `outflw` and `runoff` exactly. Its optional `--reference-model` argument also enables a direct CSV/SEQ comparison with a pre-change executable. It checks invalid unit and populated `missing_value` rejection.
- Corrected directly related notes for two-year coverage and one-decimal CTRL CSV rounding.

## Validation

- `make -C src_main -r all` succeeded with NetCDF enabled after the final runtime change.
- The developer runner passed all eight format/partition combinations with exact `outflw` and `runoff` equality against CSV/SEQ; both invalid NetCDF fixtures were rejected with the expected diagnostics.
- A temporary executable using the pre-follow-up inflow module was linked against the current build's otherwise unchanged objects. The same four-day CSV/SEQ case produced exactly equal `outflw` and `runoff` arrays in the pre-change and refined executables.
- A prior attempt to initialize `D2UPSINF` in this setup hook segfaulted because model allocation occurs later. That assignment was removed; the final NetCDF build and eight-case run succeeded with the existing later `CMF_PROG_INIT` initialization.
- `git diff --check`, source line-length check, and searches for removed cache/time-axis symbols passed. Direct compilation of the module also passed with NetCDF disabled and with the NetCDF-enabled MPI rejection guard defined.

## Limits

No annual MASK/INFLOW simulation, annual water-budget closure, quantitative hydrological assessment, MPI runtime, or broad regression test was performed. The checks establish the focused reader behavior and numerical consistency for the representative Mekong setup only.
