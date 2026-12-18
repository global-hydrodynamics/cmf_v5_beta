# Reservoir Operation Scheme — Phase 6 Work Report

**Task:** DT-0309
**Validation:** VR-0355
**Branch:** `feature/package-builder`
**Development level:** L1 with focused L2 integration checks
**Scientific risk:** High for activation, Restart, and water balance

## Scope and findings

Phase 6 added continuous Year-by-Year activation, Restart reconstruction, and bounded MPI operation while retaining the Yamazaki–Funato and Hanazaki equations. The Mekong parameter table has 234 rows; 231 have a downstream river link and are operable. Three terminal cells remain represented in the stable reservoir list but are excluded from operation.

A future reservoir now remains outside the operation mask and ledger balance until its `ConstructionYear`; its river cell continues through ordinary river routing. `CMF_DAMOUT_INSTALL_NEW_DAM` activates eligible reservoirs at January 1 when a later model step remains. It rebuilds the active/upstream masks and suppresses intersecting bifurcations. At activation, `P2DAMSTO` is initialized from the cell's current `P2RIVSTO + P2FLDSTO`; those hydraulic arrays are not changed. Inactive future rows are skipped by reservoir water-balance updates, so their accounting ledger does not accumulate shadow storage.

At the simulation's terminal January 1, the routine does not activate a reservoir when `KSTEP >= NSTEPS`. A run continuing beyond that boundary activates it before the next physical step; a separately restarted segment reconstructs its status from the Restart date and the same parameter table. No additional reservoir Restart variable was needed. The s06 wrapper hashes `dam_params.csv` and records the operation settings; resume now compares the saved and expected configuration byte-for-byte. The previous command-substitution check always lost the final newline and rejected valid resumes; this directly related issue was corrected.

## Storage and water balance

Activation reinterprets existing cell water in the separate `P2DAMSTO` operation ledger. It does not add that amount to the model's hydraulic state. The logged “reconciled ledger difference” is the difference between prior ledger bookkeeping and current cell storage, not physical inflow. Reservoir `damsto` remains a parallel operation ledger and must not be summed with gridded `storge`.

`LiVnorm` was checked separately with a one-day cold-start run. The enabled setting logged an aggregate initialization adjustment of **122,686,093,420.875 m³**, explicitly labeled as not physical inflow. It changes initial hydraulic storage according to its legacy purpose; the physical-inflow diagnostic continues to be accumulated from river inflow, floodplain inflow, and local runoff during model steps.

Across the 2000–2010 reference logs, 616,330 internal aggregate reservoir water-balance checks had a maximum absolute residual of **6.08 × 10⁻⁵ m³** (99th percentile 2.97 × 10⁻⁵ m³; median 5.96 × 10⁻⁶ m³). This internal check uses the actual water-balance inflow and release, not operation-scheme `daminf`. Reconstructing the balance from serialized Float32 reservoir diagnostics has lower precision; the maximum absolute residual was about 987 m³, with a median near 1.2 m³. This is output-rounding evidence, not a scientific calibration tolerance.

## Restart equivalence and annual activation

A continuous 2000–2002 simulation was compared by timestamp to separate 2000, 2001, and 2002 runs connected by annual NetCDF Restarts. The gridded `outflw`, `rivdph`, `damsto`, and `daminf`, and reservoir-specific `damsto`, `daminf`, `damout`, `physin`, and `damact` were identical at all valid matching samples. Continuous-run logs showed 4 reservoirs activated in 2001 and 3 in 2002; no reservoir was installed repeatedly.

A focused boundary pair ended exactly at 2001-01-01 and then extended one more day. The terminal run logged no 2001 activation; the continuing run activated four operable reservoirs at the boundary and produced the 2001-01-02 interval. This confirms the activation routine acts before the next model step and not after the final serialized Restart.

## MPI

