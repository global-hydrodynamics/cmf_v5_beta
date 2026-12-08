# Phase 5 — Upstream Inflow Scheme Refactoring Completion Report

## Decision and scope

The maintainer decision recorded for this task is that the Upstream Inflow Scheme feature development needed for this refactoring is complete through Phase 4 on the representative Mekong case. Phase 5 consolidates documents and evidence only. No code, data, model output, or Figure was changed in this phase, and no new scientific validation is claimed.

The task branch is `feature/package-builder`. The fetched `origin/main:docs/dev_status.md` had no Upstream Inflow project entry at the time of review. Therefore completion is recorded as a branch-local proposal, not as a published main-branch status.

## Consolidated implementation and evidence

| Phase | Delivered capability | Evidence and boundary |
|---|---|---|
| 0 — Specification | Confirmed point, mask, fixed-interval Q, CSV/NetCDF, restart, accounting, and scope contracts. | DT-0264 / HI-0017 / VR-0312. Specification is distinct from runtime proof. |
| 1 — Map preprocessing | Point allocation; scenario-local routing overlay; `INFLOW_BASINS` and `ALL_BASINS`; diagnostic `upst_mask`; Base Map kept separate. | DT-0265–DT-0267 / VR-0313–VR-0315. Representative Mekong Map and preprocessing checks. |
| 2 — Dataset preparation | CTRL extraction and CSV/NetCDF conversion, partition tools, hydrograph. The original sample used Hourly inputs. | DT-0268–DT-0269 / VR-0316–VR-0317. Historical Hourly products remain documented as prior evidence. |
| 3 — Fortran runtime | CSV/NetCDF reading, shared fixed-interval selection, four partitions, Restart selection, river-only supply, runoff diagnostics, error handling, and runtime refinements. | DT-0270–DT-0272 / VR-0318–VR-0320. Focused tests cover the representative setup; MPI rejection paths were compile/source checked, not run in MPI. |
| 4 — Daily Tutorial experiments | Current Daily `SEQ` dataset; independent CTRL, MASK, INFLOW-CSV, INFLOW-NC workflows; 2000 cold spin-up and 2001 Restart year; daily `outflw`, `rivdph`, `pthflw`; three-site model comparison and Q-edit instructions. | DT-0273 / VR-0321. All four runs completed; CSV/NetCDF outputs and masks matched for all three products in the tested experiment. No observed discharge or water-budget closure was assessed. |

## Final contract and validation limits

The maintained specification is [`docs/upstream_inflow_scheme_design.md`](../../../../docs/upstream_inflow_scheme_design.md), with data-format guidance in [`inflow/README.md`](../../../../inflow/README.md). The model applies external Q to the receiving river cell while retaining ordinary runoff. The `runoff` output diagnostic includes the external supply; `runoffsub` does not. `upst_mask` is diagnostic; the model consumes the overlay's `nextx`/`nexty`. CSV and NetCDF share fixed-interval semantics. The current Tutorial data are 24-hour `SEQ`, while the runtime retains Hourly and other fixed intervals and `SEQ`, `YEAR`, `MON`, and `DAY`. CTRL and INFLOW results are not required to match exactly. Enabled inflow is unsupported in MPI builds.

Verified evidence is functional and configuration-specific. It includes representative preprocessing, short runtime/restart/partition checks, and the Phase 4 annual Mekong experiments. It does not establish whole-system annual water-budget closure, observational skill, general hydrological accuracy, the quantified effect of bifurcation flux crossing an upstream cut, MPI execution, or release-package/user-guide quality. No L2/L3 qualification was performed or required.

## Knowledge gaps and future work

KG-0042 remains specification-formalized with focused functional evidence; comprehensive annual water-budget closure and observational evaluation remain unverified. KG-0043 remains partially verified: Map and representative runtime behavior were exercised, but routing-cut/bifurcation flow effects are not quantified. Neither is a blocking defect for the maintainer-approved refactoring scope.

Future work may include a general-user Tutorial Guide, a learner-owned Q modification and run, use of observed flows or other inflow locations, detailed annual water budgets, spatial discharge comparisons, downscaled inundation comparisons, bifurcation exchange quantification, and Hourly-versus-Daily sensitivity. These are subsequent user-guide/scientific applications, not pending implementation requirements for this refactoring.

## Checks

Documentation links and terminology were checked statically. The read-only research-record validator was run: it still reports 19 repository-wide errors in unrelated historical rows and links, the same count observed before this task. None refers to Phase 5 records or files. Focused Markdown path checks pass. No model build, run, test suite, or scientific analysis was executed.


## Follow-up — Development material organization

The Phase 0–5 workflow prompts and the Phase 5 completion prompt, together with the Survey and Work Reports, are now organized under `design/`. Prompt contents and historical decisions were preserved; only relocation-affected links were updated. See the [development prompt archive README](../development_prompts/README.md) for the archive's purpose and authority. This documentation-only follow-up changed no code, experiment settings, data, figures, or validation evidence.
