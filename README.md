# CaMa-Flood v5 beta

**Under active development — this is a beta development repository, not an official stable release. Some features, workflows and documentation are incomplete or have not been fully validated.**

## v5b03 — Beta source release

**v5b03 is a source-code beta pre-release based on the current `main` revision.** It is not a stable production release, and interfaces, file layouts, and workflows may still change. The GitHub source archives do not include Package Additional Data or an assembled distribution package.

The maintainer reports successful operational runs in a clean local development environment for all maintained `gosh_test/` workflows, Tutorial01, Tutorial02 and all current `visualization/` scripts (including workflows using tutorial-generated outputs), and a successful Developer Import of the Package Additional Data set. These results support the stated β02 beta scope; they do not establish independent scientific validation, universal platform support, or validation of every optional feature combination. Workflow01 and Guide01 are separate research/developer scopes outside β02 acceptance.

- Report bugs or suggest improvements through [GitHub Issues](https://github.com/global-hydrodynamics/cmf_v5_beta/issues). Include the exact beta/package revision, OS/compiler, reproduction steps and relevant logs.
- Begin with [Tutorial01](tutorial/tutorial01-get_started/README.md) for the standard build and short run, and [Tutorial02](tutorial/tutorial02-mekong_netcdf_4exp/README.md) for the NetCDF multi-experiment example.
- Follow the active fork, feature-branch and pull-request process in [CONTRIBUTING.md](CONTRIBUTING.md). Package Additional Data and assembled distributions are separate from this source release; see the [package guide](package/README.md).

## Project Overview

CaMa-Flood (Catchment-based Macro-scale Floodplain) is a river hydrodynamics model for regional, continental and global river and flood simulations. It routes runoff through a river network, represents river channels and floodplain storage using sub-grid topography, computes discharge and flow velocity using the local inertial equation, and diagnoses water level and inundated area from water storage.

The model includes adaptive time stepping, river bifurcations, reservoir operation, levees, upstream inflow and sea-level boundaries, and diagnostic flood-depth downscaling. Optional extensions include water temperature and ice, tracers and sediment transport. Their presence in the source tree does not imply that every v5 configuration or combination is validated.

The v5 software effort aims to improve readability and maintainability, make external contributions easier, reproduce development/testing/distribution workflows, organize documentation, tutorials and visualization, and support collaboration between researchers and AI coding agents. These software goals are distinct from improving scientific accuracy; operational tests alone do not validate the model science.

## Development Status

| Category | Current status |
| --- | --- |
| β02 baseline operational evidence | Maintainer-reported clean-local-environment runs cover maintained `gosh_test/`, Tutorial01, Tutorial02 and current Visualization scripts; Package Additional Data Developer Import completed for 287 files (2,253,205,642 bytes). This is historical operational evidence, not independent scientific validation or a cross-platform support matrix for v5b03. |
| Separate scope | Workflow01 is a Research Workflow and Guide01 is a contributor resource; neither was part of β02 acceptance. Independently approved model-regression references, broader platform and optional-feature coverage, and formal scientific validation remain separate work. |
| Retained legacy | Historical v4 model/build/run files are tracked under `legacy/`; remaining legacy tools are in `etc/` and `map/src/`. Migrated components are archived under [`etc/legacy_migrated/`](etc/legacy_migrated/README.md) and are not current v5 dependencies. |
| Package preparation | Developer Import, read-only Diff, clean-source extraction and beta distribution-directory assembly are implemented. Data provenance/redistribution review and runtime/scientific validation remain separate; see the [package guide](package/README.md). |

Automated GitHub Actions checks are temporarily disabled pending a small, reproducible v5 regression suite. Existing checks remain available through the [manual validation guide](docs/migration_consistency_audit.md#manual-checks-retained-from-the-retired-workflow).

Current coordination is in [docs/dev_status.md](docs/dev_status.md); the [maintained design](docs/development_and_distribution_design.md) separates intended requirements from implementation. Dated project snapshots are labeled as historical; current work uses the migrated layout.

## Getting Started for Developers

Clone the development repository:

```bash
git clone https://github.com/global-hydrodynamics/cmf_v5_beta.git
cd cmf_v5_beta
```

Use Bash, GNU Make, GNU Fortran, NetCDF-Fortran (`nf-config`) and Python 3.10 or newer. The ordinary GNU build enables OpenMP, NetCDF and single precision without MPI; where a GNU-backed MPI wrapper and compatible launcher are available, MPI/OpenMP Hybrid is the recommended parallel environment. Run the setup script to check the combined runtime and optionally save a tested local Launcher. See the [build guide](config/README.md) for details. The MPI recommendation does not make MPI mandatory.

Run the interactive Fortran diagnostic/setup helper:

```bash
./s01-setup_fortran.sh
```

If it generates a root-level `Mkinclude`, review it and activate it as the ignored `config/Mkinclude` following the build guide. An existing active configuration must be reviewed before replacement. The helper does not activate it automatically. Complete this configuration step before building.

Configure the installation root for tools that opt into the versioned root variable:

```bash
./s00-configure_cama_root.sh
```

The script detects the physical repository/package directory from its own location and proposes a managed `CMF_V50_ROOT` setting. This variable names a CaMa-Flood v5.00–v5.09 installation; v5.10–v5.19 uses `CMF_V51_ROOT`, and v5.20–v5.29 uses `CMF_V52_ROOT`.

The script supports Bash and zsh. It selects `~/.bash_profile` for macOS Bash, `~/.bashrc` for Linux Bash, and `~/.zshrc` for zsh, while checking common startup files to avoid duplicate definitions. A Bash login shell reads `~/.bash_profile` or `~/.bash_login`; on Linux, ensure that the login file sources `~/.bashrc` if you want the Linux default to apply to login shells. Use `--rc FILE` to select the file your setup reads. Use `--show` to inspect settings or `--print` to print only the safely quoted export statement. Registration defaults to No; `--yes` applies a first install without prompting, but cannot authorize changing a different managed path.

After installation, start a new terminal or source the configuration file reported by the script, then verify:

```bash
source ~/.zshrc   # replace with the selected startup file
echo "$CMF_V50_ROOT"
```

For unsupported shells, use `--print` and translate the assignment to that shell's syntax manually. Existing workflow scripts will be migrated to `CMF_V50_ROOT` incrementally in separate tasks; this setup utility does not change their current variables.

Prepare the repository-local Python environment, register its activation alias, then build and run the basic experiment:

```bash
./s02-python_setup.sh
./s03-activate_cmf_pyenv.sh
# Open a new terminal or reload the shell configuration, then:
cmfpy
./gosh_test/compile.sh
(cd gosh_test && ./mek01-default_run.sh)
deactivate
```

`s02-python_setup.sh` asks before changing the local environment and only diagnoses without an interactive terminal. It tries the standard requirements, then 2024, 2022, and 2020 profiles in clean temporary environments, promoting the first profile that passes installation and validation to `.venv`. An existing `.venv` is preserved until then. The 2024 profile is the compatibility fallback; 2022 and 2020 remain experimental last-resort attempts. Running `s03-activate_cmf_pyenv.sh` registers `cmfpy` in the detected Bash or Zsh configuration, using the active macOS Bash login file when applicable. See the [Python guide](docs/python_environment.md) for platform limits and external environment use.

The basic experiment uses the tracked `map/mekong_15min/` map, daily Binary forcing in monthly files under `inp/repo-mek_1deg_bin/`, and their matching input matrix. It runs 40 days from 2000-01-01 to 2000-02-10 (end exclusive), without the large additional-data package. Results go to `gosh_test/out/mek01/` (override the project with `PROJ`, or the complete path with `RUNDIR`); reruns replace this sample's known generated outputs. The script must run from `gosh_test/`, as shown above.

For settings and the two-year NetCDF example, see the [developer execution guide](gosh_test/README.md). For an explained first experiment, use the [Tutorial01 manual](tutorial/tutorial01-get_started/README.md). Current v5 execution starts in `gosh_test/`, not the historical `legacy/gosh/`. The full current-revision clean-clone build/run/visualization sequence is not yet verified as an integrated procedure.

## Repository and Package Distribution

| Component | Role |
| --- | --- |
| **GitHub Repository** | Primary developer environment: source, configuration, documentation, tools and approved small Mekong test inputs. |
| **Package Additional Data** | Separately maintained global/regional maps and forcing, selected through the package data catalog. Store versioning and distribution documentation remain in progress. |
| **Generated Beta Package** | The beta assembler combines committed source and selected additional data into an independent directory, without `.git/` or Git history, and records a SHA-256 manifest. Assembly is implemented; public release, dataset redistribution clearance and package runtime/scientific validation are separate. |

Developers can reconstruct the supported local environment from a matching Git
revision plus the separate Package Additional Data store. To inspect differences
or install editable local copies of selected data, start with:

```bash
./package/s00-diff_package_data.sh
./package/s01-install_package_data.sh --dry-run
./package/s01-install_package_data.sh
```

Import is optional for package assembly: the builder reads the external store
directly. See the [Package Builder guide](package/README.md) for source
extraction, assembly settings, output paths and overwrite protections. Commit
source changes independently of ignored locally imported data and generated
run outputs.

Existing v4 packages are separate versioned products; they are not v5 beta releases. See the [development and distribution design](docs/development_and_distribution_design.md) for data policy, reproducibility requirements and open decisions. Dataset-specific access and redistribution terms still apply.

## Repository Structure

| Directory | Role |
| --- | --- |
| [src_main/](src_main/) | Current v5 numerical model, drivers, I/O, shared state and optional components. |
| [config/](config/) | Fortran build templates; active `config/Mkinclude` is machine-specific and ignored. |
| [tools/](tools/) | Shared utilities and workflow packages; standalone utilities are in `tools/scripts/`, with the catalog in `tools/tools_list.csv`. |
| [map/](map/) | Map tools, metadata and the Mekong test map; historical tools remain in `map/src/`. |
| [inp/](inp/) | Runoff preparation tools, metadata and tracked small forcing samples. |
| [gosh_test/](gosh_test/) | Current developer build/run workflows and separately labeled legacy examples. |
| [tutorial/](tutorial/) | Reproducible experiment examples, specifications and learner manuals. |
| [visualization/](visualization/) | Map/output visualization projects, shared plotting resources and Figure Gallery. |
| [variable_table/](variable_table/) | Map, model-output and Restart variable inventories. |
| [docs/](docs/) | Current design, workflow and development-status documents. |
| [research/](research/) | Evidence-linked development history, decisions and validation records. |
| [legacy/](legacy/) | Historical v4 `src/`, `gosh/` and `adm/`, moved from the root and retained as references. |
| [etc/](etc/) | Remaining optional workflows and the [legacy_migrated archive](etc/legacy_migrated/README.md) for replaced v4 components. |
| [doc/](doc/) | Scientific manuals and historical user/package documentation. |

The root `requirements.txt` defines shared Python dependencies. New v5 model work belongs in `src_main/`; see its [source guide](src_main/README.md). Neither the legacy relocation nor the utility consolidation means all old workflows have been migrated.

## Tutorials and Visualization

[Tutorials](tutorial/README.md) teach model use through reproducible experiments. Tutorial01 provides a beginner manual and short Mekong run. Tutorial02 provides the maintainer-reported operationally exercised multi-year NetCDF experiment and comparison workflow; its full learner manual remains unfinished. [Guide01](tutorial/guide01_how_to_develop_tutorial/README.md) documents tutorial development but remains under development and was outside the β02 baseline acceptance.

The [Visualization Gallery](visualization/README.md) links [river-map examples](visualization/river_map/README.md) and [model-output analysis](visualization/output_analysis/README.md), including discharge, flooded area and flood depth. These projects provide a structure for adding further examples; use their own input and execution instructions rather than assuming every entry point runs from a fresh clone.

Some output-visualization entry points require annual model outputs or other locally generated intermediates; tracked compact samples do not supply every upstream product. Follow each project README for prerequisites. Guide01 and flood-depth visualization use the portable Python package in [`tools/downscale_flddph/`](tools/downscale_flddph/); the original Fortran implementation is retained in [`etc/legacy_migrated/downscale_flddph/`](etc/legacy_migrated/downscale_flddph/). Dated implementation snapshots in the [design document](docs/development_and_distribution_design.md) are historical; current beta status is summarized above.

## Contributing

Use the active contribution process: develop on an authorized feature branch, run proportionate checks, review and commit only intended changes, then submit a PR against `main`. Maintainers review changes and evidence before merging. [CONTRIBUTING.md](CONTRIBUTING.md) explains the workflow and test guidance; [AGENTS.md](AGENTS.md) defines shared-project coordination and AI-agent instructions.

## Documentation and Legacy References

The v4 manuals remain useful scientific background and records of earlier interfaces. Their execution commands and directory layouts are not the standard v5 instructions. Use the current guides above for v5 setup and the references below for their documented versions.

| Topic | References |
| --- | --- |
| Model formulation and historical usage | [Main manual, v4.20](doc/Manual_CaMa-Flood_v420.docx); [legacy user guideline](doc/CaMa-Flood_Guideline.md) |
| Maps, parameters and runoff | [Current map guide](map/README.md); [current runoff guide](inp/README.md); [legacy parameter tools](map/src/src_param/README.md) |
| Reservoirs and levees | [Reservoir manual](doc/Manual_ReservoirOperation_v420.docx); [legacy preparation](map/src/src_dam/ReadMe.md); [levee guide](doc/levee.md); [levee manual](doc/LeveeParameter.docx) |
| Upstream inflow and HPC | [Upstream inflow manual](doc/Mannual_UpstreamInflowScheme.docx); [HPC notes](doc/Note_HighPerformanceComputing.docx); [legacy HPC examples](etc/options_HPC/README.md) |
| Gauge allocation | [Allocation manual](doc/Manual_AllocateRiverGauges.docx); [attribute-error supplement](doc/Supp_GaugeAttributeError.docx) |
| Downscaling and observations | [Portable Python downscaling package](tools/downscale_flddph/README.md); [archived Fortran workflow](etc/legacy_migrated/downscale_flddph/ReadMe.md); [method notes](doc/Note_Downscaling.docx); [archived validation examples](etc/legacy_migrated/validation/ReadMe.md); [Workflow 01 event-specific comparisons](tutorial/workflow01-event_based/README.md) |
| Water temperature and ice | [Heatlink diagnostics](src_main/heatlink/README.md); optional v5 configurations require separate validation. |
| Distribution and history | [Current distribution design](docs/development_and_distribution_design.md); [historical v4 package guide](doc/HowTo_Make_Package.md); [Versions.md](Versions.md); [research records](research/README.md) |

Record the source revision, build configuration and datasets for reproducible work. The [official website](https://global-hydrodynamics.github.io/CaMa-Flood/) provides published model/distribution information; repository `main` is not a stable release identifier.

## Citation and License

Please cite the model description and numerical-method papers when using CaMa-Flood:

- Yamazaki, D. (2025). **Advancing global river hydrodynamics simulations by catchment-based macro-scale floodplain modeling approach.** *Geoscience Letters*, 12, 72. [doi:10.1186/s40562-025-00452-z](https://doi.org/10.1186/s40562-025-00452-z).
- Yamazaki, D., Kanae, S., Kim, H., & Oki, T. (2011). A physically based description of floodplain inundation dynamics in a global river routing model. *Water Resources Research*, 47, W04501. [doi:10.1029/2010WR009726](https://doi.org/10.1029/2010WR009726).
- Yamazaki, D., de Almeida, G. A., & Bates, P. D. (2013). Improving computational efficiency in global river models by implementing the local inertial flow equation and a vector-based river network map. *Water Resources Research*, 49(11), 7221–7235. [doi:10.1002/wrcr.20552](https://doi.org/10.1002/wrcr.20552).

When using the river water temperature model, also cite:

- Tokuda, D., Kim, H., Yamazaki, D., & Oki, T. (2019). Development of a global river water temperature model considering fluvial dynamics and seasonal freeze-thaw cycle. *Water Resources Research*, 55(2), 1366–1383. [doi:10.1029/2018WR023083](https://doi.org/10.1029/2018WR023083).

Use the [CaMa-Flood Zenodo archive](https://doi.org/10.5281/zenodo.4609654) to find and cite the specific archived software version used. The [official references](https://global-hydrodynamics.github.io/CaMa-Flood/#references--related-papers) provide additional model, scheme, and dataset publications.

The model source code is distributed under the [Apache License 2.0](LICENSE). Separately distributed river maps, forcing, and other datasets have their own licensing terms. Consult the terms supplied with each dataset and the [official licensing information](https://global-hydrodynamics.github.io/CaMa-Flood/#license-to-use-cama-flood-model); the software license does not grant rights to all accompanying data.

## Contact and Contributions

For package access and project inquiries, contact Dai Yamazaki at **yamadai [at] iis.u-tokyo.ac.jp**. Community discussion is available through the [CaMa-Flood user group](https://groups.google.com/g/cama-flood-user).

Report reproducible bugs or propose source-code improvements through [GitHub Issues](https://github.com/global-hydrodynamics/cmf_v5_beta/issues). Include the source revision, relevant configuration, environment, reproduction steps, and diagnostic output. Follow [AGENTS.md](AGENTS.md) when undertaking development work.
