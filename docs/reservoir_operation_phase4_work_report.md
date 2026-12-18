# Reservoir Operation Scheme — Phase 4 Work Report

**Task:** DT-0307  
**Branch:** `feature/package-builder`  
**Date:** 2026-12-18  
**Result:** Header-first reservoir CSV input and fixed-reservoir Mekong execution implemented.

## Summary

The Fortran reader now consumes the Phase 3 `dam_params.csv` directly. It counts data rows, resolves required fields by header name, accepts reordered columns and unused columns, handles CSV quoting, validates records, and converts MCM storage values to m³ once. The parameter file no longer uses the legacy count-prefixed row format. The existing Yamazaki–Funato and Hanazaki operation equations remain unchanged. A Tutorial-local `s06-reservoir_simulation.sh` now supports either scheme and annual NetCDF Restart chaining with Year-by-Year activation disabled.

All 234 parameter rows parsed. Three valid map-cell records have no downstream river link and are excluded from operation, consistent with the previous initialization behavior; 231 reservoirs were locally operable in the serial Mekong map. This is reported as a map-topology exclusion rather than a CSV validation failure.

## Implementation

- `src_main/cmf_ctrl_damout_mod.F90` separates the named-column reader from initialization, validates IDs, map indices, numeric ranges, storage-capacity consistency, and construction years, and reports errors with record/ID and field context. Input `Qn_m3s` is retained separately from the effective Qn transformed for the Yamazaki–Funato operation scheme.
- `tutorial/ext03-reservoir_operation/s06-reservoir_simulation.sh` runs a selected annual period and scheme from the existing NetCDF Mekong forcing and uses the Tutorial-generated parameter CSV. Results remain in the Tutorial output tree.
- The parameters in Phase 3 remain the source of truth; no shared map files or generated parameter products were changed.

## Focused validation

- Rebuilt `MAIN_cmf` with gfortran and NetCDF support.
- Ran 2000-01-01 through 2000-01-03 with both operation schemes using the 234-row parameter table. Both completed; all `damsto`, `daminf`, and `outflw` output values were finite. The reservoir water-balance residual logged at approximately `10⁻¹⁶ Gm³` per step.
- Ran the new Tutorial wrapper for the 2000 year with Yamazaki–Funato. It produced 366 daily `outflw` records and the 2001-01-01 NetCDF Restart.
- Reordered the parameter columns, added an unused column, and used a quoted reservoir name containing a comma; the model parsed all 234 records and completed.
- A duplicate GRanD ID was rejected with an explicit `GRAND_ID: duplicate identifier` message.
- With `LDAMOUT=.FALSE.`, the model completed the naturalized route and wrote only the requested `outflw` product.

## Limits

The three terminal reservoirs (IDs 5173, 7172, and 7184) have no downstream river link and were not operated. A controlled output comparison against a newly compiled legacy-format reader was not performed; the unchanged operation equations were exercised with both schemes, but broader numerical parity is not claimed. MPI and continuous construction-year transitions are Phase 6 work.

## Reproduction

```sh
CMF_V50_ROOT="$PWD" RUN_MODE=fresh FIRST_YEAR=2000 LAST_YEAR=2000 \
  SCHEME=yamazaki_funato OMP_NUM_THREADS=4 \
  sh tutorial/ext03-reservoir_operation/s06-reservoir_simulation.sh
```

Use `SCHEME=hanazaki_2022` for the alternate operation scheme and choose a new `RUN_ROOT` for an independent output tree.
