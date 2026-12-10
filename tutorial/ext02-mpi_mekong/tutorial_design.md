# Tutorial Design — ext02: MPI Mekong

**Status:** Phase 1 implementation and L1 operational validation, plus Phase 2 map preparation and Figure 01 visualization, are complete on `feature/package-builder`. Phases 3–4 and the learner User Guide remain future work. The branch-local project status is a proposal pending publication to `origin/main`.

## Purpose and audience

ext02 is a proposed, intermediate-level Extension Tutorial for users familiar with building and running CaMa-Flood. It will explain the existing basin-based MPI option through a small Mekong 15-minute example. The goal is to make the current implementation usable and understandable, not to redesign its parallel algorithm or claim performance gains. A future ext03 may study larger global or HPC runs; it is outside this proposal.

## Learning objectives

Learners should be able to:

- explain how MPI region IDs relate to MPI ranks and how the existing map tools form regions from aggregated basins;
- configure and identify a compatible MPI-enabled build and launcher, while understanding that the ordinary non-MPI build remains supported;
- run independent OpenMP, MPI, and hybrid configurations with isolated outputs;
- inspect region maps, process logs, NetCDF outputs, Restart products, and the dropped-bifurcation diagnostic;
- distinguish execution compatibility and numerical differences from claims about scientific accuracy or scaling.

## Scientific and technical contract

The Tutorial preserves the current v5 MPI implementation. It uses the standard `standard` basin-merge mode, the maintained basin aggregation and region assignment tools, rank-to-region ordering, the existing collective operations, and current model I/O. It introduces no inter-process river-exchange algorithm or per-process map/runoff I/O. MPI region maps and the process count must agree. Bifurcation pathways whose two endpoints are not both active in a process-local vector are omitted from that process's active pathway lists; the existing dropped-pathway diagnostic is used to expose this partition effect. This is not a dedicated MPI bifurcation parameter product.

Forcing, map science, physical parameters, initial conditions, period, and output cadence follow Tutorial01. Tutorial01 covers 2000-01-01 00:00 through 2000-02-10 00:00 exclusive (40 days), uses the standard `nextxy.nc` network on the Mekong 15-minute map, monthly daily Binary runoff in mm day-1, a 3600-second base timestep with adaptive stepping, bifurcation routing, and daily NetCDF outputs plus an end-of-run NetCDF Restart. Its current script uses one OpenMP thread and the non-MPI executable; the tutorial's standard connectivity also matches ext02's MPI map preparation.

Run `s01-setup_fortran.sh` before the MPI example. The setup reports
machine-resource information for user reference and checks a 2-rank ×
2-thread MPI/OpenMP/NetCDF smoke case when the local launcher and at least four
available CPUs permit it. A successful launcher may be saved to the ignored
`config/Launcher` after confirmation. The shared `cmf_launch` helper reads that
machine configuration; `MPI_NPROCS` and `OMP_NUM_THREADS` remain experiment
settings in `s02-run_MPI2_OMP1.sh`. Resource counts are not used to tune the
experiment automatically. If MPI is unavailable, the ordinary GNU Fortran +
OpenMP build remains usable, while this MPI-specific sample cannot run.

## Proposed experiment matrix

| Experiment | MPI ranks | OpenMP threads | Region map | Role |
| --- | ---: | ---: | --- | --- |
| OMP4 | 1 (MPI disabled) | 4 | none | OpenMP reference |
| MPI2-OMP2 | 2 | 2 | `mpireg-2.nc` | hybrid |
| MPI4-OMP1 | 4 | 1 | `mpireg-4.nc` | MPI reference |

All three use the same scientific inputs and run period, separate project output directories, and an equal total of four worker threads. Distinct MPI partitions can exclude different bifurcation pathways; therefore bit-identical outputs are not an acceptance requirement. Differences should be measured and interpreted alongside region and pathway diagnostics. Elapsed time is descriptive only. The initial Phase 1 vertical slice is MPI2-OMP1 and is not necessarily retained as a learner experiment.

## Development phases

| Phase | Scope | Level | Gate / status |
| --- | --- | --- | --- |
| 0 | Survey current and legacy assets; specify a reviewable contract and plan | L0 | Complete; Phase 0 findings remain historical in `design/survey_report.md`. |
| 1 | MPI setup, independent build, Tutorial-owned two-region map, and MPI2-OMP1 40-day run | L1 | Complete on macOS arm64; build, map preparation, run outputs, and Restart checked. |
| 2 | Prepare and visualize 2- and 4-region maps; inspect dropped pathways | L1 | Complete on `feature/package-builder`; Figure 01 compares basin aggregation and both region maps with the existing per-count diagnostics. |
| 3 | Run OMP4, MPI2-OMP2, and MPI4-OMP1; compare outputs and descriptive runtime | L2 | Not started. |
| 4 | Learner documentation and development-record consolidation | L1 | Not started; no User Guide is claimed. |

Phase 1's acceptance evidence and limits are summarized in the [implementation plan](design/implementation_plan.md) and [Work Report](design/work_report_phase1.md). The Phase 1 vertical-slice MPI2-OMP1 run is functional evidence; it does not validate hydrologic accuracy, speedup, partition quality, or portability beyond the tested platform.

The current `s02-run_MPI2_OMP1.sh` keeps only daily `outflw` NetCDF output and
an end-of-run NetCDF Restart. Discharge is sufficient for comparing the
parallel execution paths; storage, elevation, and flood-state outputs are not
needed by this initial MPI/OpenMP runtime example.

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
Each MPI run must use a rank count matching its selected region map.
`s02-run_MPI2_OMP1.sh` uses the 2-region map and full `nextxy.nc` network, with
outputs under ignored `out/mpi2-omp1/`. Its machine-specific launcher comes
from `config/Launcher`, while MPI rank/thread counts remain in the experiment
script.

Future learner materials should describe the current MPI feature and its limits. They should not present the 2024 HPC note's old filenames, Binary-only workflow, or compiler instructions as current v5 procedure.
