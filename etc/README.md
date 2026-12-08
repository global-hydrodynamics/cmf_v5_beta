# Additional tools and specialized workflows

`etc/` contains additional CaMa-Flood tools, model-extension examples, and
specialized workflows for preparing data, analyzing results, validation,
visualization, and particular computing environments.

Some components below are remaining optional workflows, while replaced v4 components are archived under [`legacy_migrated/`](legacy_migrated/README.md). Archived code is retained for implementation and scientific-method reference, comparison across versions, future scientific or technical investigation, and preservation of refactoring history. It is not the standard v5 implementation. Use the mapped v5 workflows for current work. Additional scientific validation or user-facing guidance may remain future work even when feature migration is complete.
Their roles and requirements differ; the directory is not a single installation
or execution workflow.

## Directory guide

| Directory | Purpose | Documentation or entry point |
| --- | --- | --- |
| `legacy_migrated/downscale_flddph/` | Archived v4 flood-depth/duration implementation and workflow. The v5 package is maintained separately. | [Archive note](legacy_migrated/README.md#flood-depth-and-duration-downscaling); [v5 Python package](../tools/downscale_flddph/README.md) |
| `levee_params/` | Preprocessing and specialized runs: prepares levee parameters, estimates heights through simulation cycles, and supports levee simulations and downscaling. | [Levee preparation guide](../doc/levee.md) |
| `n-year_flood_depth/` | Postprocessing: fits distributions to annual maxima and estimates flood depth for selected return periods, with downscaling and plotting. | [Main workflow](n-year_flood_depth/script/main.sh); [user guideline](../doc/CaMa-Flood_Guideline.md#44-flood-hazard-map) |
| `legacy_migrated/old_levee/` | Historical levee-parameter, simulation, analysis, and downscaling examples. Check their parameter conventions against the model version before reuse. | [Parameter example](legacy_migrated/old_levee/x01-levee_param_simple.sh); [simulation example](legacy_migrated/old_levee/s01-simulation_sample_param.sh) |
| `options_HPC/` | Computing-environment workflows: MPI partition preparation and run examples, vector-processor options, and floating-point reproducibility notes. | [Guide](options_HPC/README.md) |
| `legacy_migrated/result_mapping/` | Visualization: plots spatial model output from plain-binary or NetCDF files. | [Binary example](legacy_migrated/result_mapping/s01-mapping_plot_binary.sh); [NetCDF example](legacy_migrated/result_mapping/s02-mapping_plot_netcdf.sh) |
| `legacy_migrated/runoff_preset/` | Preprocessing: prepares daily and long-term runoff climatologies and modifies runoff near coastal cells for forcing/parameter-preparation workflows. | [Climatology example](legacy_migrated/runoff_preset/s01-daily_climatology.sh); [coastal adjustment](legacy_migrated/runoff_preset/s02-mod_coast.sh) |
| `sealev_boundary/` | Specialized boundary-condition workflow: prepares GTSM sea-level inputs and demonstrates a Mozambique simulation with time-varying sea level. | [Preparation notebook](sealev_boundary/preprocess_gtsm.ipynb); [run example](sealev_boundary/test5-moz_06min_sealev.sh) |
| `sediment/` | Model-extension example: runs the sediment-transport configuration using the separate executable built under `src/sediment/`. | [Run script](sediment/run_sediment.sh) |
| `storage_to_floodstage/` | Postprocessing: diagnoses river and floodplain depths, flooded area, and related fields from saved total water storage and map parameters, with a levee option. | [Conversion script](storage_to_floodstage/s01-conv_storge2fldstg.sh) |
| `traser_v422_test/` | Tracer-extension example and Japanese notes for v4.22. Review this version-specific configuration before adapting it to another model version. | [Run script](traser_v422_test/trace.sh); [notes (Word)](traser_v422_test/CaMaトレーサーv422メモ.docx) |
| `legacy_migrated/upstream_inflow/` | Archived v4 inflow preprocessing and simulation examples. The v5 runtime, data tools, and Extension Tutorial are maintained separately. | [Archive note](legacy_migrated/README.md#upstream-inflow); [v5 design](../docs/upstream_inflow_scheme_design.md); [Extension Tutorial](../tutorial/ext01_inflow_scheme/tutorial_design.md) |
| `legacy_migrated/validation/` | Archived v4 discharge, WSE, and flood-extent comparison scripts. v5 examples are event-specific workflows, not a general-purpose replacement package. | [Archive note](legacy_migrated/README.md#observation-based-validation); [Tutorial 11](../tutorial/tutorial11-event_evaluation/README.md) |

The links identify existing guides or representative entry points. Read the
selected component's files before choosing which steps to run.

## Usage and maintenance notes

- Dependencies, compiler settings, Python environments, and configuration
  requirements vary by component.
- Some workflows require additional maps, forcing, observations, or other
  datasets. Check the files supplied with your package or obtain the inputs
  separately when using a GitHub clone.
- Review paths, working-directory assumptions, input/output formats, and cleanup
  behavior in the component documentation or source before execution.
- A component's presence here does not enable it in a standard simulation.
  Model extensions may need build options, runtime settings, and additional
  inputs; older examples also need review against the selected source version.

## Related documentation

- [Model overview and distribution information](../README.md)
- [Fortran source architecture and extensions](../src_main/README.md)
- [Standard build and execution examples](../gosh_test/README.md)
- [Build configuration](../config/README.md)
- [River maps and preprocessing](../map/README.md)
- [Runoff forcing preparation](../inp/README.md)
