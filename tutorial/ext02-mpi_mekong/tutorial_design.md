# Tutorial Design — ext02: MPI Mekong

**Status:** Phases 1, 2, 3a, and 3b are complete on `feature/package-builder`. Phase 4's English learner User Guide and Manual Design are complete. The user-facing README explains the current setup, basin-based maps, four 60-day experiments, timing workflow, and interpretation limits. Cross-configuration hydrologic output comparison and package/distribution validation remain separate future work. The branch-local project status is a proposal pending publication to `origin/main`.

## Purpose and audience

ext02 is an Extension Tutorial for users familiar with building and running CaMa-Flood. It explains the existing basin-based MPI option through a small Mekong 15-minute example that can run on a typical workstation. The goal is to make the current implementation usable and understandable, not to redesign its parallel algorithm or claim general performance gains. The four OMP/MPI/hybrid comparison runs use a lightweight 60-day period. A future `large01-mpi_global` may use Package Additional Data for global MPI/OpenMP performance and scalability studies on workstations or HPC systems; it is not implemented here.

## Learning objectives

Learners should be able to:

- explain how MPI region IDs relate to MPI ranks and how the existing map tools form regions from aggregated basins;
- configure and identify a compatible MPI-enabled build and launcher, while understanding that the ordinary non-MPI build remains supported;
- run independent OpenMP, MPI, and hybrid configurations with isolated outputs;
- inspect region maps, process logs, NetCDF outputs, Restart products, and the dropped-bifurcation diagnostic;
- distinguish execution compatibility and numerical differences from claims about scientific accuracy or scaling.

## Scientific and technical contract

The Tutorial preserves the current v5 MPI implementation. It uses the standard `standard` basin-merge mode, the maintained basin aggregation and region assignment tools, rank-to-region ordering, the existing collective operations, and current model I/O. It introduces no inter-process river-exchange algorithm or per-process map/runoff I/O. MPI region maps and the process count must agree. Bifurcation pathways whose two endpoints are not both active in a process-local vector are omitted from that process's active pathway lists; the existing dropped-pathway diagnostic is used to expose this partition effect. This is not a dedicated MPI bifurcation parameter product.

The final ext02 parallel comparison covers 2000-01-01 00:00 through 2000-03-01 00:00 exclusive (60 days). It uses the Mekong 15-minute map and standard `nextxy.nc`, the `repo-mek_1deg` daily runoff series in annual NetCDF (`runoff2000.nc`, mm day-1), the matching 1-degree input matrix, a 3600-second base timestep with adaptive stepping, bifurcation routing, and daily `outflw` NetCDF output plus an end-of-run NetCDF Restart. The annual NetCDF input is retained for this final run; its first 60 daily fields were previously checked to match the corresponding Binary fixture exactly. The four scripts use the same daily values, input grid and matrix. A prior full-year extension showed the same relative ordering tendency—OMP4 and MPI2-OMP2 slower than OMP1, MPI4-OMP1 fastest—so the shorter 60-day period is retained for Tutorial lightness. Tutorial01 remains a separate 40-day Binary example.

Run `s01-setup_fortran.sh` to configure the compiler and, for MPI experiments,
the machine-local Launcher. A successful Launcher may be saved to the ignored
`config/Launcher` after confirmation. The shared `cmf_launch` helper reads
that configuration; the experiment GOSH files keep rank and per-process
OpenMP settings visible. Resource counts do not tune the runs automatically.
If MPI is unavailable, the ordinary GNU Fortran + OpenMP build remains usable,
while the two MPI experiments cannot run.

## Parallel experiment matrix

| Experiment | MPI ranks | OpenMP threads | Region map | Role |
| --- | ---: | ---: | --- | --- |
| OMP1 | MPI disabled | 1 | none | Baseline (1 worker) |
| OMP4 | MPI disabled | 4 | none | OpenMP (4 workers) |
| MPI2-OMP2 | 2 | 2 per rank | `mpireg-2.nc` | Hybrid (4 workers) |
| MPI4-OMP1 | 4 | 1 per rank | `mpireg-4.nc` | MPI (4 workers) |

All four use the same scientific inputs and run period, with isolated output
directories. The three parallel runs use four workers; OMP1 is the one-worker
baseline. Distinct MPI partitions can exclude different bifurcation pathways,
so bit-identical outputs are not required. Interpret differences alongside
the region and pathway diagnostics. A single elapsed-time measurement is
descriptive for the recorded machine and run order, not an HPC benchmark or a
general claim about parallel efficiency. The 40-day results are retained in
the original Phase 3a report; the one-year results are retained in history, and the current scripts and metadata describe the
60-day final comparison. See the [60-day report](design/work_report_phase3a_final_60day.md).

