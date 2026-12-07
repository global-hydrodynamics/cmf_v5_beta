# p04b — Phase 3 Runtime Refinement

## Workflow summary

| Item | Description |
|---|---|
| Inputs | Phase 3 runtime, approved inflow contract, Mekong Tutorial Map and retained two-year CSV/NetCDF data |
| Tasks | Simplify fixed-interval record selection and update state; tighten relevant NetCDF validation; improve module readability; preserve numerical behavior; make the focused validation reproducible |
| Outputs | Refined runtime, compact developer runner, updated Tutorial/research records, and focused L1 evidence |
| Level | L1 functional completion; no annual scientific comparison |

## Agent workflow

1. Read the current `AGENTS.md`, `cama-development` and `large-model-refactoring` skills, `src_main/AGENTS.md`, `FORTRAN_DESIGN.md`, `FORTRAN_STYLE.md`, and the Phase 3 design and evidence (DT-0270/VR-0318). Treat the confirmed science, Namelist, data, and numerical contracts as fixed.
2. Refine `cmf_ctrl_upsinf_mod.F90`: use a shared interval-start representation for CSV/NetCDF, select a fixed-interval record by direct index after validating continuity, check timestep crossing against the selected interval, and avoid rewriting receiving-cell Q unless the record or file changes. Remove cache state that does not own an open file handle. Keep Restart selection derived from model time.
3. Validate NetCDF units as m³/s and reject declared `_FillValue` / `missing_value`, non-finite, and negative Q. Preserve zero Q and existing CF/time/point checks. Do not add conversion frameworks or change valid dataset schemas.
4. Apply the existing Fortran style to the refactored module: retain public entry points and scientific behavior; make procedure hierarchy, state, declarations, and WHY comments readable; keep lines within 128 characters and avoid compressed multi-statement lines. Review only directly related routing/accounting comments and correct stale statements about the two-year Tutorial data or one-decimal CTRL extraction.
5. Save a small developer runner under `tutorial/ext01_inflow_scheme/design/` that prepares temporary four-day year-boundary inputs from retained Tutorial data, runs CSV/NetCDF × SEQ/YEAR/MON/DAY, and compares model outputs against CSV/SEQ. Keep generated fixtures and outputs temporary. Add focused invalid-unit and missing-value rejection cases.
6. Build the NetCDF-enabled model and compile the directly affected binary-only and MPI-guard source paths where the available compiler environment permits. Run the focused runner and inspect code style, diffs, links, and research-record consistency.
7. Run the focused script with the repository's existing `.venv/bin/python` after the model build, then record exactly what passed and what was not repeated. Keep annual MASK/INFLOW runs, annual water-budget evaluation, scientific skill assessment, and MPI runtime outside scope.

## Completion and interpretation

The runner is implementation evidence for a short Mekong integration case, not a scientific validation or a performance benchmark. Human review is recommended; it is not an execution gate. Do not alter the scientific formulation or proceed to Phase 4/5.
