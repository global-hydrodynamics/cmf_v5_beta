# Migrated legacy components

This directory preserves older v4 components after their feature workflows
were migrated to the v5 repository structure. The archived sources retain
implementation details, scientific algorithms, and design intent for
historical reference, v4-to-v5 comparison, future scientific or technical
investigation, and preservation of the refactoring history. They are not the
standard implementations for new v5 work. Use the current v5 implementation
and workflows linked below.

Migration completion means that the maintained v5 feature or workflow is
available; it does not imply that every platform, scientific question, user
guide, or broader validation case is complete.

| Archived component | Current v5 implementation and workflow | Scope notes |
| --- | --- | --- |
| [`downscale_flddph/`](downscale_flddph/ReadMe.md) | [Python depth/duration package](../../tools/downscale_flddph/README.md), its [Guide01 example](../../tutorial/guide01_workflow_example/downscale_flddph/README.md), [Tutorial 11 Step 24](../../tutorial/tutorial11-event_evaluation/p24-inundation_downscaling.md), and the [output-analysis example](../../visualization/output_analysis/README.md). | The v5 Python implementation is numerically compared with the archived Fortran reference for documented representative cases. Other maps, resolutions, and environments remain separate validation scope. |
| [`upstream_inflow/`](upstream_inflow/) | [v5 runtime design](../../docs/upstream_inflow_scheme_design.md), [dataset tools and contract](../../inflow/README.md), and the [Extension Tutorial](../../tutorial/ext01_inflow_scheme/tutorial_design.md). | Scheme refactoring and representative Daily CSV/NetCDF runs are complete and L1-validated. Broader water-budget/scientific assessment, additional learner experiments, and a general-user guide remain future work. |
| [`validation/`](validation/ReadMe.md) | Event-specific discharge and impact-timing workflows in [Tutorial 11 Steps 22–23](../../tutorial/tutorial11-event_evaluation/README.md#analysis-workflow), plus its [Step 24 inundation analysis](../../tutorial/tutorial11-event_evaluation/p24-inundation_downscaling.md). | These current workflows serve the documented Rhine event study. A general-purpose v5 package covering all three legacy comparison types, including WSE, was not found; do not infer one-to-one feature parity from these examples. |

The archived files and their original history are retained in Git. Their old
paths, build assumptions, and input-data requirements may not work after the
move. Do not use them as current v5 entry points or copy them back into the
former `etc/` locations.
