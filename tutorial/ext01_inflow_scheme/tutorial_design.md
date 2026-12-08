# Extension Tutorial — Upstream Inflow Scheme

**Intended audience and purpose:** Intermediate users familiar with basic CaMa-Flood operation who want to learn how to configure and use the Upstream Inflow Extension Scheme.

**Status:** Upstream Inflow Scheme development and the representative Mekong reference Tutorial are complete for this stage. The Daily reference covers 2000 spin-up and 2001 experiments with CSV/NetCDF inputs and an initial hydrograph comparison; see [DT-0273](../../research/records/DT-0273.md), [DT-0274](../../research/records/DT-0274.md), and [VR-0321](../../research/records/validation_runs/VR-0321.md). Generic Hourly runtime support and its historical evidence are retained. The English general-user Tutorial User Guide is available in [README.md](README.md) and has passed maintainer scientific and educational review. Tutorial package assembly/distribution validation and learner extensions, including a learner-owned Q edit, remain future work. The preserved Development Workflow Prompts are developer references; Agent Workflow Prompts, AI Survey Reports, and AI Work Reports are not required artifacts for using this Extension Scheme Tutorial.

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

Steps 1–2 have executable reference workflows: s01-inflow_point_setup.sh checks the selected Mekong cells using the current NetCDF Base Map, and s02-inflow_map_setup.sh generates the combined scenario overlay from the reviewed inflow_points.csv. The overlay is kept under this Tutorial and does not modify the Base Map. After running s02, run `f02-inflow_mask.sh` to inspect the native-grid `upst_mask` categories. Step 3 uses `s03-ctrl_simulation.sh` for a 2000 cold spin-up and 2001 Daily CTRL on the full `nextxy.nc` Base Map; its isolated `out/CTRL/` outputs are replaced on rerun. It writes `outflw`, `rivdph`, and `pthflw` every 24 hours. `s04-inflow_csv_setup.sh` extracts interval means into the 731-record Daily CSV (CTRL-derived Q is rounded to 0.1 m³/s; interval-end labels are shifted to starts without changing Q); `s05-inflow_netcdf_setup.sh` converts it without additional decimal rounding and uses CF `standard` calendar time; `f04-inflow_hydrograph.sh` plots the 2001 Daily series. The generated CSV, NetCDF and Figure are checked in for the representative case. The original hourly Phase 2 datasets and run are historical evidence in DT-0268/VR-0316 and DT-0269/VR-0317; the current Tutorial reference dataset is Daily. See [DT-0265](../../research/records/DT-0265.md)/[VR-0313](../../research/records/validation_runs/VR-0313.md), [DT-0267](../../research/records/DT-0267.md)/[VR-0315](../../research/records/validation_runs/VR-0315.md), and the Phase 2 records for earlier hourly behavior.

The transferable skill is separating shared Map inputs from scenario overlays and preparing a time-consistent external river-flow input. Completion of later activities should be observable from generated datasets, run metadata, expected model outputs, and comparison artifacts defined in their specifications.

## 4. Phase 3 runtime and remaining activities

The Fortran runtime reads the current CSV or NetCDF partition, maps Q columns by point ID, selects fixed intervals using their start timestamps, and applies external Q to the receiving river cells. `runoff` output includes external supply; `runoffsub` does not. The workflow uses the Tutorial-local `nextxy_inflow.nc` overlay together with the other Mekong Base Map products. The scheme is opt-in (`LUPSINF=.TRUE.`), supports Serial/OpenMP, and rejects enabled inflow for MPI. The runtime contract and exact GOSH/Namelist fields are documented in the [design specification](../../docs/upstream_inflow_scheme_design.md) and [dataset README](../../inflow/README.md). A reusable Phase 3 workflow is in [p04-inflow_runtime.md](design/development_prompts/p04-inflow_runtime.md).

Phase 3 L1 checks cover CSV and NetCDF with all four partitions over short runs, record order by point ID, default 24-hour interval, input validation, file and interval-boundary Restart, zero Q, external-supply volume, output diagnostics, bifurcation-enabled map execution, and Serial/OpenMP agreement. This is implementation evidence for the tested Mekong setup, not a claim of hydrological accuracy.

Phase 4 completed the annual CTRL/MASK/INFLOW-CSV/INFLOW-NC reference runs and initial discharge comparison; details and limits are in [p05-daily_inflow_tutorial.md](design/development_prompts/p05-daily_inflow_tutorial.md). A learner-owned modified-Q run and detailed water-budget/scientific interpretation remain future work outside development completion. The general-user Tutorial Guide at [README.md](README.md) has passed maintainer scientific and educational review. The learner's modified-Q dataset and result must be created during that activity and must not be supplied as a completed learner artifact. Package assembly and distribution validation remain separate future work.

## 5. Validation approach

Phase 3 used short focused Tutorial-map runs and input fixtures for runtime integration evidence; see [VR-0318](../../research/records/validation_runs/VR-0318.md). Phase 4 completed the representative annual four-experiment runs and initial hydrograph comparison at L1; it does not establish annual water-budget closure or hydrological accuracy. Deeper scientific interpretation and learner-run Q modification remain later work. Do not add a separate `gosh_test/` workflow solely for this scheme. Confirmed contract and staged checks are in the [design specification](../../docs/upstream_inflow_scheme_design.md#d-development-and-validation-plan). This Tutorial-specific strategy is not a repository-wide testing rule for other optional schemes.

## 6. Phase 4 daily experiment reference

The current reference workflow is described in [p05-daily_inflow_tutorial.md](design/development_prompts/p05-daily_inflow_tutorial.md). Four independent experiments (CTRL, MASK, INFLOW-CSV, INFLOW-NC) each run their own 2000 cold spin-up and 2001 restart segment. The same Daily Q series is used for both inflow formats. The comparison Figure uses Vientiane, Ubon Ratchathani, and Stung Treng after checking their Base Map cells and downstream connection. Learners can copy the reference dataset before editing Q; the reference directory must not be overwritten. The preserved Agent Workflow is a developer reference, distinct from the completed learner-facing Tutorial Guide in [README.md](README.md).
