# CaMa-Flood v5 beta development rules

This file is the authoritative development policy for human developers and AI coding agents. Historical README instructions and branch conventions do not override it. Keep development rules here; other documents should link here instead of restating them.

## Development and distribution design

Before an important change to architecture, packaging, test-data placement or contribution workflow, read [the maintained design specification](docs/development_and_distribution_design.md). It states intended specifications and current implementation limits; do not advertise planned tools as implemented. Keep the GitHub development repository, Package Additional Data and generated user package distinct. Prefer the existing map/input/workflow directories; avoid unnecessary relocation or duplicated test datasets. Additional data and ordinary generated artifacts must not enter Git inadvertently; approved small fixtures/reference outputs follow the data and test rules below.

If a design change is needed, present its reason, alternatives and compatibility consequences to the maintainer before dependent implementation. Reflect an approved decision in the design specification and preserve its history under research. Current policy belongs here; design rationale belongs in that document. V5 work uses `global-hydrodynamics/cmf_v5_beta` and base branch `main`; do not modify the v4 maintenance repository.

Before work in a component, check for `AGENTS.md` files along the target path and follow their links to the directly relevant guidance. Use the [development rules index](docs/development_rules_index.md) to find each document's role; it is a navigation aid, not a replacement authority. The [`cama-development` Skill](.agents/skills/cama-development/SKILL.md) routes agents to current rules without duplicating them. Combine it with task-specific Skills when applicable; keep this file's approval and repository policies authoritative.

External contributors use the fork/feature-branch workflow in [CONTRIBUTING.md](CONTRIBUTING.md). Local experiments and private contribution branches do not need dashboard registration. The project approval, persistent shared-branch and work-claim procedures below govern maintainer-coordinated projects and agent assignments; they are not a requirement to register every external experiment. These guidelines do not authorize an agent to create/switch branches, merge, or publish outside its assigned scope. Human and AI contributions use the same focused-diff, testing and review principles.

