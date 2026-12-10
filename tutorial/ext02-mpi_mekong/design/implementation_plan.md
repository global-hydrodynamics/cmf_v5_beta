# ext02 MPI Mekong — Phase 1 Implementation Plan

**Status:** Phase 1 implementation and L1 operational validation, including the Tutorial01/Hybrid setup follow-up, complete on `feature/package-builder`. Branch-local dashboard updates remain proposals until published to `origin/main`.

## Approved Phase 1 scope and record

The maintainer approved the Phase 1 scope in the archived Workflow Prompt
`design/development_prompts/p01-mpi_mekong_phase1.md`; the follow-up scope is
archived in [`p01b-tutorial01_and_system_setup.md`](development_prompts/p01b-tutorial01_and_system_setup.md)
and adds Tutorial01's standard connectivity and the shared, tested Launcher
workflow. The work covers the combined MPI/OpenMP/NetCDF setup check, isolated MPI build, Tutorial-owned
`mpireg-2.nc`, dropped-bifurcation diagnostic, and a 40-day MPI2-OMP1 Mekong
run. It does not authorize Phase 2 visualization or subsequent comparison
experiments. This approval is recorded branch-locally in `docs/dev_status.md`
and the Tutorial registry; publication to `origin/main` remains the maintainer's
normal status process.

## Objective

Complete one local vertical slice: build the existing v5 MPI feature with NetCDF and OpenMP enabled, generate a Mekong `mpireg-2.nc` without changing the shared base map, then complete the Tutorial01-equivalent 40-day experiment using 2 MPI processes and 1 OpenMP thread per process. This demonstrates basic runtime operation, not scientific validity or speedup.

## Reuse and inputs

- Read-only Tutorial01 map, forcing, input matrix, and exact namelist/scientific settings.
- `x01-mpi_map_setup.sh` and the maintained `param_mpi_set_basin.py`, `param_mpi_set_region.py`, and dropped-bifurcation analyzer, retaining `standard` basin merge mode.
- `src_main/` MPI code and `config/Mkinclude_gfortran` as the basis for an explicitly reviewed local MPI-enabled configuration.
- Dedicated experiment directory under `tutorial/ext02-mpi_mekong/out/mpi2-omp1/`.

## Minimal work sequence

1. Confirm the build configuration template and current active configuration; preserve existing local files. In a disposable or otherwise isolated build context, select the available `mpifort` wrapper, retain `-fopenmp`, NetCDF flags/libraries, and enable `DMPI=-DUseMPI_CMF`. Do not have setup silently overwrite `config/Mkinclude`. Rebuild all objects after changing configuration flags.
2. Make a Tutorial-owned map-work directory. Copy only the MPI generator's required read inputs from `map/mekong_15min/` (`params.nml`, `basin.nc`, `bifprm.csv`, `nextxy.nc`), then run maintained aggregation/region tools there for `standard` and count 2. Save `mpireg-2.nc` and the dropped-pathway report under the Tutorial; do not write MPI outputs into the shared base map. Confirm inputs are read-only and output variable, dimensions, region IDs, and counts are plausible.
3. Configure a separate project run directory; retain Tutorial01's dates (2000-01-01 00:00 through 2000-02-10 00:00 exclusive), map, runoff files and units, input matrix, physical parameters, routing options, timestep/adaptive settings, output variables, and NetCDF output/Restart choices. Add only MPI-specific settings: the matching `CMPIREG` path and launch with 2 ranks. Set `OMP_NUM_THREADS=1`.
4. Launch with the selected MPI launcher and inspect rank/process startup logs for two distinct region IDs and `REGIONALL=2`; confirm the executable used MPI initialization, not merely a serial binary launched twice.
5. Confirm normal completion, expected daily output records for the exclusive 40-day period, required NetCDF variables, and an end-of-run NetCDF Restart. Confirm only the ext02 project directory owns generated run outputs. Check both rank logs for errors.
6. Record build/run command, environment, checks, output inventory, any numerical comparison performed, and limits. Do not interpret a successful run as validation of partition quality or hydrologic accuracy.

## Acceptance criteria

