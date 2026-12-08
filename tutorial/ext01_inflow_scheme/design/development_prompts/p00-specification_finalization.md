# p00 — Upstream Inflow Specification Finalization

This developer workflow records the Phase 0 specification work. It is not a learner manual and does not implement the feature.

## Workflow Summary

- **Inputs:** Maintainer-confirmed Phase 0 instructions; the retained legacy survey and source; current v5 Map, Fortran I/O, time, GOSH, and Tutorial guidance.
- **Tasks:** Preserve legacy evidence; distinguish confirmed v5 behavior from implementation checks; update the design specification and Tutorial outline; record maintainer decisions and task evidence.
- **Outputs:** `docs/upstream_inflow_scheme_design.md`, `tutorial/ext01_inflow_scheme/tutorial_design.md`, this workflow record, and linked research records/status.

## Agent Workflow

1. Read repository/component instructions and existing source/design evidence. Use the current v5 branch; do not rely on archived v4 rules as current authority.
2. Preserve the legacy survey as historical evidence. Record where manual and source disagree, without converting the discrepancy into a v5 requirement.
3. Apply the confirmed contract in the design: river-only external Q at an active cell with local runoff retained; fixed-interval mean Q; point/mask/mode semantics; bifurcation endpoint behavior; modular scenario NetCDF overlay; CSV standard with optional NetCDF; Serial/OpenMP support and no MPI; and the Tutorial experiment sequence.
4. Put decisions that are already confirmed under the specification. Put only code/runtime checks that remain to be executed under implementation checks. Do not ask the maintainer to decide those confirmed requirements again.
5. Keep the Tutorial document at learning objectives, experiment outline, learner-created exercise, and broad progression. Do not draft individual activity implementations, scripts, figures, or a learner manual in Phase 0.
6. Update the existing knowledge-gap records to distinguish specification resolution from later implementation evidence. Link the prior survey, confirmed decisions, work report, and development plan rather than duplicating their detail.
7. Perform documentation/link/record consistency checks only. Do not edit Fortran, Python, Shell, Map registry semantics, data, or model outputs; do not compile, run feature tests, or simulate.

## Task metadata

This workflow corresponds to **DT-0264**, authorized on `feature/package-builder`. The maintainer's specification is recorded in **HI-0017**; the task's Work Report and static verification evidence are in DT-0264 and VR-0312. The legacy survey remains linked from the design document and DT-0263. Specifications are confirmed; implementation and scientific validation are not.
