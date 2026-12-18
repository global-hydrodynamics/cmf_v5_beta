# Reservoir Operation Scheme Refactoring — Phase 2 Work Report

**Date:** 2026-12-18  **Current task:** DT-0304 (Phase 2 finalization)  **Validation:** VR-0350  **Scope:** Correct map-resolution documentation, make interrupted-year resume safe, and generate/validate the complete 1979–2010 naturalized discharge dataset.

## Final Phase 2 result

The configured 1979–2010 naturalized Mekong simulation completed using the tracked `inp/repo-mek_1deg/` annual NetCDF forcing and matching `map/mekong_15min/inpmat_repo-mek_1deg.nc` / `diminfo_repo-mek_1deg.nml`. The model grid is **80 × 120 at 15 arc-minutes** (0.25°); the runoff grid is 20 × 30 at 1°. This corrects the earlier mistaken description of the map resolution as arc-seconds.

All 32 annual runs completed with daily gridded NetCDF `outflw` and annual NetCDF Restart handoffs. The 1979–1980 spin-up outputs contain 731 daily records. The retained 1981–2010 period contains **10,957 daily discharge records**; together, 1979–2010 contains **11,688 records**. The final Restart is `restart2011010100.nc`, timestamped 2011-01-01 00:00. Each annual output, Restart state, time axis, dimensions, and expected record count passed the checker. The next-year namelists reference the preceding annual Restart. No model warning, error, or fatal lines were found in the captured model logs.

The full run used OpenMP 4 on the existing NetCDF-enabled executable. It took 771 seconds wall time (about 12 min 51 sec); per-year runtime records sum to 767 seconds, with 23–25 seconds per year. These timings are descriptive of this run and environment, not a performance benchmark. The output root is `tutorial/ext03-reservoir_operation/out/naturalized/` and is ignored by Git. The annual `outflw` and Restart products occupy about 294 MiB total; the whole run tree, including year work directories and logs, occupies about 1.27 GiB. No generated model data were added to Git.

## Resume safety

Resume mode validates and skips completed years in sequence. At the first incomplete year it now requires the preceding year's completion marker and validates that year's daily output and following-January-1 Restart before using it. Before removing only the incomplete year's exact output, Restart, and work directory, it checks that no later-year marker, output, Restart, or work directory exists. If later products are present after a gap, the workflow stops without changing the incomplete year, because it cannot safely infer the Restart history.

Focused recovery testing simulated an interruption at 2001 after a completed 2000 run. Resume preserved the completed 2000 output and Restart byte-for-byte, validated the Restart handoff, and regenerated and validated 2001. A separate synthetic inconsistent-history case confirmed that a later-year work directory causes refusal before cleanup; the incomplete-year product remained unchanged. This was a controlled recovery check, not a second full simulation.

## Earlier forcing correction and superseded run

DT-0303 corrected the forcing selection from the sibling v4 `test-glb_1deg` sample to the intended repository Mekong annual NetCDF dataset. DT-0302/VR-0348 remains an accurate historical record of a two-year run made with the superseded Binary forcing. Its ignored products were preserved under `out/superseded_test-glb_1deg/`; they are not represented as evidence for the accepted forcing. The separate 2000–2001 `repo-mek_1deg` focused check remains preserved under `out/smoke_repo-mek_2000_2001/`.

## Validation boundary and next phase

This work confirms annual execution, data coverage, output structure, and Restart continuity for this Mekong configuration. It does not establish hydrological accuracy, validate the naturalized-flow assumptions, estimate reservoir parameters, assess return periods, or validate reservoir operation. Phase 3 should review the 1981–2010 discharge series as an estimator input and perform its own scientific and statistical validation. The tutorial as a whole remains incomplete.