- MPI-enabled executable builds from a clean object state using the confirmed local compiler/NetCDF configuration.
- Tutorial-local `mpireg-2.nc` is generated using the existing tools and has region IDs consistent with two ranks; shared map inputs/products remain unchanged.
- The 40-day Tutorial01-equivalent run completes under exactly 2 MPI processes × 1 OpenMP thread. Logs show both ranks/region assignments and no fallback to a non-MPI executable.
- Expected daily NetCDF outputs and end Restart are readable and have the configured variable/record structure. Run artifacts remain under the distinct ext02 project directory.
- Build/runtime failures are recorded with their actual cause; no scientific settings are altered to bypass a failure.

## Risks and contingency

`VR-0044` records an earlier MPI-enabled model link failure at `_conv_endi_`; current code may have evolved, but this has not been checked by a current MPI build. Resolve only within the approved Phase 1 scope if the cause is a direct blocker; otherwise report it for maintainer direction. A process-count mismatch, missing/inconsistent map product, or launcher/library mismatch must fail clearly. Different MPI maps can filter different bifurcation paths, so output differences are not automatically numerical noise. If map work or run outputs cannot be isolated from shared data, stop before writing and present the specific constraint.

## Phase 2b — MPI region map visualization

The maintainer authorized Figure 01 in the Phase 2b Workflow Prompt
(`development_prompts/p02b-mpi_region_map_visualization.md`). The implementation
retains `bifbsn_mpi.nc` and `bifcol_mpi.nc` in Tutorial-local `map_work/` for
comparison with `basin.nc`/`bsncol.nc`. The Figure also uses `mpireg-2.nc`,
`mpireg-4.nc`, and their corresponding dropped-path CSVs. It adapts the
discrete basin-color method from p01-f01b/c and the outlet river/bifurcation
overlay from p01-f03b; shared raster/network readers and the map-area-aware
panel combiner are reused. Results and focused L1 checks are recorded in the
[Phase 2b Survey](survey_report_phase2b.md), [Work Report](work_report_phase2b.md),
and research record DT-0285 / VR-0331.

Both region maps and reports were regenerated. The Figure uses the existing
vector-membership classifier and checks its dropped-path set against each
s01 CSV; it does not infer exclusions from region IDs alone. The 2-region map
has 3,283 cells per region and 21 dropped paths; the 4-region map has 1,642,
1,642, 1,641, and 1,641 cells and 30 dropped paths. Invalid/unassigned paths
were zero for both maps. These counts describe the generated map and path
diagnostic, not runtime or hydrologic performance.

At the Phase 2b completion milestone, no model rebuild or MPI simulation had
been part of that phase and the later parallel-experiment phase was still
unstarted.

## Phase 3a — Parallel execution experiments

The maintainer authorized four standalone GOSH files with common Mekong
scientific conditions and isolated output directories: OMP1 (baseline), OMP4,
MPI2-OMP2, and MPI4-OMP1. The former Phase 1-only
`s02-run_MPI2_OMP1.sh` was removed from the current workflow; its old
`out/mpi2-omp1/` outputs and historical reports were preserved. The four new
scripts use existing non-MPI and MPI executables, matching OpenMP/NetCDF/
SinglePrec settings, and the existing Tutorial maps/Launcher without rebuilding.

Each script writes a structured `run_time.log` around only the model command,
including startup, computation, I/O, and shutdown. The 40-day experiments ran
once each and sequentially in this order: OMP1, OMP4, MPI2-OMP2, MPI4-OMP1.
Measured wall times were 2.502 s, 4.323 s, 3.460 s, and 1.235 s; speedups
relative to OMP1 were 1.000×, 0.579×, 0.723×, and 2.026×. This is a single-run
descriptive comparison on the recorded macOS arm64 workstation, not a
repeatable HPC benchmark or a general scaling claim. All four runs exited
successfully, produced 40 daily `outflw` records and a final NetCDF Restart,
and used the requested OpenMP settings and MPI region counts. Their common
Namelist conditions agree except for the MPI-only region-map field. Different
MPI partitions have different dropped-path counts; no bitwise output
comparison or hydrologic evaluation was requested.

