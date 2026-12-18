# Reservoir Operation Scheme Refactoring — Phase 2 Work Report

**Date:** 2026-12-18  **Current task:** DT-0303 (forcing correction)  **Validation:** VR-0349  **Scope:** Correct the Phase 2 forcing selection to the repository Mekong annual NetCDF dataset and rerun a short annual-chain check.

## Corrected forcing and period

The maintainer clarified that Phase 2 must use `inp/repo-mek_1deg/`, not `test-glb_1deg`. The selected tracked dataset contains annual files `runoff1979.nc` through `runoff2010.nc` (32 years, 11,688 daily records). Its grid is 20 × 30, covering 90–110°E and 5–35°N, with float32 `runoff(time, latitude, longitude)` in `mm day-1`, missing value `-999`, and daily CF time bounds using the `proleptic_gregorian` calendar. The matching Mekong metadata are `diminfo_repo-mek_1deg.nml` and `inpmat_repo-mek_1deg.nc`; the matrix has four weights per 80 × 120 model cell. The runoff and map inputs were read only.

The workflow now defaults to 1979–2010, separates 1979–1980 spin-up from 1981–2010 estimation-period outputs, and uses annual NetCDF forcing (`CROFFREQ="YEAR"`, `LINPCDF=.TRUE.`, `runoffYYYY.nc`, variables `runoff` and `time`). The existing map, NetCDF matrix, daily `outflw` NetCDF and annual NetCDF Restart interfaces remain in use. The 32-year record provides the intended 30-year estimation-period input coverage, but the full model run and downstream statistical estimation have not been performed.

## Historical initial run

DT-0302/VR-0348 records a real two-year model run using the sibling v4 `test-glb_1deg` Binary sample. That run and its results are not being represented as repo-mek validation. The maintainer's clarification changes the accepted Phase 2 forcing and data path; VR-0348 remains an accurate historical record of the superseded run. Its ignored output tree was preserved under `out/superseded_test-glb_1deg/`. No source data or prior result was deleted.

## Implementation and focused validation

The Shell workflow and checker now use the tracked annual NetCDF forcing and matching `repo-mek_1deg` map matrix/DIMINFO. A focused 2000–2001 run was performed in a separate ignored output root, with 2000 classified as spin-up and 2001 as a one-year estimation demonstration.

- Preflight validated both annual NetCDF files and all 731 contiguous daily intervals; the runoff grid was 20 × 30. The matching matrix dimensions and four weights per 80 × 120 model cell were confirmed.
- The existing NetCDF-enabled model executable completed both years with OpenMP 4. The 2000 output contains 366 daily `outflw` records in `m3/s`, labeled 2000-01-02 through 2001-01-01; the 2001 output contains 365 records through 2002-01-01.
- The 2001 namelist reads `restart2001010100.nc` from the 2000 run. Readable final Restarts were produced for both annual boundaries: `restart2001010100.nc` and `restart2002010100.nc`.
- The checker's output validation passed for both annual files and Restart states. Shell syntax and Python compilation checks passed.
- Existing wrong-source outputs were retained under a superseded directory, and the accepted run used a distinct `smoke_repo-mek_2000_2001` output root.

This verifies the corrected runoff/mapping interface and a single annual Restart transition on this Mekong setup. It does not validate the full 1979–2010 run, reservoir parameter estimation, hydrological accuracy, or the scientific reliability of any return-period estimate.

## Phase 1 follow-up corrections

DT-0302 also recorded three approved Phase 1 corrections: removing the obsolete Rhine dam allocation wrapper; selecting the original GRSAD README with intended source records; and consolidating the reservoir design specification. The focused package-data checks previously recorded under VR-0348 are retained as historical evidence and are not repeated as part of DT-0303.

## Phase 3 readiness

The corrected repository forcing and matching input matrix provide a 1979–2010 basis for the intended 30-year estimation period after two spin-up years. The full naturalized simulation must still be generated and validated before Phase 3 consumes that series. Phase 3 must separately assess estimator implementation and scientific interpretation; no estimator or return-period result is claimed here.
