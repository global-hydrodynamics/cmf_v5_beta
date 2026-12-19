# CaMa-Flood v5 Tutorials

Tutorials can serve different learning and research purposes. For learner-facing Tutorials, the tutorial-specific design defines the scientific workflow and intended learning, and `<tutorial>/README.md` is the complete learner manual when one has been authored. Research-oriented workflows may instead emphasize reproducible experiments and scientific deliverables before a general learner guide is prepared. Operational success is not, by itself, scientific validation.

This is the primary learning environment for general CaMa-Flood users. The repository's [`gosh_test/`](../gosh_test/) directory is for developers who need to run model examples and perform operational checks; tutorials should not depend on outputs created there.

## Core Principles

### 1. Learning materials matched to purpose

A learner-facing Tutorial is more than a sample script. It combines a meaningful, repeatable model workflow with opportunities to inspect inputs, settings, and results. Its manual teaches the experiment and uses Learning Checks appropriate to its objectives. Educational depth varies: Tutorial01 emphasizes navigation and execution, while later tutorials can teach experiment comparison and scientific interpretation. Other Tutorial forms may need a different combination of manuals, reference experiments, workflow prompts, or research outputs.

Tutorial scripts should make the experiment's learning purpose, comparisons,
and main data flow clear while retaining reproducibility and needed scientific
checks. Omit irrelevant defaults only after confirming model behavior. The
[agent development guide](agent_tutorial_development.md) gives concise
implementation guidance; each Tutorial's design remains authoritative for its
experiment conditions and required outputs.

The same source-code readability principles apply to Basic, Extension,
Research Workflow, and Large-scale Tutorials. Their purpose and execution
scale may call for different settings and technical detail, but the scripts
should make their experiments understandable as well as executable.

### 2. Specification-Driven Development

Tutorial-specific specifications define what to execute and what participants should learn or investigate, according to the Tutorial's purpose. Shared guides define how people and AI agents develop, verify, review, and maintain Tutorial materials. Learner manuals, where intended, are derived from their specifications and checked against actual repository behavior and execution evidence.

### 3. Design principle: Minimize modifications outside the tutorial directory

Keep tutorial-specific generated files inside the tutorial directory by
default. This includes modified input datasets, model outputs, analysis
products, and figures. Avoid unnecessary changes to shared map datasets or
files owned by other tutorials. Local ownership makes it easier to reproduce
the workflow, understand which tutorial created a file, and clean up generated
products.

This is a recommended default, not an absolute restriction. An external change
may be justified by technical, scientific, or educational needs—for example,
a tutorial that teaches a shared-map levee scheme may need to add levee
parameters to a map dataset. The tutorial design should then identify the
affected files and directories, explain why the external change is needed,
describe how tutorial-generated files are distinguished, explain how existing
shared data and other tutorials are protected, and document how to reproduce
and, where appropriate, reverse the change.

### 4. AI-Assisted Generation and Continuous Improvement

AI agents can inspect code and data, implement and run workflows, collect evidence, and draft manuals. The goal is reproducible, maintainable, and improvable scientific learning material, not just reduced writing effort. Agents may resolve minor implementation and instructional gaps from evidence. Researchers retain authority over scientific decisions, and important educational decisions need human review. Generated material must be checked against code, data, and runs; successful execution does not prove scientific validity. Learner feedback, expert review, and execution findings should improve the specifications and shared guides.

### 5. Activities and evidence suited to the Tutorial

Learner-facing educational Tutorials should state observable objectives and include meaningful participant activities with completion evidence. When learners are expected to create or modify an essential artifact, the design identifies the starting materials, the artifact intentionally absent at the start, the transferable skill, and how the learner-created result is used. A research-oriented Tutorial may instead define scientific investigation tasks and research outputs; AI collaboration artifacts are appropriate when that collaboration is itself part of the learning purpose. The shared [`tutorial_requirements.csv`](tutorial_requirements.csv) is a review aid for the educational design of each Tutorial, one row per entry; interpret its checks in light of that Tutorial's purpose and current maturity.

### 6. Developer references and learner packages