The [Phase 3a Survey](survey_report_phase3a.md), [Work Report](work_report_phase3a.md),
experiment metadata (`metadata/03a_parallel_experiments.json`), and DT-0286 /
VR-0332 record the setup, timings, checks, and limits. Hydrologic output
comparison remains separate from the timing analysis in Phase 3b.

### Phase 3a follow-up — full leap-year experiments

The four current GOSH scripts now run 2000-01-01 00:00 through the exclusive
2001-01-01 00:00 boundary (366 daily updates). The short Binary fixture is only
two months, so the follow-up reads the same `repo-mek_1deg` daily runoff series
from its existing annual NetCDF file. The first 60 NetCDF daily fields were
compared exactly with the Binary fixture; input grid, values, units
(mm day-1), daily cadence, and paired input matrix are unchanged. The remaining
306 daily fields come from the annual NetCDF product. No conversion or
reprocessing of the source data was performed.

The four runs completed sequentially once each, in OMP1, OMP4, MPI2-OMP2,
MPI4-OMP1 order. Elapsed times were 26.777 s, 42.662 s, 29.028 s, and 9.044 s;
speedups relative to OMP1 were 1.000×, 0.628×, 0.922×, and 2.961×. Each run
produced 366 daily `outflw` records, finite values on the 80 × 120 grid, and
`restart2001010100.nc`. These one-shot macOS timings remain descriptive for
this problem size, hardware, and run order; they do not establish a general
parallelization advantage. The original 40-day results are retained in
DT-0286 / VR-0332 and in `historical_40_day_run` in the experiment metadata.
See the [follow-up Work Report](work_report_phase3a_followup.md),
DT-0287, and VR-0333.

### Phase 3a finalization — 60-day tutorial runs

After the one-year extension, the maintainer selected a 60-day final period
(2000-01-01 00:00 through exclusive 2000-03-01 00:00) to keep the learning
workflow light. The relative timing tendency was unchanged: OMP4 and MPI2-OMP2
were slower than OMP1, while MPI4-OMP1 was fastest. The four existing scripts
continue to read the annual NetCDF runoff; no other experiment settings, output
configuration, or timing method changed.

The final sequential run times were 3.512 s (OMP1), 6.345 s (OMP4), 4.560 s
(MPI2-OMP2), and 1.476 s (MPI4-OMP1), corresponding to speedups of 1.000×,
0.554×, 0.770×, and 2.379×. Each output contains 60 daily `outflw` records
and a readable end Restart at 2000-03-01 00:00. The original 40-day and
366-day evidence and timings remain in their prior Work Reports, validation
records, and the history sections of `metadata/03a_parallel_experiments.json`.
See the [final 60-day Work Report](work_report_phase3a_final_60day.md), DT-0288,
and VR-0334.

## Phase 3b — Computation-time analysis and visualization

The final 60-day `run_time.log` files are summarized by
`s06-computation_time.sh` into the ordered table
`out/analysis/computation_time.csv`. The analyzer reads recorded elapsed time,
MPI rank state, OpenMP threads per process, and exit status; failed or invalid
runs are rejected. MPI-disabled runs have blank `mpi_ranks` and count as one
process for `total_workers`. Speedup is OMP1 elapsed time divided by each
experiment's elapsed time.

`f06-computation_time.sh` reads only the summary CSV and creates the elapsed,
speedup, and combined Figure 06 PNGs. The small generated CSV is retained as a
Tutorial artifact; simulation logs and large outputs remain ignored. The
one-shot macOS result is descriptive only and includes launcher/startup,
initialization, calculation, I/O, and shutdown. It does not identify the cause
of performance differences or establish a general advantage for either
parallelization method. The [Phase 3b Survey](survey_report_phase3b.md),
[Work Report](work_report_phase3b.md), prompt, metadata, and DT/VR records hold
the implementation and validation evidence. Cross-configuration hydrologic
output comparison remains a distinct future activity.

## Out of Phase 1

At the Phase 1 milestone, these activities were outside its authorization: do not implement multi-OS auto-detection, install MPI libraries, add a generic job-scheduler layer, test `small_basins`, build the 4-rank experiment matrix, assert scaling, create learner materials, or modify MPI algorithms. Subsequent approvals may authorize specific later-phase work; they do not imply blanket approval for these items.

## Phase 4 — Learner User Guide

