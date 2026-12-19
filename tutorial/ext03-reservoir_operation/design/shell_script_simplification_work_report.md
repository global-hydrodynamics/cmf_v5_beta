# Reservoir Tutorial Shell Simplification — Work Report

**Date:** 2026-12-19  
**Scope:** Simplify the ext03 annual simulation entry points and align their current documentation with the simple sample execution guidance.

## Changes

- Replaced `s01-naturalized_simulation.sh`'s resume, executable-signature, run-manifest, completion-marker, recovery, and repeated product-validation paths with a sequential annual loop. It keeps the existing spin-up/estimation output split, annual Namelists and logs, daily `outflw`, and NetCDF Restart handoff. It refuses an existing run root.
- Applied the same run-directory protection and sequential Restart handoff to `s06-reservoir_simulation.sh`. Removed configuration hashing, resume/recovery branches, completion markers, and wrapper-level validation duplicated by the model.
- Kept scientific settings and data choices visible in the user-settings sections. Only `RUN_ROOT` retains an environment override, so a user can select a fresh destination without editing the experiment settings. The spin-up/estimation boundary is derived from `SPINUP_END_YEAR`.
- Reviewed `s02`–`s05`. They are already short wrappers with direct calls to the maintained Python tools and no resume or recovery framework; no additional structural changes were needed.
- Updated the Tutorial Design and reservoir-operation design specification to describe the simplified interface and output ownership. Historical Phase 2–6 reports were left unchanged.
- Removed the `NPARAM` overrides from both annual simulation scripts. The Manning coefficients, mouth distance, and adaptive-CFL coefficient match the values initialized in `CMF_CTRL_NMLIST` in `src_main/cmf_ctrl_nmlist_mod.F90`; the experiment now uses those model defaults.
- The Fortran driver reads the `NPARAM` namelist unconditionally, so both scripts retain an empty `&NPARAM /` group. This leaves every parameter at its initialized default while satisfying the reader's required group structure.
- Kept explicit settings that define the experiment and its data contracts, including NetCDF runoff/input-matrix selection, runoff unit conversion, adaptive stepping, bifurcation routing, reservoir-operation state, daily outputs, and annual NetCDF Restart behavior. Removed assignments that simply restated defaults, including `LMAPCDF`, NetCDF variable-name defaults, `CMF_BASE`, `COUTVAR_TABLE`, and `LOUTVEC`.

## Validation

Environment: macOS (Darwin 23.6.0), arm64, existing NetCDF-enabled `src_main/MAIN_cmf`. Focused runs used temporary copies of the scripts with the period set to 2000–2001 and separate run roots under `/tmp`; the maintained long-period outputs were not overwritten.

- `sh -n` passed for `s01`–`s06`; `git diff --check` passed.
- The first focused run exposed that the Fortran reader requires the `NPARAM` group to be present even when no values are overridden. The scripts were adjusted to retain an empty group; no Fortran changes were made.
- Focused 2000–2001 runs with the final default-omitting scripts completed sequentially. Each produced 366 and 365 daily `outflw` records respectively. Both annual Restart files were byte-identical to the focused runs made before omitting defaults.
- `s01` daily `outflw` arrays were identical to the pre-omission focused run for both years. For `s06`, `outflw`, `rivdph`, `damsto`, `daminf`, `reservoir.nc`, and `reservoir_combined.csv` were identical for both years (CSV byte-identical; NetCDF variable values identical).
- The Namelist comparison excludes intentionally omitted defaults and machine-specific/output-root paths. The first year is a cold start; the second year reads the first year's final Restart. Both 2001 Namelists set `LRESTART=.TRUE.` and point `CRESTSTO` to the 2000 final Restart.
- The 2001 Namelists for both workflows set `LRESTART=.TRUE.` and point `CRESTSTO` to the 2000 final Restart.

The full 1979–2010 and 2000–2010 workflows were not rerun. These checks establish the simplified execution path, effective-default equivalence, and Restart handoff, not hydrological validity or full-period reproduction.