The [development and distribution design](../docs/development_and_distribution_design.md) separates the GitHub developer environment, Package Additional Data and generated beta package. The beta Package Builder is implemented; the learner-file selections below are a separate educational profile, not instructions to remove developer references or research history from Git.

Keep complete runnable reference solutions and developer records in each
tutorial's `design/` directory. Keep figures used as examples under
`sample_figure/`; reserve `figure/` for learner-generated figures and leave it
without generated images in a learner package. A learner package excludes
`design/`, completed solutions, build products, modified inputs, model outputs,
and other completed learner artifacts. It includes starting materials,
required shared inputs, manuals, approved reference figures, and an empty
generated-output location where appropriate. A GitHub checkout is a developer
repository, not automatically a prepared learner package. The general beta
assembler does not apply this learner-specific file profile, and there is no
dedicated tutorial learner-package assembler. The v4-oriented
`doc/make_package.sh` is not a tutorial packager; stage and inspect learner
files explicitly rather than treating a repository ZIP or the general beta
package as a prepared tutorial package.

## Tutorial series and naming

Tutorials use four purpose-oriented series with independent two-digit
sequences. The series describe purpose, data scale, and intended execution
environment; they are not a simple difficulty ranking. In particular, `ext`
and `large` differ by data and computational scale, not by feature difficulty.

| Prefix and directory pattern | Series | Design purpose | Current example or status |
| --- | --- | --- | --- |
| `tutorialNN-short_description` | Basic Tutorials | Introduce basic operations, experiment setup, and scientific analysis using lightweight standard samples. | [Tutorial01](tutorial01-get_started/tutorial_design.md), [Tutorial02](tutorial02-mekong_netcdf_4exp/tutorial_design.md) |
| `extNN-short_description` | Extension Tutorials | Teach an individual optional/extension feature with a lightweight Mekong sample suitable for a typical laptop. | [ext01 — Upstream Inflow Scheme](ext01_inflow_scheme/README.md); [ext02 — MPI Mekong](ext02-mpi_mekong/README.md); [ext03 — Reservoir Operation Scheme](ext03-reservoir_operation/tutorial_design.md) — Phases 2–6 implemented; visualization and learner manual remain future work |
| `workflowNN-short_description` | Research Workflows | Show a reusable, end-to-end scientific workflow for a research question, combining external data, map preparation, simulation, evaluation, and visualization as needed. | [workflow01 — Event-based Flood Evaluation](workflow01-event_based/README.md) |
| `largeNN-short_description` | Large-scale Tutorials | Use Package Additional Data for regional/global, long-duration, high-resolution, or large parallel experiments on workstations or HPC systems. | `large01-mpi_global` is planned; implementation has not started. |

Do not rename existing directories solely for naming consistency; the
`tutorial11-event_evaluation` → `workflow01-event_based` move is an explicitly
approved exception. [Guide01](guide01_how_to_develop_tutorial/README.md) is a
contributor learning resource, not a fifth Tutorial series. Development Level
L0–L3 describes implementation and validation scope, not Tutorial category or
learner difficulty.

### AI-assisted development and AI-assisted research

**AI-assisted development** means using AI as a development method to create or maintain model features, Tutorials, scripts, visualizations, and documentation. It does not make AI collaboration a learning objective, and prompts or AI Survey/Work Reports are not universal Tutorial deliverables. Development evidence can use the repository's research framework.

**AI-assisted research** means Tutorial participants use AI to conduct scientific research, such as investigating an event, preparing data, running experiments, and reviewing results. Collaboration methods and scientific decision-making are part of the learning objective; Agent Workflow Prompts or research reports may therefore be useful Tutorial materials. An AI-developed Tutorial and a Tutorial about AI-assisted research are distinct.

The categories and recommendations above are provisional design principles. They are not exhaustive, mutually exclusive, or a new acceptance checklist. Select requirements by the Tutorial's goals; keep L0–L3 development and validation decisions separate from learner level.

## Current status

The examples in the series table are at different development stages. Tutorial
specifications and the registry report their current implementation and
distribution status; a listed example is not by itself a claim of release
readiness.

## Contributor learning resource

