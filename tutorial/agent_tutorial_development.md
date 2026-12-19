# Agent Instructions: Developing Executable Tutorials

These evolving instructions implement the framework principles in the [tutorial README](README.md); the human-facing process is in [How to develop tutorials](how_to_develop_tutorials.md). Tutorial-specific experiment and learning requirements belong in that tutorial's specifications. Agents investigate and fill minor implementation gaps from evidence, while scientific decisions remain with the human domain expert. For repository authorization, branch coordination, research records, and commit rules, follow the root [`AGENTS.md`](../AGENTS.md).

These shared development and source-readability principles apply to all four
series: `tutorialNN`, `extNN`, `workflowNN`, and `largeNN`. Series describe
purpose, participants, data scale, and execution environment; they do not set
different readability standards. Basic and Extension Tutorials follow the
same core coding and educational principles. Research Workflows and
Large-scale Tutorials may need more technical detail, while keeping their
scientific workflow understandable.

## Inspect and plan

- Read the tutorial's `tutorial_design.md` and inspect relevant scripts, model interfaces, bundled data, metadata, and existing tools before editing.
- Identify the intended participants and purpose from the design. The four series and their naming patterns are defined in the [Tutorial README](README.md#tutorial-series-and-naming). Agent Workflow Prompts and AI Survey/Work Reports are not universal requirements.
- Treat a tutorial specification as an executable contract: include inputs, configuration, working directories, outputs, and concrete completion checks. Keep tutorial-specific paths, experiment names, and dates in that tutorial's specification.
- For learner-facing educational Tutorials, make required participant activities explicit: what they inspect or change, starting material, any essential artifact absent initially, what they create, the transferable skill, and observable evidence of completion. For research-oriented Tutorials, specify investigation tasks and research outputs appropriate to their purpose instead of imposing a conventional learner-manual structure. Summarize educational design in the Tutorial's row in [`tutorial_requirements.csv`](tutorial_requirements.csv), interpreting its checks in context; distinguish intent from verified implementation.
- Treat the design specification as the intended user workflow and acceptance contract. Source and data show current behavior; they do not authorize scientific changes.
- Report conflicts, missing inputs, and unresolved scientific decisions instead of guessing.
- Reuse maintained tools and workflows where they fit. Avoid duplicate configurations, scientific algorithms, and general-purpose frameworks without a concrete need.
- Before creating a tutorial figure, inspect the [Visualization Gallery](../visualization/README.md) and [`visualization_catalog.csv`](../visualization/visualization_catalog.csv) for scientifically aligned methods. Reuse or adapt a suitable method; create a new method when no existing one fits. Apply the [visualization development guidance](../visualization/repository_development_guide.md) and, for visualization work, the `cama-visualization` Skill. A tutorial figure task does not authorize publication to `visualization/gallery/`.

## Implement the tutorial

- For Python work, use [Python Design](../docs/python_design.md) for workflow/configuration/data contracts and [Python Style](../docs/python_style.md) for file-local readability. Preserve tutorial-specific specifications and local instructions; these guides do not request a retroactive cleanup.

- In beginner-tutorial designs and manuals, use `make all` from `src_main/` as the standard model build/update command. Do not assume the executable is absent, and do not change the Makefile's default target to make the tutorial command work.
- For multiple experiments, keep generated files in project-specific subdirectories such as `out/${PROJ}/`. A rerun may replace that project's documented products but must preserve sibling projects and their outputs.
- Preserve scientific settings, model behavior, file formats, and established interfaces unless an approved design explicitly requires a change.
- Treat Tutorial source code as a scientific learning resource: researchers
  should be able to understand the experiment from its scripts without relying
  on the complete learner manual. Apply the shared principles below across all
  four series; follow the local Shell, GOSH, Python, and visualization guides
  for language-specific conventions.
  - **Settings:** Put commonly inspected or edited experiment settings near
    the beginning and group them by purpose. Make scientific differences
    between experiments visible; do not expose every internal parameter.
    Omit settings equal to effective model defaults only after checking
    initialization and dependencies. Retain dataset-dependent, reproducibility,
    downstream, and learning-critical settings. Put fixed workflow values
    directly where used when a Shell variable would add needless indirection.
  - **Comments and formatting:** Explain physical meaning, units, choices,
    assumptions, experiment differences, major stages, and input/output
    relationships. Prefer WHY to restating syntax, and keep generated
    Namelists understandable on their own.
  - **Comparison:** Make meaningful experiment differences visible while
    holding unrelated scientific conditions consistent.
  - **Abstraction and complexity:** Reuse maintained tools when useful, but
    keep scientific choices and processing visible. Prefer simple sequential
    workflows; avoid unnecessary frameworks, duplicate checks, manifests,
    recovery, or configuration indirection. Preserve scientifically required
    Restart continuity. Add execution management only for concrete needs such
    as long runs or HPC, and do not hide complexity in another helper.
  - **Data flow:** Identify prerequisites, working directories, major inputs
    and outputs, and dependencies between tutorial steps.
  - **Outputs and checks:** Choose variables, frequency, and period for
    learning, analysis, and scientific checks. Retain required Restart files;
    avoid unnecessary I/O and duplicate validation. Distinguish successful
    execution from learning and scientific evaluation.
- Keep filenames concise: use the required step or figure identifier plus a short, distinct subject. Avoid repeating context already clear from the parent directory or using long chains of near-synonyms.
- For learner-manual filenames and existing README migration, follow the canonical convention in [How to develop tutorials](how_to_develop_tutorials.md); do not create a separate `manual_*.md` learner manual.
- Keep runtime outputs and build products in tutorial-specific ignored locations. Track only intentional deliverables called for by the design, such as reviewed reference figures.
- For post-analysis figures, save processed data fields or series used directly in plotting under the tutorial's `out/analysis/` directory, preferably in NetCDF with coordinates, units, period, source files, and processing metadata. Plot from this saved analysis dataset where practical. Do not duplicate contextual background layers (for example, elevation used only as a backdrop) unless they are themselves an analysis result.
- **Research Workflow conventions:** A `workflowNN` is a reusable research process carried out collaboratively by researchers and AI agents. Use `pXX-*.md` for step prompts, `AI_survey_report/` for evidence and open decisions, `AI_work_report/` for execution/results/limits, `metadata/` for machine-readable settings and handoffs, and `README.md` for the research objective and step relationships. Prompts define the inputs, scientific requirements, tasks, outputs, completion conditions, and researcher decisions relevant to each step. Keep prompt/report pairs and upstream handoffs traceable; scale reports to task complexity and deliberately define which artifacts belong in a distributed workflow. These are workflow components, distinct from ordinary tutorial development records. See [workflow01-event_based](workflow01-event_based/README.md) as the current example; do not rewrite its historical prompts or reports when using it as a pattern.
- Reuse maintained GOSH workflows and follow [`gosh_test/AGENTS.md`](../gosh_test/AGENTS.md) for common conventions. If learners must learn to edit GOSH, provide a self-contained equivalent with visible settings, explain why it is duplicated, and do not copy algorithms or add an execution framework.
- Add a reset procedure only when needed for reproducible initial state or evidence collection. Limit cleanup to explicit generated paths and preserve user configuration and inputs.
- Keep complete runnable references, developer reset scripts, and developer evidence in each tutorial's `design/` directory. Keep it out of learner packages while retaining it in the GitHub development repository. Put approved expected-result images in `sample_figure/`; learner-generated figures belong in `figure/`, which starts without generated figures in the distributed package. Never include completed learner-generated maps, alternative GOSH solutions, or model outputs that remove the required learning activity.

## Execute and verify

- Run the documented workflow when the required environment and data are available. Use a disposable checkout when validation requires destructive cleanup or could overwrite valuable results.
- After implementation and proportionate functional checks, review the source
  from the intended user's perspective: are the scientific settings, workflow,
  data relationships, comments, conventions, and execution-management logic
  understandable and appropriately simple? Functional success alone does not
  establish source readability. Include this review in the existing completion
  review; it is not a separate phase, report, or functional test gate.
- Verify project isolation by placing an unrelated sentinel output beside the selected project, exercising the run/reset in a disposable checkout, and confirming that the sibling output and shared inputs/configuration survive.
- Check exit status and tutorial-specific contracts such as output files, dimensions, records, metadata, and paths in proportion to risk.
- Distinguish operational success from scientific validation. Do not invent tolerances or claim scientific correctness from a successful run.
- Record commands, environment, evidence, limitations, and failed or unavailable checks. Never report an unexecuted check as passed.
- Keep useful program logs and generated metadata available while authoring the manual; identify which logs are authoritative.

## Evolving guidance

These are working defaults, not finalized standards. Improve them when repeated experience across tutorials shows a reusable need. Keep one-off experiment requirements in the tutorial specification and avoid overfitting shared rules to Tutorial01.

Before distribution, inspect the actual package process. If no tutorial assembler exists, do not treat the v4 `doc/make_package.sh` as one; prepare and inspect a temporary learner snapshot and report that the official packaging check remains partial. Follow the three review gates in [`how_to_develop_tutorials.md`](how_to_develop_tutorials.md).

Review the tutorial registry when a tutorial is proposed, either design specification is completed or revised, implementation or learner-package contents change, and before a tutorial is marked ready to distribute. Use only `PASS`, `PARTIAL`, `FAIL`, or `NOT_REVIEWED`; do not report a planned package or learner run as verified. `R9_visualization_data_saved` records whether directly plotted post-analysis data are persisted under `out/analysis/`; contextual background-only layers are excluded.
