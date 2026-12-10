# Development Case Study — Upstream Inflow Scheme

**Purpose:** A retrospective, evidence-linked account of how the v5 Upstream Inflow Scheme reused existing development assets and produced reusable code, data, Tutorial, and documentation. This note is a qualitative case study, not a claim that the process was faster by a measured amount or that the reference experiment establishes hydrological validity.

## 1. Context and starting assets

The work migrated an optional upstream-discharge scheme into the maintained v5 architecture while preserving its scientific behavior and interfaces. It began with a legacy survey and unresolved scientific questions ([DT-0263](records/DT-0263.md)), then confirmed the data, time, routing-mask, and water-accounting contracts before implementation ([DT-0264](records/DT-0264.md)). The project proceeded through specification, Map preparation, dataset tooling, runtime, representative experiments, and documentation. The sequence is a useful Extension Scheme example, not a required phase template. See [the confirmed design](../docs/upstream_inflow_scheme_design.md) and [the Tutorial design](../tutorial/ext01_inflow_scheme/tutorial_design.md).

The development could build on an established v5 Map contract, shared tools, NetCDF and CF-time utilities, a Mekong 15-minute Map and runoff input, GOSH conventions, the Research record system, and Tutorial/manual guidance. These assets provided interfaces, workflows, and evidence to inspect before adding scheme-specific code.

## 2. Reused assets and evidence

| Reused asset | Observed use | Evidence and boundary |
| --- | --- | --- |
| Shared Map inspection and I/O | The point-setup workflow invokes `map/tools/code/analysis_river_point_info.py`; the scenario overlay generator uses the shared `mod_map_io.write_raster` writer and registered variable metadata. | [Phase 1 follow-up prompt](../tutorial/ext01_inflow_scheme/design/development_prompts/p01b-phase1_readability_and_writer_reuse.md), [DT-0266](records/DT-0266.md), and maintained `map/tools/code/param_inflow_set_map.py`. The overlay is Tutorial-local; the Base Map remains unchanged. |
| Common calendar support | The inflow runtime uses `CMF_CF_TIME_MOD` for calendar and timestamp handling rather than defining an independent CF-time convention. | `src_main/cmf_ext_upsinf_mod.F90`, [DT-0270](records/DT-0270.md), [DT-0271](records/DT-0271.md), [DT-0272](records/DT-0272.md), and [VR-0320](records/validation_runs/VR-0320.md). This is not evidence for every calendar/runtime combination. |
| Representative model inputs and workflows | The Mekong Base Map and runoff dataset supported point checks, Map preprocessing, CTRL-derived Q, and the later MASK/CSV/NetCDF experiment series. The current reference uses Daily Q and independent 2000/2001 experiment runs. | [DT-0265](records/DT-0265.md), [DT-0268](records/DT-0268.md), [DT-0269](records/DT-0269.md), and [VR-0321](records/validation_runs/VR-0321.md). The demonstrated behavior is bounded to the tested setup. |
| Focused validation methods | Short reader, partition, Restart, boundary, and format-equivalence workflows were reused and refined before annual reference experiments. | [VR-0318](records/validation_runs/VR-0318.md), [VR-0319](records/validation_runs/VR-0319.md), [VR-0320](records/validation_runs/VR-0320.md), and [VR-0321](records/validation_runs/VR-0321.md). Focused functional evidence, annual representative runs, scientific validation, and release validation remain distinct. |
| Tutorial and manual assets | Tutorial design, preserved development prompts, Manual Design, explanatory SVGs, generated result Figures, and Tutorial research records informed the reviewed User Guide. | [Manual authoring record](../tutorial/ext01_inflow_scheme/design/manual_authoring_record.md) and [User Guide](../tutorial/ext01_inflow_scheme/README.md). The conceptual schematics are not model-result Figures. |

The examples above are directly traceable to maintained files or task/validation records. Other tools mentioned in historical prompts are not treated here as confirmed reuse unless a maintained workflow or record shows their use.

## 3. Process and lessons