Phase 3b reads the four structured `run_time.log` files with
`s06-computation_time.sh`, writes `out/analysis/computation_time.csv`, and
uses `f06-computation_time.sh` to render elapsed time and OMP1-relative
speedup. The measured interval includes launcher/startup, model initialization,
calculation, I/O, and shutdown. The one-shot results describe this small
Mekong 15-minute case and do not establish general MPI/OpenMP performance.
See the [Phase 3b Work Report](design/work_report_phase3b.md).

## Development phases

| Phase | Scope | Level | Gate / status |
| --- | --- | --- | --- |
| 0 | Survey current and legacy assets; specify a reviewable contract and plan | L0 | Complete; Phase 0 findings remain historical in `design/survey_report.md`. |
| 1 | MPI setup, independent build, Tutorial-owned two-region map, and MPI2-OMP1 40-day run | L1 | Complete on macOS arm64; build, map preparation, run outputs, and Restart checked. |
| 2 | Prepare and visualize 2- and 4-region maps; inspect dropped pathways | L1 | Complete on `feature/package-builder`; Figure 01 compares basin aggregation and both region maps with the existing per-count diagnostics. |
| 3a | Run OMP1 baseline, OMP4, MPI2-OMP2, and MPI4-OMP1; record descriptive elapsed time | L1 | Complete on macOS arm64; one sequential run per configuration over 60 days, output and Restart checked. The earlier 40-day and one-year results remain historical. |
| 3b | Summarize run logs and visualize elapsed time and OMP1-relative speedup | L1 | Complete on macOS arm64 using the existing 60-day runs; one CSV and two panels plus a combined Figure. Measurements are single-run timing evidence only. |
| 3c | Compare and interpret cross-configuration model-output differences | L1–L2 | Not started; MPI partitions can omit different bifurcation pathways. |
| 4 | Learner User Guide and development-record consolidation | L1 | Complete; `README.md`, `design/manual_design.md`, reference schematics/figures, and authoring record are present. Package/distribution validation is not claimed. |

Phase 1's acceptance evidence and limits are summarized in the [implementation plan](design/implementation_plan.md) and [Work Report](design/work_report_phase1.md). The Phase 1 vertical-slice MPI2-OMP1 run is functional evidence; it does not validate hydrologic accuracy, speedup, partition quality, or portability beyond the tested platform.

The four current standalone GOSH files are `s02-run_OMP1.sh`,
`s03-run_OMP4.sh`, `s04-run_MPI2_OMP2.sh`, and `s05-run_MPI4_OMP1.sh`. Each
keeps daily `outflw` NetCDF output, an end-of-run NetCDF Restart, standard
output, model logs, and a structured `run_time.log` under its own `out/`
directory. The Phase 1-only `s02-run_MPI2_OMP1.sh` has been removed as a
current workflow; its historical run and reports remain intact, and its old
`out/mpi2-omp1/` products are preserved.

## Tutorial-owned files and reuse

Tutorial-generated maps, run configurations, logs, outputs, Restart files,
analysis tables, and figures should be owned by `tutorial/ext02-mpi_mekong/`.
Reuse the shared Mekong base map, runoff, and Tutorial01 settings read-only.
MPI map preparation must not overwrite shared map products.
`s01-mpi_map_setup.sh` copies only `params.nml`, `basin.nc`, `bifprm.csv`,
and the standard `nextxy.nc` into the ignored Tutorial-local `map_work/`. It
aggregates basins once in `standard` mode, then creates `mpireg-2.nc` and
`mpireg-4.nc` from that common aggregation. The matching
`dropped_bifurcation_paths-2.csv` and `dropped_bifurcation_paths-4.csv`
reports expose partition-specific pathway exclusions. The aggregated basin
ID raster `bifbsn_mpi.nc` and its display-color raster `bifcol_mpi.nc` are
retained in `map_work/` for Figure 01; they are visualization/preparation
products, not MPI runtime inputs. Run `f01-mpi_region_map.sh` to create
`figure/f01-mpi_region_map.png` and its four panel PNGs. Basin fills use
precomputed display-color indices, while dark outlines show actual basin-ID
boundaries. The MPI panels show all valid main-channel links and distinguish
retained, dropped, and invalid/unassigned bifurcation pathways using the
maintained vector-membership diagnostic and its dropped-path CSVs. Displayed
region cell counts describe partition balance, not measured runtime load.
Each MPI run must use a rank count matching its selected region map. MPI
GOSH files use the full `nextxy.nc` network and the machine-specific launcher
from `config/Launcher`; rank and thread counts remain visible in each script.

Future learner materials should describe the current MPI feature and its limits. They should not present the 2024 HPC note's old filenames, Binary-only workflow, or compiler instructions as current v5 procedure.