The numbered tutorials teach people how to use CaMa-Flood. [Guide01 —
Developing Tutorials with Chat AI and Agent AI](guide01_how_to_develop_tutorial/README.md)
documents the contributor workflow and keeps its numbered development
history. The actual river-depth sensitivity tutorial is
[Guide01 Workflow Example](guide01_workflow_example/tutorial_design.md), at
the same directory level as Tutorial01 and Tutorial02. It demonstrates the
development process but is not, by itself, a separately maintained or fully
validated Tutorial03 package.

## Documentation Structure and Contributing

| Documents | Responsibility |
| --- | --- |
| This `README.md` | Framework principles, overview, and tutorial index. |
| [`how_to_develop_tutorials.md`](how_to_develop_tutorials.md) | Human-facing development and review workflow. |
| [`agent_tutorial_development.md`](agent_tutorial_development.md), [`agent_manual_authoring.md`](agent_manual_authoring.md) | Reusable AI instructions for executable tutorials and learner manuals. |
| `<tutorial>/tutorial_design.md`, `<tutorial>/design/manual_design.md` | Tutorial-specific experiment and educational design, including required learner actions and completion criteria. |
| `<tutorial>/README.md` | Complete learner-facing manual when the Tutorial is designed to include one. |
| [`tutorial_requirements.csv`](tutorial_requirements.csv) | One-row-per-tutorial summary and design review of learner objectives, required operations, provided materials, intentionally absent artifacts, learner results, and compliance checks. It is a review aid, not a replacement for the individual specifications. |

The registry columns group as follows:

| Column group | Meaning |
| --- | --- |
| `tutorial_id`, `tutorial_directory`, `tutorial_title`, `development_status` | Identify the tutorial and summarize its current maturity. |
| `learning_objective`, `required_learner_action`, `provided_starting_material`, `intentionally_missing_artifact`, `learner_generated_artifact`, `transferable_skill`, `expected_result` | Describe the intended educational design: what learners do, what is present or absent, what they create, and what they should be able to reuse and observe. |
| `R1_learning_objective` through `R8_learner_reproduction` | Assess each shared educational requirement using evidence from the current files and workflow. |
| `tutorial_design_check`, `manual_design_check`, `package_check`, `remaining_issues` | Summarize whether each specification explains the required work and whether the available learner materials support it; list gaps explicitly. |

Compliance values are `PASS`, `PARTIAL`, `FAIL`, or `NOT_REVIEWED`. Use `NOT_REVIEWED` when the relevant evidence has not been inspected; do not mark a package check `PASS` because a package is only planned. The educational-design fields record intended outcomes, while compliance cells record the evidence-supported current state.

Review the registry when a tutorial is proposed, when Tutorial Design or Manual Design is completed or revised, when implementation or learner-package contents change, and before a tutorial is marked ready to distribute. The registry is a lightweight design review tool, not a replacement for each tutorial's specification and not an automated updater target.
| [`tutorial_requirements.csv`](tutorial_requirements.csv) | One-row-per-tutorial audit of educational design and specification/package requirements. |
| `<tutorial>/design/` | Developer-only reference solutions, reset tools, evidence, and design history; excluded from learner packages. |
| `<tutorial>/sample_figure/`, `<tutorial>/figure/` | Packaged reference figures and learner-generated figures, respectively. |

Start with [How to develop tutorials](how_to_develop_tutorials.md) to contribute. Tutorial01 is a beginner example; Tutorial02 demonstrates a more advanced scientific comparison. Keep their specific scientific and educational decisions in their own specifications.

## Tutorial02 visualization setup

The annual maximum discharge example uses the optional CMF Shade-Rainbow
colormap. From the CaMa-Flood repository root, install the local package into
the Python environment used to run the visualization scripts, then launch the
Tutorial02 visualization bundle:

```bash
python -m pip install -e ./visualization/cmf_colormap
bash tutorial/tutorial02-mekong_netcdf_4exp/v00-visualize_all.sh
```

The model output and scientific calculations are unchanged; only the selected
figure's color map is provided by the shared package. See the [CMF Colormaps
guide](../visualization/cmf_colormap/README.md) for installation details and
palette limitations.