- **Resolve scientific contracts before coding.** The confirmed Phase 0 specification separated the intended scheme behavior from implementation choices and recorded unresolved knowledge gaps. This made the intended behavior explicit instead of leaving it to inference from legacy code.
- **Keep stages connected but bounded.** Map overlay preparation, time-series preparation, runtime injection, experiments, and teaching materials had explicit inputs/outputs. Focused checks were added at the stage that owned the affected behavior; annual experiments were reserved for the representative workflow stage.
- **Retain useful experiment assets.** The same Tutorial-owned points, overlay, daily Q, scripts, and results served as functional examples, later runtime/reference checks, visual explanation, and learner material. Exact CSV/NetCDF output agreement in VR-0321 applies to the tested pair; it is not observational validation or proof of full water-budget closure.
- **Use reviewable handoffs for manual writing.** The approved Manual Design and editable schematic diagrams served as shared design artifacts. A technical review compared them with implementation and saved evidence before the learner guide was authored and reviewed. This is one successful division of work, not a mandatory multi-agent recipe.
- **Separate useful reuse from unnecessary generalization.** The work reused existing Map I/O, calendar, GOSH, and documentation conventions, while keeping scheme-specific mask, inflow format, and runtime logic in their owning components. A Phase 1 follow-up explicitly replaced a local NetCDF writer with the shared writer and clarified validation responsibilities ([DT-0266](records/DT-0266.md)).
- **Treat human readability as part of the interface.** The reference CSV was formatted for scanning while maintained Python/Fortran readers retained compatibility; parsed values and ordering were checked, and focused reader/conversion checks are recorded in the authoring record. This supports context-dependent readable formatting, not a universal CSV-padding rule. The `CMF_EXT_*` prefix similarly makes the optional-extension role visible.
- **Expect iterative refinement.** The hourly dataset preparation was later superseded as the current Tutorial reference by the Daily workflow; runtime time-basis and boundary issues received focused follow-ups; the guide received a final readability refinement. The history shows review and correction as part of completion, not evidence that every initial proposal was right. See [DT-0268](records/DT-0268.md), [DT-0272](records/DT-0272.md), and [DT-0273](records/DT-0273.md) with their linked validation records.

The observed manual-authoring sequence was: maintainer and ChatGPT shaped the scientific and educational outline; ChatGPT prepared the Manual Design and explanatory schematics; Codex checked that design against current implementation, data, and validation records; the maintainer approved the design; Codex authored the User Guide; and the maintainer and ChatGPT reviewed it before final technical refinements. More generally, the maintainer set scientific scope and acceptance, ChatGPT supported design and prompt structuring, and Codex inspected implementation, prepared changes, and checked evidence. This summary reflects the approved workflow description and repository artifacts; it does not reproduce private chat transcripts.

The experience separates into four kinds of knowledge:

- **Existing guidance confirmed in use:** preserve scientific contracts and rationale, size validation by Development Level and risk, reuse representative inputs, and avoid equating successful execution with scientific or release validation. These are already present in the root policy and Skills; the case confirms their use in this project, not universal effectiveness.
- **Reusable supplements added:** proportionate asset discovery during survey/planning, retaining suitable representative workflows for multiple later uses, an optional design-to-technical-review-to-authoring handoff for complex manuals, and readable human-facing text interfaces where data and reader contracts permit.
- **Scheme-specific knowledge:** fixed-interval inflow timing, routing-cut and `upst_mask` semantics, the tested Mekong setup, and the Tutorial's CSV/NetCDF examples remain in the scheme design and Tutorial; they are not global rules.
- **Unverified proposals:** no measured development-time or reuse-efficiency gain is established, and the multi-role authoring workflow should remain optional until experience across more Tutorials supports broader claims.

## 4. Implications for subsequent development

A new feature survey can begin by locating the nearest existing data contracts, tools, workflow examples, and still-applicable validation evidence, then identify only the missing behavior. A representative experiment can be designed as a durable bridge between implementation checks, demonstration, future maintenance, and documentation when those purposes share the same inputs and scientific meaning. Reuse should not erase scope boundaries: a successful model run does not prove scientific validity, and a reference workflow does not prove package readiness.

A useful cycle is: v5 refactoring establishes discoverable interfaces and tools; an Extension Scheme uses those assets and leaves behind maintained implementation, reusable data/workflows, and evidence; later development can then build on both generations of assets. This is a development rationale supported by this case's file and record history, not a measured causal or efficiency result.

## 5. Evidence limits and future research

The task and validation records provide concrete evidence of implemented interfaces, focused checks, representative runs, exact CSV/NetCDF comparisons for the tested case, and the completed User Guide. They do not provide reliable totals for elapsed development time, prompt count, reused lines of code, or validation cost. No numerical productivity improvement is claimed. Recovering those measures would require a defined method and a separate, prospective or carefully scoped historical analysis.

The representative experiment does not establish observed hydrological skill, detailed whole-system water-budget closure, or the quantified effect of bifurcation exchange. MPI runtime, learner-owned Q modification, and Tutorial package/distribution validation also remain outside the completed work. These are future scientific, learner, platform, or distribution activities; they do not invalidate the documented refactoring completion.

### Key references

- [Confirmed scheme design](../docs/upstream_inflow_scheme_design.md)
- [Tutorial design](../tutorial/ext01_inflow_scheme/tutorial_design.md), [Manual Design](../tutorial/ext01_inflow_scheme/design/manual_design.md), and [manual authoring record](../tutorial/ext01_inflow_scheme/design/manual_authoring_record.md)
- [Development task index](development_tasks.csv) for DT-0263–DT-0274 and [representative experiment validation VR-0321](records/validation_runs/VR-0321.md)
- Preserved [development workflow prompts](../tutorial/ext01_inflow_scheme/design/development_prompts/)
