# Extension Tutorial — Upstream Inflow Scheme

**Status:** Phase 0 design confirmed. Phase 1 point setup, Map preprocessing, and the diagnostic mask Figure, and Phase 2 CTRL simulation, hourly CSV/NetCDF dataset preparation, and hydrograph Figure are implemented and L1-validated for the representative Mekong case. Phase 2 follow-up uses the full `nextxy.nc` Base Map and standard CF calendar; CTRL-extracted CSV values are rounded to one decimal place. See [DT-0269](../../research/records/DT-0269.md)/[VR-0317](../../research/records/validation_runs/VR-0317.md). The Fortran inflow runtime, MASK/INFLOW experiments, experiment comparison, full scientific validation, learner manual, and packaging remain incomplete.

**Scientific/data contract:** [Upstream Inflow Scheme — Confirmed v5 Design](../../docs/upstream_inflow_scheme_design.md).

**Design history:** Phase 0 survey and confirmation are recorded in [DT-0263](../../research/records/DT-0263.md) and [DT-0264](../../research/records/DT-0264.md).

## 1. Learning objectives

Learners will:

1. Explain how externally supplied river discharge and upstream-area exclusion affect a CaMa-Flood simulation.
2. Inspect/allocate inflow points on the selected Map and create a scenario-local modified `nextxy` product with a diagnostic `upst_mask`.
3. Prepare and run a fixed-interval inflow dataset in the standard CSV format and, optionally, the equivalent NetCDF format.
4. Compare downstream hydrographs and water-budget diagnostics, including the limits of treating a control-run cell discharge as external inflow.
5. Create a new Q dataset with a changed inflow and assess its effect.

## 2. Reference experiment outline

Use the Mekong 15-minute Map. Vientiane and Ubon are example locations; recheck their grid indices and upstream areas against the current v5 Map before implementation or use. Keep the shared Base Map read-only and put scenario overlays and Tutorial-specific generated data in this Tutorial workspace.

| Experiment | Map selection | Inflow input | Purpose |
|---|---|---|---|
| `CTRL` | Base Map | none | Reference routed simulation and source of example Q |
| `MASK` | Upstream-masked overlay | none | Show behavior when upstream cells are removed without replacement Q |
| `INFLOW-CSV` | Same overlay | CSV | Exercise standard inflow input |
| `INFLOW-NC` | Same overlay | NetCDF | Exercise optional equivalent input |

Use CTRL `outflw` at the selected cells directly as Q for the two inflow cases. Exact CTRL/INFLOW equality is not an acceptance criterion. The tutorial will explain local runoff retained at each inflow cell, river-only external-Q application, cell storage/routing, backwater, and bifurcation flux crossing an excluded area. For identical input records, CSV and NetCDF cases should agree within a justified precision tolerance.

## 3. Learner activity and progression

1. Inspect the selected Map and allocate the named inflow cells.
2. Generate and inspect `nextxy_inflow.nc`, including its `upst_mask` diagnostic variable.
3. Run CTRL and extract the example Q series.
4. Run MASK, INFLOW-CSV, and INFLOW-NC with otherwise documented matching settings.
5. Compare hydrographs and water budgets, explain differences, and check the CSV/NetCDF equivalence.
6. Create a learner-owned modified-Q dataset, rerun the inflow case, and compare it with the reference.

Steps 1–2 have executable reference workflows: s01-inflow_point_setup.sh checks the selected Mekong cells using the current NetCDF Base Map, and s02-inflow_map_setup.sh generates the combined scenario overlay from the reviewed inflow_points.csv. The overlay is kept under this Tutorial and does not modify the Base Map. After running s02, run `f02-inflow_mask.sh` to inspect the native-grid `upst_mask` categories. Step 3 is implemented: `s03-ctrl_simulation.sh` runs a 2000 spin-up and 2001 hourly CTRL on the full `nextxy.nc` Base Map; its isolated `out/CTRL/` outputs are cleared and regenerated on rerun. `s04-inflow_csv_setup.sh` writes CTRL-derived values to 0.1 m³/s precision; `s05-inflow_netcdf_setup.sh` converts the standard CSV without additional decimal-place rounding and writes CF `standard` calendar time; `f04-inflow_hydrograph.sh` plots the prepared series. The generated dataset and Figure are checked in for the representative case. See [DT-0265](../../research/records/DT-0265.md)/[VR-0313](../../research/records/validation_runs/VR-0313.md), [DT-0267](../../research/records/DT-0267.md)/[VR-0315](../../research/records/validation_runs/VR-0315.md), [DT-0268](../../research/records/DT-0268.md)/[VR-0316](../../research/records/validation_runs/VR-0316.md), and the [Phase 2 follow-up](../../research/records/DT-0269.md)/[VR-0317](../../research/records/validation_runs/VR-0317.md) for evidence.

The transferable skill is separating shared Map inputs from scenario overlays and preparing a time-consistent external river-flow input. Completion of later activities should be observable from generated datasets, run metadata, expected model outputs, and comparison artifacts defined in their specifications.

## 4. Planned materials and intentionally absent artifacts

Still planned: Fortran Reader/runtime integration, MASK and INFLOW-CSV/INFLOW-NC runs, hydrograph and water-budget comparison across the reference experiments, a learner-modified-Q case, learner manual, and package validation. The checked CTRL and its example dataset do not validate the inflow runtime or hydrological response. Exact later step numbers and run periods are intentionally not set here.

The learner's modified-Q dataset and result must be created during the activity and must not be supplied as a completed learner artifact. Reference outputs may be added only after they are generated and reviewed. This design remains an outline for the full activity, not a learner manual. Steps 1–3 are implemented and L1-validated for representative Mekong point allocation, Map preprocessing, CTRL execution, dataset preparation, and visualization. MASK/INFLOW runtime activities and Tutorial-wide scientific evaluation have not been completed. The learner manual and distribution/package validation are also pending.

## 5. Validation approach

Use the Tutorial's four reference experiments for feature integration evidence; do not add a separate `gosh_test/` workflow solely for this scheme. Small focused tests are allowed for the map preprocessor, dataset readers, time selection, and water accounting. Confirmed contract and staged checks are in the [design specification](../../docs/upstream_inflow_scheme_design.md#d-development-and-validation-plan). This Tutorial-specific strategy is not a repository-wide testing rule for other optional schemes.
