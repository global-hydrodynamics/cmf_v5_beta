# Phase 3 — Inflow Runtime Work Report

## Implementation

Replaced the legacy CSV-only reader path with the format-neutral `&NUPSINF` interface in `cmf_ctrl_upsinf_mod.F90`. The reader supports CSV/NetCDF and SEQ/YEAR/MON/DAY; resolves points by IDs; validates cell mapping, time coverage and fixed intervals; loads the current partition in memory; and selects the record containing the model step using interval-start timestamps and the existing CF/calendar utilities. Filename date tags follow the Phase 2 underscore convention. Restart does not depend on a remembered record index.

Connected Q to the existing river storage update without changing the ordinary runoff/floodplain partition. Added external supply volume accounting and included supply in the existing `runoff` output diagnostic, not `runoffsub`. Default-off behavior is preserved. MPI-enabled builds stop clearly when inflow is turned on. The map used for the focused runs combined Tutorial `nextxy_inflow.nc` with the remaining Mekong Base Map products, including its existing bifurcation parameters.

Updated CTRL generation to retain both 2000 spin-up and 2001 target hourly outflw, and prepared the matching two-year tutorial Q dataset. The combined CSV has 17,544 hourly rows (8,784 for leap year 2000 and 8,760 for 2001); NetCDF was regenerated with the same two-point data and CF calendar. The one-decimal CSV precision remains specific to CTRL extraction.

## L1 validation

- NetCDF-enabled production build: `make -C src_main -r all` succeeded. A binary-only build and MPI-guard compile also succeeded. MPI runtime rejection was not executed because an MPI model build was unavailable.
- Ran all eight format/partition combinations (CSV/NetCDF × SEQ/YEAR/MON/DAY) over the same short year-boundary period. The `outflw` and `runoff` arrays matched exactly across cases.
- Reversed CSV Q-column and point-row order; reversed point ordering between NetCDF year files. Results remained identical, confirming ID mapping.
- Default 24-hour interval was exercised. Rounded daily Q gave logged and independently calculated external volume of 294,027,840 m³. Hourly test inputs gave 294,027,480 m³. Adaptive substep supply totals matched `sum(Q × represented duration)`; zero Q was accepted and negative Q failed with an explicit error.
- Continuous and restart-split runs matched for a year boundary. A separate hourly-runoff fixture isolated an in-interval restart; its resumed `outflw`/`runoff` matched the continuous six-hour run exactly. The first attempt with daily runoff was blocked by the existing runoff cadence alignment requirement, not by the inflow reader.
- Serial and OpenMP runs matched exactly. A build from the pre-change source with inflow disabled matched the new build's default-off run exactly. Bifurcation-enabled map runs completed without runtime/index failure and retained active paths; this is not a quantitative assessment of the effect of filtered links.
- Regenerated and visually inspected `figure/f04-inflow_hydrograph.png`; the two 2001 series and axes are legible.

## Limits

No annual MASK/INFLOW simulation or scientific comparison was performed. No quantitative hydrological accuracy, annual conservation closure, or full bifurcation impact was assessed. MPI runtime and a production non-NetCDF build were not run. Temporary validation fixtures/runners were not committed; reproducible format/time settings and the data contract are recorded in the design and tutorial documents.
