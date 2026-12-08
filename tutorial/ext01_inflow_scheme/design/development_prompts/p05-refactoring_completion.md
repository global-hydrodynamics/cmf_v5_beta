# p05 — Upstream Inflow Scheme Refactoring Completion

## Workflow Summary

| Item | Description |
|---|---|
| Purpose | Consolidate the completed Phase 0–4 refactoring and its evidence without new feature work or scientific validation. |
| Inputs | `AGENTS.md`, current design and Tutorial documents, Phase 0–4 tasks/decisions/reports/validation records, and the current Git/public-status state. |
| Tasks | Reconcile the final contract; distinguish implemented, tested, and untested scope; update Knowledge Gap states and record future work; mark completion at the status level supported by Git. |
| Outputs | This completion prompt, `AI_work_report/05-refactoring_completion.md`, updated design/Tutorial/status/Knowledge Gap records, and a Phase 5 task entry. |
| Validation | Static path, terminology, and research-record checks only. Do not build or run CaMa-Flood. |

## Example Agent Prompt

> Complete Phase 5 documentation and research-record consolidation for the Upstream Inflow Scheme. First inspect the current branch, the fetched `origin/main:docs/dev_status.md`, applicable repository/tutorial rules, and the Phase 0–4 evidence. The maintainer has decided that feature development for this refactoring is complete through Phase 4; Phase 5 is documentation-only.
>
> 1. Summarize Phase 0 specification, Phase 1 map preprocessing, Phase 2 dataset preparation, Phase 3 runtime, and Phase 4 Daily Tutorial experiments using existing task and validation records. Do not claim work or validation that those records do not support.
> 2. Reconcile `docs/upstream_inflow_scheme_design.md`, `tutorial_design.md`, and `inflow/README.md` with the final contract. The current Tutorial reference is Daily, 24-hour, `SEQ`; the runtime supports Hourly and other fixed intervals and `SEQ/YEAR/MON/DAY`. External Q is supplied to the river, ordinary runoff stays active, the `runoff` diagnostic includes external supply, `upst_mask` is diagnostic, CTRL and INFLOW need not match exactly, and MPI execution is unsupported.
> 3. Summarize which behavior was functionally tested, which configurations were compile-checked only, and what remains unverified. Keep annual water-budget closure, bifurcation-cut effects, observational science evaluation, a learner-owned Q-change run, MPI execution, and a general-user Tutorial Guide as future work where evidence requires.
> 4. Reconcile KG-0042 and KG-0043 with the Phase 3–4 evidence. Retain non-blocking unresolved scientific work; do not close a gap merely because feature work is complete.
> 5. Update the current branch's `docs/dev_status.md` honestly. `origin/main` is authoritative: do not describe a branch-local milestone as publicly registered unless it appears there.
> 6. Add the task/event/decision records and a concise completion report. Do not add a new scientific Validation Record, execute the model, alter code/data/Figures, write the full Tutorial User Guide, or begin future work.
>
> Finish after static documentation/link checks and the research-record validator. Report any pre-existing repository-wide validator errors separately from errors introduced by this task.
