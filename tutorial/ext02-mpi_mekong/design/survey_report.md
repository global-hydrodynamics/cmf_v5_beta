# ext02 MPI Mekong — Phase 0 Survey Report

**Survey date:** 2026-12-10 (JST)  
**Branch:** `feature/package-builder` (maintainer-selected `package-builder`)  
**Starting revision:** `18414cfc7572b73d86c56f4e07ef3c1b7e901aec`  
**Scope:** read-only asset/environment survey and design; no build, MPI launch, map generation, tests, or runtime validation.

## Repository state and authorization

The selected worktree is the v5 repository on `feature/package-builder`. The worktree already contains maintainer changes moving four files from `etc/options_HPC/` into `etc/legacy_migrated/options_HPC/`, a modified `variable_table/map_variables.csv`, and that untracked archive directory. These pre-existing changes were preserved. No ext02 project entry was present in `docs/dev_status.md` or the tutorial index at survey start. The maintainer's instruction authorizes this bounded Phase 0 design task only; it does not approve Phase 1 implementation. The tutorial registry is updated to show the draft and its unreviewed implementation/package status.

## Asset survey

| Area | Current v5 asset/evidence | Finding and reuse |
| --- | --- | --- |
| Runtime | `src_main/cmf_ctrl_mpi_mod.F90`, `MAIN_cmf.F90`, map, physics, output, and Restart modules | MPI initialization assigns `REGIONTHIS = rank + 1` and `REGIONALL = process count`; the model uses existing collectives for shared timestep and gathered fields. This is existing implementation, not a current-run validation. |
| Region map input | `src_main/cmf_ctrl_maps_mod.F90` | Individual NetCDF MPI map is read via `CMPIREG`; legacy consolidated mode has `CMPIREGNC`. The map's positive region IDs are one-based and the maximum region ID determines region-indexed map arrays. |
| Bifurcation | `READ_BIFPARAM` in `cmf_ctrl_maps_mod.F90` | Existing `bifprm.csv`/`.nc` is read. A pathway contributes only when both endpoint sequence indices are positive for the local region. No separate MPI bifurcation file is required by this code path. |
| Map preparation | `map/tools/script_params/x01-mpi_map_setup.sh`; `param_mpi_set_basin.py`; `param_mpi_set_region.py`; `analysis_mpi_dropped_bifurcation.py` | Reusable standard-mode tools. Wrapper default counts are 4/8/16. Region assignment accepts a positive count and greedily assigns merged basin IDs in ascending order to the currently least-loaded region. A count of 2 has not been generated for this Mekong checkout, so end-to-end compatibility is unverified. |
| Existing map outputs | `map/mekong_15min/mpireg-{4,8,16}.nc` | Those three files exist. `mpireg-2.nc` does not. Do not infer support on the model run solely from the generic count argument. |
| Tutorials | `tutorial/tutorial01-get_started/tutorial01-get_started.sh`, `tutorial_design.md`, `README.md` | Provides the proposed 40-day scientific baseline and isolated output convention. Script sets `OMP_NUM_THREADS=1`, selects `nextxy_noedge.nc`, standard bifurcation routing, daily Binary runoff from monthly files, daily NetCDF output, and final NetCDF Restart. |
| Build/setup | `config/Mkinclude_gfortran`, `config/README.md`, `s01-setup_fortran.sh`, `src_main/Makefile` | MPI is disabled by default. `DMPI=-DUseMPI_CMF` and `FCMP` control the optional build. Setup script can identify/test a standalone MPI wrapper but does not produce an MPI-enabled configuration or verify joint MPI + OpenMP + NetCDF model linking/launch. Switching flags requires a clean/rebuilt object set because Make does not track configuration flag changes. |
| Visualization | MPI utilities and the map Explorer/river-map toolsets | Reusable region-map visualizers exist; Phase 0 creates no Figure. Phase 3 should select the simplest current tool and save the exact plotted data/legend metadata as appropriate. |
| Existing research | `VR-0239`, `VR-0041`/`VR-0042`, `VR-0044`, `VR-0051`/`VR-0052`/`VR-0054`, `KG-0005` | Region-map tools were regression checked on Mekong; no such record validates a current v5 MPI simulation. `VR-0044` documented an earlier MPI model link failure at `_conv_endi_`; later source history may differ, but no current MPI build/run evidence was established in this survey. |

The exact Tutorial01 period and settings were read from the maintained script rather than inferred from old workflows. The plan retains its forcing and I/O choices rather than changing the dataset to make MPI easier.

## Legacy comparison

`doc/Note_HighPerformanceComputing.docx` (dated 2024-04-22) describes basin-based decomposition, MPI/OpenMP, common timestep, vectorized regional processing, and global output gathering. Its example map counts and old `mpireg.bin`/Binary-era instructions are historical. The moved `etc/legacy_migrated/options_HPC/` scripts and `legacy/gosh/test5_mpi.sh` also document prior workflows, but are not the maintained v5 entry point. The current v5 `x01` flow and current NetCDF model interfaces are authoritative. Old claims of hybrid speedup on other systems are not evidence of performance on this Tutorial's workstation.

## Local environment inventory

Read-only command/version checks found GNU Fortran 16.2.0 (`gfortran`), MPI wrappers `mpifort` and `mpif90` based on GNU Fortran 16.2.0, Open MPI 5.0.7 launchers (`mpiexec`, `mpirun`), GNU Make 3.81, NetCDF-Fortran 4.6.4 (`nf-config`), and NetCDF-C 4.10.1 (`nc-config`). OpenMP is available through the GNU Fortran toolchain. The active ignored local `config/Mkinclude` has NetCDF and OpenMP enabled, MPI disabled, and uses the non-MPI compiler command. No setup script, configuration, compiler, library, map, or executable was changed. Presence/version checks do not establish that a combined MPI + OpenMP + NetCDF build or runtime works.

## Proposed specification adjustments

1. Keep `MPI_COUNTS="4 8 16"` unchanged in the shared wrapper; use an ext02-owned map-preparation setting for counts 2 and 4.
2. Set `BASIN_MERGE_MODE="standard"`. Do not test `small_basins`/former `MaxMPI` as part of this Tutorial.
3. Keep `bifprm.csv` or its maintained NetCDF equivalent as the standard pathway table. Do not create an MPI-specific copy without a demonstrated input contract. Use the diagnostic to disclose cross-region dropped links.
4. Preserve Tutorial01 model/scientific settings and use project-specific outputs. Avoid editing or replacing the shared Mekong MPI products. Keep generated map products tutorial-local.
5. Use a non-MPI executable for OMP4 and one MPI-enabled executable for both MPI cases. Record that this changes the compile-time feature set as well as the parallel layout; compare operational and numerical behavior without requiring bitwise identity.
6. Use the currently available macOS/Homebrew environment for initial implementation evidence. Treat Linux and WSL as design targets only until actually tested; defer HPC schedulers and Windows Native.

## Limits and review boundary

This survey was source/document and tool-inventory work. It did not build an executable, generate `mpireg-2.nc`, launch an MPI program, run Tutorial01, measure load/runtime, or validate the hydrologic effect of partition-dependent bifurcation filtering. The Phase 1 plan is a proposal for review, not an authorization. No new Knowledge Gap was opened; the specific decisions are collected in [`maintainer_decisions.md`](maintainer_decisions.md).
