# Phase 3 Final Minor Refinement — Work Report

## Changes

- `CMF_UPSINF_UPDATE` now converts the timestep duration to the CF calendar basis before comparing the step end against the selected inflow interval end. A concise WHY comment documents why the conversion is necessary.
- Added the missing blank separation between `USE` imports and `IMPLICIT NONE` at module and Namelist scope; no broader reformatting was done.
- Corrected `inflow/README.md` to distinguish interval-end to interval-start timestamp relabeling from one-decimal rounding in CTRL-derived CSV Q. The label shift itself does not alter Q.
- Added the verified runtime time-basis note to the upstream inflow design document.

## Functional checks

- Rebuilt the NetCDF-enabled model with `make -C src_main -r all`.
- Ran `tutorial/ext01_inflow_scheme/design/phase3_runtime_matrix.py`: all eight CSV/NetCDF × SEQ/YEAR/MON/DAY cases matched the CSV/SEQ `outflw` and `runoff` arrays exactly; invalid units and a populated NetCDF `missing_value` remained rejected.
- Used a temporary hourly runoff fixture for the Restart case. A continuous 00:00–03:00 run with a 3-hour inflow record was compared with 00:00–01:00 plus a NetCDF Restart and 01:00–03:00 continuation. The resumed reader selected record 1 and the logged first-point Q matched the input. After aligning each split output's relative time coordinate to the continuous run, `outflw` and `runoff` matched exactly.
- The matrix run includes 10-minute timesteps inside hourly inflow records and steps ending exactly at each hourly record end; those completed normally.
- A second temporary case used 2-hour inflow intervals beginning at 00:30, 02:30, and 04:30, with hourly model and runoff steps from 01:00. The 02:00–03:00 step was rejected with `a model base timestep crosses an inflow interval boundary`; no Runoff alignment error preceded it.
- `git diff --check` passed; the Fortran file has no lines over 128 characters. Searches found no remaining copy of the inaccurate “without changing Q” claim in the directly related workflow documentation.

All generated fixtures and model outputs were temporary. Retained Tutorial data and source forcing were not modified.

## Limits

The crossing check was exercised with CSV input; CSV and NetCDF share the selected `INF_TIME` runtime representation, and both formats passed the focused valid-input matrix, but a separate NetCDF crossing case was not run. No annual experiment, whole-system conservation analysis, broad regression suite, or Phase 4 implementation was performed.