A clean ordered MPI build with `mpifort -fopenmp` and `-DUseMPI_CMF` passed. On the Mekong `mpireg-4.nc`, the four rank logs assigned **75, 43, 64, and 49** operable reservoirs (231 total). The three non-operable terminal records account for the difference from the 234 CSV rows. The mapped downstream cell for each operable reservoir was in the same region; no reservoir/downstream ownership crossing was found.

A four-rank, two-day run produced ordinary gridded NetCDF and `restart2000010300.nc`; a two-day MPI Restart continuation also completed and wrote `restart2000010500.nc`. Reservoir-specific diagnostics were disabled as required. Compared with the equivalent serial run, maximum absolute differences were 0.0079 m³/s in `outflw`, 0.0021 m in `rivdph`, and 0.0039 m³ in gridded `damsto`; gridded `daminf` matched exactly. The maximum differences were below 0.02% of the largest corresponding field value. These are focused operational comparisons, not broad parallel equivalence or hydrological validation. The code gives an explicit error if reservoir-specific CSV/NetCDF output is requested in MPI mode.

## Integrated Mekong reference experiment

The existing naturalized data and Phase 3 parameter products were reused; the 32-year naturalized run and parameter-generation workflow were not rerun. The maintained s06 workflow ran the Yamazaki–Funato scheme with `YEAR_BY_YEAR=.TRUE.`, `LDAMH22=.FALSE.`, `LiVnorm=.FALSE.`, 4 OpenMP threads, and annual NetCDF Restart chaining over 2000–2010. 2000 is retained as the reservoir-run spin-up year; 2001–2010 are the comparison period.

The experiment completed in the ignored Tutorial directory `tutorial/ext03-reservoir_operation/out/reservoir_operation/`:

- 4 annual gridded outputs (`outflw`, `rivdph`, `damsto`, `daminf`) for each year; 4,018 daily records total, with 366 records in leap years 2000, 2004, and 2008.
- 11 annual NetCDF Restarts, from `restart2001010100.nc` through `restart2011010100.nc`.
- Annual `reservoir.nc` and COMBINED CSV outputs, each with 234 stable reservoir IDs, all five variables (`damsto`, `daminf`, `damout`, `physin`, `damact`), stable ordering, consistent yearly headers, daily interval bounds, and expected record counts.
- Operable active-reservoir counts increased by construction year: 104 (2000), 108 (2001), 111 (2002), 112 (2003), 117 (2004), 123 (2005), 137 (2006), 150 (2007), 160 (2008), 176 (2009), and 184 (2010). Differences from raw construction-year counts reflect the three excluded terminal cells.
- `RUN_MODE=resume` validated and skipped all 11 completed years. A deliberately changed parameter-file digest and a changed activation setting were both rejected; the parameter file was restored byte-identically after the check.

The first 2000–2010 run preceded the final-step guard. The last 2010 segment was rerun after that guard; all four gridded outputs and five reservoir-specific variables were identical to the prior 2010 products, and the corrected final log no longer activates 2011 reservoirs after the run ends. Completion-marker mtimes spanned about 7 min 35 s for the first integrated run; the model's per-step CPU-time log is rounded to tenths and sums to about 394 s.

## Validation and limits

Validation used the existing Mekong 15-minute map, annual `repo-mek_1deg` runoff, `mpireg-4.nc`, and generated Phase 3 `dam_params.csv`. The serial and MPI model configurations compiled. The output and Restart checks establish interface operation and short-run state continuity for this configuration; they do not establish hydrological validity of either operation scheme, calibrate the parameters, or validate another map/compiler/MPI partition. Dedicated reservoir CSV/NetCDF diagnostics remain unsupported in MPI by design.

The reproducible default experiment is:

```sh
CMF_V50_ROOT="$PWD" PYTHON_CMD="$PWD/.venv/bin/python" \
  OMP_NUM_THREADS=4 YEAR_BY_YEAR=.TRUE. \
  sh "$PWD/tutorial/ext03-reservoir_operation/s06-reservoir_simulation.sh"
```

To validate an existing matching run without repeating completed years, set `RUN_MODE=resume`. The parameter table and settings must remain unchanged.
