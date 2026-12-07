# Extension Tutorial — Upstream Inflow Scheme

**Status:** design outline only; no scripts, datasets, manual, or experiment results are implemented.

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

The transferable skill is separating shared Map inputs from scenario overlays and preparing a time-consistent external river-flow input. Completion should be observable from the generated overlay/dataset, run metadata, expected model outputs, and comparison artifacts defined in the later activity specifications.

## 4. Planned materials and intentionally absent artifacts

Planned at a later stage: Agent Workflow Prompt(s), reproducible processing/visualization Shells, dataset examples, scenario metadata, figures, Survey/Work Reports, and a learner manual design if needed. The exact step numbers, run period, visualization, packaging selection, and commands are intentionally not set here.

The learner's modified-Q dataset and result must be created during the activity and must not be supplied as a completed learner artifact. Reference outputs may be added only after they are generated and reviewed. This outline does not claim any tutorial activity is implemented, executable, or validated.

## 5. Validation approach

Use the Tutorial's four reference experiments for feature integration evidence; do not add a separate `gosh_test/` workflow solely for this scheme. Small focused tests are allowed for the map preprocessor, dataset readers, time selection, and water accounting. Confirmed contract and staged checks are in the [design specification](../../docs/upstream_inflow_scheme_design.md#d-development-and-validation-plan). This Tutorial-specific strategy is not a repository-wide testing rule for other optional schemes.