The English [User Guide](../README.md) and its supporting
[Manual Design](manual_design.md) are complete. The guide is written for
users familiar with Tutorial01, explains the current map/build/run/timing
workflow, uses the supplied conceptual SVGs and reviewed Figure 01/06
reference outputs, and distinguishes operational evidence from scientific
and performance conclusions. Its technical details were checked against the
current setup script, map tools, experiment scripts, metadata, and Phase 1–3b
reports. A local authoring record documents those sources and the static
checks. No simulation, build, package assembly, Linux/WSL/HPC validation, or
new scientific analysis was performed for Phase 4; package/distribution
validation remains separate.


## Phase 1 completion evidence

On macOS arm64, the updated `s01-setup_fortran.sh` passed its combined
MPI/OpenMP/NetCDF compile-link and two-rank launch probe, generated a separate
`Mkinclude_mpi`, and activated the ignored `config/Mkinclude_mpi` after
confirmation. The existing normal `config/Mkinclude` was left unchanged.

`make -C src_main/mpi clean all` built `src_main/mpi/MAIN_cmf_mpi` with all
objects, module files, and `libcama.a` in the MPI directory. The Tutorial-owned
map preparation assigned 3,283 river cells to each of two regions. The
dropped-bifurcation diagnostic classified 21 of 425 paths (5 channel and 16
floodplain-only) as dropped; it is diagnostic only and is not a model input.

The MPI2-OMP1 run completed from 2000-01-01 00:00 through the exclusive
2000-02-10 00:00 boundary. Both rank logs reported `REGIONALL=2` and
`NSEQMAX=3283`. Each of the five configured daily NetCDF output files has 40
time records; `restart2000021000.nc` was written at the end time. A warning
about bifurcation channels outside the active domain was present, consistent
with partition-filtered pathways; the run logs had no fatal/runtime error or
NaN/Infinity markers. This operational check is not a scientific accuracy or
partition-quality assessment.

The initial build integration check exposed two implementation details and was
corrected before the successful build: broad `VPATH` could discover ordinary
build objects, so only Fortran source suffixes are searched; and the shared
`MAIN_cmf.F90` now has an explicit target rule for the renamed MPI executable.
The first map-tool invocation used the default system `python3` and stopped
because NumPy was absent; rerunning with the repository `.venv` passed. The
Tutorial wrapper keeps `PYTHON_CMD` overridable. Full commands and file-level
checks are in the [Phase 1 Work Report](work_report_phase1.md).

Phase 1 did not change MPI algorithms, Tutorial01's forcing or scientific
settings, the shared Mekong map, or the ordinary executable. Linux/WSL and HPC
remain untested. The follow-up executed Tutorial01 and the ext02 MPI sample from
temporary run directories, preserving their existing outputs. Phases 2–4
remain unimplemented; MPI speedup, cross-configuration numerical comparison,
scientific validation, and learner-guide completion are not claimed.

## Tutorial01 and setup follow-up

Tutorial01 and the maintained `gosh_test/mek01` reference now select the
standard `map/mekong_15min/nextxy.nc` network used by ext02 MPI map generation.
The special `nextxy_noedge` products and experiments that require them remain
unchanged. Tutorial01 retains its Binary runoff, NetCDF outputs/Restart,
40-day period, and one-thread non-MPI execution.

The root setup reports OS/architecture, available CPU and memory information,
and disk capacity when the platform exposes them. It recommends MPI/OpenMP
Hybrid where available but keeps the non-MPI build. A 2-rank × 2-thread test
checks an actual OpenMP region, `MPI_Allreduce`, and NetCDF-Fortran read/write.
The tested machine-specific Launcher is independent of build settings and
experiment rank/thread counts; it is saved only after confirmation and reused
through `tools/cmf_mpi_launcher.sh`.

Local macOS validation completed the Tutorial01 40-day sample using
`nextxy.nc` and reran the ext02 MPI2-OMP1 sample through the common Launcher.
Both were run from temporary copies/directories so previous Tutorial output
was not overwritten. See the [Phase 1 follow-up Work Report](work_report_phase1_followup.md)
and [VR-0327](../../../research/records/validation_runs/VR-0327.md) for
commands, observed results, and platform limits.