The authoritative additional-data explanation is [package/PACKAGE_DATA_README.md](package/PACKAGE_DATA_README.md), maintained in Git and intended for a separately instructed copy to cmf_v5_package_data/README.md. By default, agents must not directly edit the external additional-data store. Dataset registration/changes update package/package_data.csv and, as needed, that Git-managed README; see [the package guide](package/README.md#authoritative-readme-for-the-additional-data-store).

## 1. Approval and autonomous execution

Before implementation, a maintainer must approve the project, its persistent working branch, and its scope. Record that approval and its boundaries in the linked GitHub Issue/PR when one is used, or in the project plan and `docs/dev_status.md` when it is not. The record should identify the intended outcome, owner, main files/modules, and acceptance checks. An approved scope can contain many tasks and commits.

### Maintainer-led v5 refactoring period

Until the maintainer declares this focused refactoring period complete, maintainer-directed v5 development uses the existing `feature/package-builder` branch as its approved shared branch. A direct maintainer task authorizes its stated scope; do not create a topic branch or require a separate project registration or publication of a status row to `origin/main` before implementation. Maintain status and research records on the project branch. This exception changes only project-registration and branch prerequisites; all other approval, preservation, validation, coordination, and publication rules remain in force. Never push directly to `main` or rewrite shared history.

This period-wide exception supersedes the ordinary registration and branch prerequisites below only for maintainer-directed tasks on `feature/package-builder`. When the maintainer declares the period ended, ordinary project-registration and branch rules apply again.

Once approved, agents may inspect files and dependencies, implement changes, run appropriate tests, fix issues found within scope, make logically organized commits, push to the designated project branch, and update development status. Do not ask again for each routine step. A task-specific restriction, such as “documentation only” or “do not commit or push,” still applies.

Obtain explicit maintainer approval before:

- Creating any additional working branch, including a replacement or temporary coordination branch.
- Substantially changing project scope.
- Merging into `main`.
- Force-pushing or rewriting shared history.
- Deleting a shared branch.
- Intentionally changing established numerical behavior.
- Breaking backward compatibility.
- Changing a public interface or distribution format.

State the concrete proposed change and its compatibility or numerical consequences when requesting approval. Continue independent work already within scope while a decision is pending. Testing does not authorize an intentional numerical change or a scope expansion. Report out-of-scope findings in the project issue when one exists, or in the project status/completion report; do not silently fix them.

For multi-stage work coordinated by the maintainer, ChatGPT, and Codex, use the reusable review and handoff protocol in [`docs/ai_development_workflow.md`](docs/ai_development_workflow.md).

## 2. One project, one persistent working branch

Use one registered working branch per project across tasks, commits, developers, and AI sessions. Do not create a branch for every task or session. Historical branches need not be renamed or reorganized.

Before making changes:

1. Inspect the repository root, current branch, worktree changes, and remotes.
2. Read the current authoritative registry from `origin/main:docs/dev_status.md`, the linked project issue if one exists, and the relevant source files. For substantial development, check existing GitHub Issues and open Pull Requests for overlapping work. Fetch `origin` when available to refresh remote-tracking refs; fetching must not switch branches or alter working files.
3. Confirm the current branch exactly matches the project's registered working branch and that the assignment is within approved scope. During the [Maintainer-led v5 refactoring period](#maintainer-led-v5-refactoring-period), a direct maintainer task on `feature/package-builder` is the approval and branch authority; separate project registration and publication of a row to `origin/main` are not prerequisites.
4. Check overlapping file/module ownership and current work claims in the project issue if one exists, or in the project status record and maintainer coordination.

Outside the maintainer-led exception, if the branch does not match, registration/approval is missing, or records disagree, ask for clarification before edits. Do not automatically create or switch branches, even when the expected branch already exists. If the remote cannot be checked, disclose the limitation and resolve coordination uncertainty before edits to shared or overlapping work.

A maintainer may explicitly authorize a bounded documentation/bootstrap task on the current branch before registration. Treat that as an exception for that task only; it does not approve a persistent project branch or future implementation. The initial creation of these two policy documents is such a documentation task and carries no authorization to commit or push.

Preserve other contributors' work. Never reset, clean, stash, overwrite, or commit unrelated changes to make the checkout convenient. Stage only intended files or hunks. Before pushing, check the remote project branch for intervening changes. Fast-forward a clean checkout when appropriate; if histories diverge, coordinate integration with the owner without rebasing shared commits, force-pushing, or switching branches automatically. Use explicit push destinations and never push development commits directly to `main`.

## 3. Lightweight coordination and status synchronization

### Authority

- The copy of `docs/dev_status.md` on `origin/main` is the authoritative project registry and coordination-dashboard snapshot. Copies on project branches are proposals or snapshots, not independent authorities.
- An Issue supplements coordination; it cannot silently override an approved branch or expand scope. Registry changes require maintainer approval and publication.

### GitHub Issues for Major Development Tasks

Creating a GitHub Issue is recommended but optional for substantial development tasks. When created, briefly describe the purpose and scope, planned changes and potentially affected components, responsible developer and working branch if known, and dependencies or potential conflicts. Link it from the project row and use it for assignments, blockers, and progress.

Before substantial development, check existing Issues and open Pull Requests for overlapping work. Use Issues for coordination and progress tracking; maintain technical specifications and implementation details in repository documentation. The project, branch, and scope still require maintainer approval. Record that approval in an Issue/PR when used, or in the repository project plan and `docs/dev_status.md` when no Issue/PR is created.

Do not introduce a custom coordination service, bot, or separate branch for status management.

### Updating and publishing status

1. For a material change in progress, ownership, affected modules, conflicts, or next actions, update the project issue if one exists. Keep a concise current summary there; use comments for work claims and decisions. If no issue exists, update the branch-local project status proposal or appropriate project document. Do not log every command or coding session.
2. If the dashboard row needs changing, propose a minimal row update on the already approved project branch or provide the exact proposed row in the issue, when one exists, if a file change is inappropriate. Check the current `origin/main` row first. Do not replace the dashboard with a stale branch copy.
3. The maintainer reconciles proposals against current rows and publishes approved dashboard updates to `main`. This can be a maintainer-authored documentation-only commit, or part of an explicitly approved PR merge from the existing project branch. A status update must not pull unfinished implementation into `main`. Agents do not directly push to `main` or create coordination branches.
4. The maintainer records the publication commit in the project issue when one exists; otherwise the published dashboard is the record. Subsequent sessions read the registry from `origin/main` even if the local project-branch copy is older. Never merge or cherry-pick another project's implementation just to obtain status Markdown.

Publish when a project is registered, ownership/branch/scope boundaries change, a significant conflict or blocker appears, or a project reaches a milestone or completion. Between publications, the issue is the latest progress source when used; otherwise consult the current project status and plan. Branch and owner changes are not effective merely because they appear in an unmerged proposal.

### Parallel work

The project owner coordinates task assignments. Before editing, identify the task, assigned files/modules, and any overlap in the project issue if one exists, or in the status/plan otherwise; check for an existing claim. Resolve overlaps with the owner before editing the same files. GitHub comments are coordination records, not an atomic lock, so conflicting or simultaneous claims need explicit resolution.

Use separate checkouts/worktrees of the same approved branch when concurrent work requires isolation, subject to the execution environment's permissions. Do not share one mutable checkout between concurrent writers. Worktree creation must not create another branch. Coordinate commits and pushes so each writer incorporates the published branch head before publishing. A separate project that needs its own branch requires explicit approval and registration.

## 4. Preserve development knowledge

When a maintainer confirms an important technical specification, record the confirmed decision, rationale, and constraints in the appropriate technical documentation. Distinguish verified facts, confirmed design decisions, assumptions, and unresolved questions. Link relevant source, tests, Issues, or Pull Requests where useful. Update an existing authoritative document instead of creating duplicate or contradictory explanations. Keep this policy and `docs/dev_status.md` concise; link to detailed technical documentation.

Do not treat informal discussion as a permanent design decision unless the maintainer confirms it. Before asking a technical question, consult the relevant documentation and source code. Ask only when the answer cannot be reliably established there or a new design decision is required.


### Maintainer questions and decision management

Investigate technical questions using documentation, source code, and available test data first. Do not spend excessive time investigating undocumented scientific knowledge or design decisions. Classify unresolved questions as:

- **Blocking:** needed to proceed safely, affects architecture, or could cause substantial rework. Ask promptly before affected work proceeds; explain the decision and consequences.
- **Important:** affects a specification or design choice, while independent work can continue. Record and raise at the next appropriate milestone.
- **Documentation:** background, provenance, or clarification that does not affect current implementation. Group for review at the end of the task or phase.

Record non-blocking questions in the relevant technical document under **Open Questions**, explaining why each answer matters and what work can continue. Group related questions and avoid repeated interruptions. Continue unrelated work while a blocking decision is pending. When the maintainer answers, record confirmed facts and rationale, update or remove resolved questions, and do not ask again unless new evidence reveals a contradiction.

At completion of a substantial task or development stage, run the brief **Knowledge-gap review** in [`docs/ai_development_workflow.md`](docs/ai_development_workflow.md). Record material questions before resolving them, including source references and why the answer matters. At handoff, list unresolved scientific or architectural questions; unrelated work need not wait for non-blocking answers. Link resolved questions to their discovery trigger, evidence, interpretation, and formalization. Record a completed review with no material new gaps; never invent questions or findings.

## Scientific Design Rationale Review

Optional AI workflows for documenting scientific and algorithmic design intent:

- [`docs/ai_workflows/scientific_why_discovery.md`](docs/ai_workflows/scientific_why_discovery.md) identifies undocumented Why questions in source code.
- [`docs/ai_workflows/scientific_why_documentation.md`](docs/ai_workflows/scientific_why_documentation.md) verifies rationales through maintainer interaction and documents them.

These detailed workflows are optional and must be invoked explicitly; do not run them automatically during ordinary development, refactoring, or formatting. They do not replace the brief milestone Knowledge-gap review required above. When invoked, read and follow the corresponding workflow document.

## 5. Technical boundaries for CaMa-Flood

Preserve the existing architecture unless the approved task justifies changing it:

- `src_main/`: v5 numerical core; `cmf_drv_*` lifecycle and advancement, `cmf_ctrl_*` orchestration/I/O, `cmf_calc_*` calculations, and `yos_cmf_*` shared state.
- `config/` and `gosh_test/`: current v5 build configuration and execution workflows; historical v4 settings/scripts remain references.
- `map/`, `inp/`, `etc/`, and `tools/`: preprocessing, forcing preparation, optional schemes, analysis, and utilities.
- `doc/`: existing user and technical documentation. `docs/dev_status.md` is the coordination dashboard; do not move or duplicate `doc/` to create a new documentation hierarchy.

Prefer small, independently reviewable changes. Existing Fortran, namelists, Makefiles, and shell scripts are valid mechanisms. Do not introduce frameworks, dependencies, configuration layers, or broad rewrites without a concrete need in the approved scope.

Treat the following as established contracts: public driver/coupler routines, namelist names and defaults, script entry points, paths expected by workflows, variable names/units/meaning, binary layouts, NetCDF conventions, restart precision and contents, and distribution formats. Preserve legacy aliases unless a compatibility change has been approved.

For the approved v5 model-source and simulation-workflow project, preserve the historical v4 source and scripts as references; the relocation of root `src/`, `gosh/`, and `adm/` into tracked `legacy/` is complete (commit `29b889c4`). New model-source development belongs in `src_main/`; developer-oriented model execution and operational checks belong in `gosh_test/`, while learner-facing workflows belong in `tutorial/`. Do not copy over or edit the legacy paths. The project-specific boundaries, Phase 0 plan, and persistent branch are recorded in [`docs/model_source_workflow_plan.md`](docs/model_source_workflow_plan.md) and [`docs/dev_status.md`](docs/dev_status.md).

For numerical refactoring, preserve precision kinds, arithmetic and reduction order, limiters, adaptive time stepping, state-update order, and coupling/restart timing. Storage is intentionally double precision in important paths even when other calculations use single precision. Moving a call can change the numerical method. Do not mix numerical changes with cosmetic cleanup.

For optional schemes, identify initialization, state ownership, outer/adaptive time-step hooks, forcing, output, restart, and unsupported combinations. Test disabled-scheme behavior as well as enabled behavior where data permit. Do not assume compile-time flags and runtime switches are interchangeable.

Preserve the separation between source development and downloadable data-rich distribution packages. Do not add large datasets, generated model outputs, build products, credentials, or local environment paths to commits. New test fixtures need a clear purpose, size, provenance, and redistribution permission.

## Shell Script Design Principles

**Workflow message spacing:** Always insert one blank line immediately before each `cmf_check_init`, `cmf_check_step`, and `cmf_check_success` call. These calls mark workflow boundaries and must be visually separated from preceding assignments, checks, comments, or commands. Do not add unnecessary blank lines between a step heading and the command it introduces.

The following are recommended, not mandatory, practices for community shell contributions: keep scripts human-readable as automated terminal-command sequences; make scientific settings easy to find; prefer direct executable calls; avoid unnecessary defensive boilerplate; and place validation and detailed errors primarily in the program that reads the data. Use recognizable progress headings, stop on fatal errors, report clear success or error summaries, and return nonzero status for fatal program errors where practical. These recommendations do not apply retroactively to community or historical scripts.

For all new or modified v5 Shell wrappers under `map/`, write a readable sequence of commands that a human would run manually. Shell handles user settings and command orchestration; input-file checks, resolution validation, metadata checks, scientific processing, and detailed diagnostics belong in the consuming Fortran or Python program. Do not add defensive Shell validation, automatic fallback, or a general argument parser unless the task explicitly requires that interface. Preserve explicitly required CLI interfaces and lightweight execution failure handling (`set -eu`, exit summaries and safe cleanup). Group commands into meaningful blocks with blank lines and short comments. Keep user settings near the top, then mark the transition to implementation with the three-line `User settings end here` separator; leave a blank line before and after major separators. Keep error traps distinct from processing logic and add an `End of error handling.` separator after signal traps where a trap block exists.

Separate logically distinct operations with a blank line, even when a block contains only one or two commands. Keep the commands belonging to one processing step together. Use three-line comment separators for major sections and simple whitespace for smaller transitions. For visible workflows, use accurate `[STEP n/N]`, `[SUCCESS]`, and `[ERROR]` messages. Start step and success banners with a newline, leave a blank line between major stages, and keep useful program output visible without reformatting it. Preserve the original command order and avoid extra comments, decorative separators, or abstractions added only for appearance. These conventions apply to future v5 scripts as well as readability updates to existing scripts. Keep `set -eu`, simple argument handling and loops, and safe cleanup; do not sacrifice correctness or reproducibility for brevity. See [`docs/ai_development_workflow.md`](docs/ai_development_workflow.md) for the agent defaults and workflow-message convention.

For user-editable settings, use one introductory comment per related group and concise, aligned inline comments for each assignment. Include units, allowed values, and coordinate/index conventions where relevant. Keep related settings together and leave blank lines between different groups; use preceding full-line comments only when the explanation is too long for an inline note. For v5 Shell wrappers, provide a clearly identifiable `User settings` section near the beginning and prefer explicit `VAR=value` assignments for user-editable scientific and experiment settings. Avoid unnecessary environment-variable fallbacks such as `${VAR:-default}`; preserve and document them only when they are intentional interfaces required by existing invocation workflows. Clearly separate user settings from internal paths and runtime variables. Keep scientific data processing in Python or Fortran, with Shell primarily handling configuration and workflow orchestration. Favor readability and predictable behavior over defensive generality.

Repository setup scripts should diagnose and explain before changing local files. Preserved v4 Makefiles retain their original `adm/Mkinclude` assumptions and are not supported v5 entry points; v5 Makefiles use the ignored machine-specific `config/Mkinclude` and must not silently fall back to v4 settings. Do not modify either active configuration automatically. The Fortran setup helper may write an ignored root-level `Mkinclude` only after an interactive confirmation; for v5, the user activates it by copying it manually to `config/Mkinclude`. The Python setup helper installs packages only into the repository-local `.venv/`, asks before creating or updating that environment, and runs diagnostics without modifying files when no terminal is attached.

Explain non-obvious shell syntax with short practical comments, including command substitution, `${VAR:-default}`, `${VAR##*/}`, `set --`, `trap`, and `CDPATH= cd ...` when they appear. Prefer explicit POSIX shell expressions over clever compact forms, without sacrificing correctness, portability, safe cleanup, or intentional interfaces.

Within `script_analysis/`, use `a00-link_codes.sh` to create a relative `code` symlink to the shared `map/tools/code/` directory; it must not copy or compile executables, overwrite real files/directories, or delete old local files. Treat `a01`–`aXX` as command-line examples: show the working directory and print the exact, safely quoted command immediately before invoking the shared executable through `./code/analysis_*` where the program's working directory allows. Keep `OUT_DIR="out_analysis"` as the default for generated example outputs, create it when needed, and ensure both the script-local default and map-root alternative output directories are ignored by Git. Respect program-specific working-directory requirements and explain any necessary path exception in the example and its README.

## Map metadata maintenance

When adding or changing map-related readers, writers, preprocessing products, or model map interfaces, inspect and update [`variable_table/map_variables.csv`](variable_table/map_variables.csv) and the responsible module README. Keep verified facts distinct from provisional fields, and record distribution role separately from packages where a product was observed; see [`variable_table/map_metadata_spec.md`](variable_table/map_metadata_spec.md).

The maintainer manually controls the map registry's workflow-status column, currently named `workflow_stage` in `variable_table/map_variables.csv`. Codex may read it but must not edit its values, including when adding or revising registry rows. If the status appears stale or a new row needs a status, leave it unchanged or blank and report the suggested update to the maintainer. Preserve the existing column values during CSV edits and do not infer or set `default` from file presence.

The v5 model output-variable inventory is [`variable_table/output_variables.csv`](variable_table/output_variables.csv). Future CTL-generation tools should locate it relative to the repository root (`${CMF_BASE}/variable_table/output_variables.csv`).

## Shared Fortran Module Naming (`map/tools/code/`)

Name shared Fortran module source files in `map/tools/code/` with the `mod_` prefix (for example, `mod_map_color.F90`). This convention is limited to shared module source files in this directory; it does not apply to main-model files under `src/`, programs, or files in other directories. A source filename rename does not require renaming its internal Fortran module or procedures unless a task explicitly approves that interface change.

## Fortran coding conventions

For implementation, feature development, or refactoring under `src_main/`, read [`src_main/FORTRAN_DESIGN.md`](src_main/FORTRAN_DESIGN.md) and apply its project-wide design conventions. Follow [`src_main/FORTRAN_STYLE.md`](src_main/FORTRAN_STYLE.md) for local formatting while writing or changing code, and follow [`src_main/AGENTS.md`](src_main/AGENTS.md).

For a dedicated final formatting pass, read [`src_main/FORTRAN_STYLE.md`](src_main/FORTRAN_STYLE.md) and focus on the target file. Do not repeat a project-wide design review unless a concrete issue requires it. Preserve scientific behavior, interfaces, data contracts, and runtime behavior; report semantic ambiguities or suspected design defects separately.

## Tutorial development plan

The proposed v5 tutorial workflow and its current decisions are documented in [`docs/tutorial_development_plan.md`](docs/tutorial_development_plan.md). Treat Tutorial 02 as an illustrative outline until its experiment specification is checked against source code and data in a separately scoped task.

## Shared visualization resources

Before creating or substantially modifying a CaMa-Flood visualization, consult [`visualization/visualization_catalog.csv`](visualization/visualization_catalog.csv) for related methods and read [`visualization/figure_making_guideline.md`](visualization/figure_making_guideline.md) for shared scientific and visual conventions. Identify an adapted method by both its current catalog ID and a natural-language description; IDs may change. Follow [`visualization/repository_development_guide.md`](visualization/repository_development_guide.md) when adding or updating projects in `visualization/`: track generated project-local PNGs under `<project>/figure/`, and add, replace, or remove Gallery figures only with explicit user authorization. A successful run or `Tested` catalog status is not publication approval. These resources also apply to tutorial and manual figures, but do not require tutorials to import scripts from the Gallery.

For Visualization development tasks—including creating or modifying figures, updating the Gallery or catalog, and visualization work in Tutorials—use the [`cama-visualization` Skill](.agents/skills/cama-visualization/SKILL.md). It provides the task workflow and checks for the formal guides above; it does not replace them.

## Source Code Readability for `map/tools/`

For maintained preprocessing code in both `map/` and `inp/`, follow the
[shared preprocessing conventions](docs/preprocessing_code_conventions.md)
and the applicable [map](map/AGENTS.md) or [input](inp/AGENTS.md) instructions.
That guide adapts portable design principles, language-specific readability
and component data contracts; it does not impose the model's architecture or
formatting on standalone tools. Development policy remains in this file.

## Fortran Source Readability

Fortran declarations are a human-readable inventory of a program's data structures. Prioritize human understanding over compactness: group declarations by scientific or computational purpose, keep closely related values together (for example, `nx, ny` or `ix, iy`), and use separate declarations for variables with different meanings even when this adds lines. Use short comments and blank lines between groups. Add concise inline notes for variable roles, physical units, and important classifications when established by code or maintainer decisions; do not guess at unknown meaning. Align declarations reasonably. Use concise comments for major calculations and assumptions, not trivial operations. Long programs should use numbered headings such as `[1]`, `[2]`, and `[3]` with visible separators (`! ================================================`) to mark major stages. Keep scientific expressions and decision rules visible, and avoid helper abstractions that hide them.

For standalone tools under `map/` and `inp/`, use the local-style and
model-specific exclusions in the [shared preprocessing guide](docs/preprocessing_code_conventions.md).
The `src_main/` design/style documents continue to govern model-source code;
the preprocessing guide identifies which principles transfer to other tools.

### Python Source Readability

For new or substantially modified Python across tutorials, visualization, map/input
preprocessing and analysis tools, read [Python Design](docs/python_design.md) for
workflow architecture, scientific meaning, configuration ownership and data contracts.
Use [Python Style](docs/python_style.md) for file-local layout, docstrings, comments
and readability. These documents retain the existing Python conventions; apply
component-specific contracts and established local style without retroactively
reformatting unrelated code.

For a dedicated formatting pass, use Python Style and the target file; consult
Design only for a concrete semantic question and report that question separately.
Root approval and risk-proportionate validation policy remain authoritative.
Do not impose Fortran declaration alignment, model-specific naming or procedure
ordering on Python.

## Cross-project research logging for the v5 case study

Research logging is a long-term activity across the v4-to-v5 transition, not a feature owned by one project or branch. Preserve the common [`research/`](research/README.md) history across projects and branch transitions; no dedicated research Issue is required. Record significant discussions, approvals, instructions, implementations, knowledge discoveries, human interventions, failures, and validations, distinguishing each stage. The study's approved v5 dimensions are knowledge accessibility, reproducibility, extensibility, and governance; see [`research/study_protocol.md`](research/study_protocol.md). Do not log routine commands or every AI turn, invent unavailable history/metrics, commit raw private transcripts, or claim scientific correctness from execution alone. Have the maintainer review AI-generated discussion summaries. Use [`research/manage_records.py`](research/manage_records.py) as the routine interface for IDs, linked structured rows, narratives, retrieval, and export; see its [agent Quick Reference](research/README.md#agent-quick-reference). Preserve narrative text when repairing old records and use `python3 research/validate_records.py` for full archive validation. The validator is read-only and reports all structural errors together. Missing historical validation reports may be documented in `research/legacy_validation_refs.csv` only as evidence-linked inference; never present them as recovered validation results or redirect them to an unsupported candidate.

## CaMa-Flood v5 test design principles

Test the CaMa-Flood implementation, not the internals of its dependencies. Tests should establish that our scientific calculations, data transformations, formats, and interfaces behave correctly. Rely on guarantees provided by standard tools and external libraries; test that CaMa-Flood passes the right data and correctly interprets returned data at those boundaries.

Prioritize tests in this order:

1. **Scientific correctness:** Check equations, physical meaning, variable correspondence, units, and boundary conditions. For scientific refactors, compare against the previous implementation where appropriate, but also use independent evidence such as analytical solutions, conservation, or known physical properties when needed. Agreement with old code alone does not prove scientific correctness.
2. **Data and interface contracts:** Check CaMa-Flood's Binary/NetCDF layouts, names, types, array ordering, coordinates, missing values, restart ordering, and Driver/Coupler interfaces.
3. **Workflow correctness:** Check CaMa-Flood's path resolution, configuration handoff, command ordering, and error handling in Shell and Python workflows.

Choose test depth in proportion to the changed behavior and risk. Test runtime, compute, and maintenance burden are design costs; do not treat test count or coverage percentage as goals. Prefer small, deterministic synthetic inputs and representative samples. Use focused syntax/path checks for documentation or file-organization changes, small executions for workflow changes, contract checks for I/O changes, independent scientific validation plus appropriate regression coverage for algorithm changes, and state/order/consistency checks for Restart or Driver/Coupler changes. Run expensive integration tests explicitly when their broader coverage is needed; a full test suite is not required for every change. Treat execution and file integrity as evidence of those checks only, not as proof of scientific validity.

### Explicit L0 — Local Fix / User Validation

When a maintainer explicitly designates a task as **L0**, make the smallest
change that fixes the clearly identified problem. Inspect only the target and
its immediate dependencies. Do not run functional, regression, or end-to-end
tests, and do not create tests or fixtures; the user performs functional
validation. Do not broaden the investigation to unrelated components. A
directly detectable syntax or compilation error may be corrected, and a
focused syntax check may be used. If the change could affect scientific
calculations, data integrity, or established numerical behavior, stop and
explain why L0 is insufficient. Mandatory repository safety, approval, and
research-record rules still apply. In the completion report, state that
functional validation remains with the user. Tasks not explicitly designated
L0 continue to follow the proportionate validation guidance above.

Use a staged validation workflow: during an individual development task, run the smallest focused checks that address its CaMa-Flood-specific risks. Before a pull request or merge, run the broader relevant regression, build, and integration checks for the affected workflows and supported configurations. Reserve full-package or global-scale runs for changes whose scale or interaction risks justify them; record clearly which level was actually run.

Avoid redundant tests, tests of dependency algorithms that their providers already guarantee, duplicate coverage of existing tests, and tests brittle to harmless internal refactoring. Before adding a test, an AI coding agent must identify the CaMa-Flood-specific failure it detects, check whether existing tests or dependency guarantees already cover it, consider a smaller maintainable alternative, and judge the cost against the risk. Do not add tests that detect no implementation risk. Do not delete existing tests or weaken CI without explicit maintainer instruction.

## 6. Validation and completion

Choose checks proportionate to the change. Inspect test recipes: some existing `test` targets compile executables without running them. Do not report compilation as test execution.

Use three levels as applicable:

1. Build/unit checks: affected compiler/preprocessor paths, shell syntax, existing small numerical/I/O tests, and synthetic fixtures. For build changes, check clean and incremental builds and parallel builds when claimed to be supported.
2. Small-region regression: an explicitly identified dataset and baseline, key hydrological variables, conservation, optional schemes, and continuous versus restart execution. A dedicated approved regional regression dataset is not yet established; do not assume sample archives constitute a validated suite.
3. Full-package integration: representative distribution experiments on suitable laboratory systems, including longer runs and MPI/OpenMP where relevant. These checks need not run on GitHub Actions.

Distinguish bitwise identity under fixed compiler/library/precision/parallel settings from numerical agreement with documented variable-specific absolute and relative tolerances. Check shapes, times, missing values, non-finite values, and conservation separately. Never invent tolerances, regenerate a baseline to hide a regression, or claim numerical equivalence without evidence. Baseline selection and intentional behavior changes require maintainer agreement.

If required data or tooling are missing, state which checks were not run and why; do not claim full validation. For documentation-only work, verify paths, authority, consistency, and the changed-file list without running model simulations.

Before committing or reporting completion, inspect the diff and status for scope and unrelated changes. Commit coherent changes with meaningful messages; include supporting validation in the issue/PR or completion report. Report what changed, checks actually run and results, remaining limitations, and next actions. Update the coordination records for material changes. Completion of an implementation task does not authorize merging into `main` or deleting its persistent branch.
