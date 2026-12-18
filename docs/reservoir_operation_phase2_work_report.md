# Reservoir Operation Scheme Refactoring — Phase 2 Work Report

**Date:** 2026-12-18  **Development task:** DT-0302  **Validation:** [VR-0348](../research/records/validation_runs/VR-0348.md)  **Scope:** Naturalized annual Mekong simulation workflow and approved Phase 1 corrections.

## Forcing and period

The actual `test-glb_1deg` source was found in the local sibling v4 checkout at `../CaMa-Flood_v4/inp/test-glb_1deg/Roff`; it was read only. The tracked v4 README and file inventory identify 731 daily files from 2000-01-01 through 2001-12-31, each a 360 × 180 little-endian float32 grid in `mm/day`, north-to-south, with `-999` missing. Every file is 259,200 bytes. The sample is documented as derived from ELSE_GPCC; its source note does not establish redistribution permission. The workflow does not copy, regenerate, convert, or package these files. `RUNOFF_DIR` is user-configurable and defaults to that sibling checkout.

The Mekong map's existing `inpmat_test-1deg.nc` and `diminfo_test-1deg.nml` match the global 360 × 180, 1-degree runoff grid. The DIMINFO model grid is 80 × 120 over 90–110°E and 5–35°N; the NetCDF matrix has four input weights and `inpx`, `inpy`, and `inpa` variables. Both source files were used without modification.

Coverage is only two years. The workflow uses 2000 as spin-up and 2001 as a post-spin-up demonstration. One year is not a climatology and cannot support long-term reservoir or return-period statistics. A 30-year or longer compatible forcing record remains necessary before Phase 3 can report those statistics; no alternative dataset was substituted.

## Implementation

Added `tutorial/ext03-reservoir_operation/s01-naturalized_simulation.sh`, `script/check_naturalized_simulation.py`, and `tutorial_design.md`. The workflow uses daily Binary runoff (`Roff____YYYYMMDD.one`, `DROFUNIT=86400000`), the existing Mekong NetCDF input matrix, non-MPI OpenMP execution, `LDAMOUT=.FALSE.`, daily NetCDF `outflw` in `m3/s`, and standard final NetCDF Restarts chained annually. Spin-up and post-spin-up outputs are physically separated. It preserves annual namelists, console/model logs, runtime notes, and completion markers.

Fresh mode refuses a nonempty output root; resume mode checks a saved run configuration and validates completed output and Restart files before skipping years. Partial unmarked products are rejected instead of overwritten. The script does not build the model, download forcing, or alter shared inputs. User-editable settings include run mode and root, forcing path, period split, last year, OpenMP threads, and validation Python.

## Validation

- `sh -n` accepted the Shell entry point; Python source parsed successfully.
- The forcing preflight found all 731 daily files with the expected byte size.
- The two-year model run completed with the existing `src_main/MAIN_cmf`: 2000 spin-up in 24.0 seconds and 2001 estimation demonstration in 23.5 seconds (model runtime logs). No model algorithms or input data were changed.
- The 2000 output contains 366 records on an 80 × 120 grid, variable `outflw`, units `m3/s`, interval-end timestamps 2000-01-02 through 2001-01-01. The 2001 output contains 365 records through 2002-01-01. Both daily axes were checked for continuous 24-hour spacing.
- The 2001 namelist sets `LRESTART=.TRUE.` and reads `restart/restart2001010100.nc`, written at the end of 2000. The model produced readable final Restarts `restart2001010100.nc` and `restart2002010100.nc`; each contains one time record and `rivsto`/`fldsto` state arrays on the expected grid. Per-year completion markers were written only after these checks passed.
- During the first attempt, inspection exposed that the Fortran writers concatenate output-directory strings directly with filenames. The Tutorial settings were corrected to include a trailing slash; the completed 2000 products were validated and preserved in their intended directories, then the resume path ran 2001 successfully. No existing unrelated outputs were overwritten.
- The GRSAD package selection check selected exactly 7,247 intended files (7,246 `_intp` time series plus the original README), excluding incidental figures/helpers; the focused package-data tests passed (29 tests).
- `git diff --check` and research-record validation passed.

The two-year run verifies this workflow and I/O contract only. It does not assess hydrological accuracy or establish sufficient statistics for reservoir design.

## Phase 1 follow-up corrections

- Removed obsolete `Rhine_15min/script_params/t02-alloc_dams.sh` and its direct README listing; shared reservoir allocation remains under `map/tools/script_reservoir/`.
- Extended GRSAD package selection to retain the original dataset README with the 7,246 time-series files. The external Package Additional Data store was not modified.
- Consolidated `docs/reservoir_operation_scheme_design.md` as the current approved specification. Continuous Year-by-Year reservoir activation is approved for Phase 6, while implementation and validation remain pending; earlier evidence remains in Phase 0/1 records.

## Phase 3 readiness

The annual output and Restart interface are ready for future estimator development using the demonstrated short record for code-contract work only. Scientifically adequate long-term discharge statistics remain blocked on a sufficiently long, authorized compatible runoff record. Phase 3 must not present short-record return-period estimates as reliable.
