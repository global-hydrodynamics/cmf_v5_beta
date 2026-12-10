# Tutorial Design — ext02: MPI Mekong

**Status:** Phase 0 survey and design proposal; awaiting maintainer review. No MPI Tutorial implementation or model execution is claimed.

## Purpose and audience

ext02 is a proposed, intermediate-level Extension Tutorial for users familiar with building and running CaMa-Flood. It will explain the existing basin-based MPI option through a small Mekong 15-minute example. The goal is to make the current implementation usable and understandable, not to redesign its parallel algorithm or claim performance gains. A future ext03 may study larger global or HPC runs; it is outside this proposal.

## Learning objectives

Learners should be able to:

- explain how MPI region IDs relate to MPI ranks and how the existing map tools form regions from aggregated basins;
- configure and identify a compatible MPI-enabled build and launcher;
- run independent OpenMP, MPI, and hybrid configurations with isolated outputs;
- inspect region maps, process logs, NetCDF outputs, Restart products, and the dropped-bifurcation diagnostic;
- distinguish execution compatibility and numerical differences from claims about scientific accuracy or scaling.

## Scientific and technical contract

The Tutorial preserves the current v5 MPI implementation. It uses the standard `standard` basin-merge mode, the maintained basin aggregation and region assignment tools, rank-to-region ordering, the existing collective operations, and current model I/O. It introduces no inter-process river-exchange algorithm or per-process map/runoff I/O. MPI region maps and the process count must agree. Bifurcation pathways whose two endpoints are not both active in a process-local vector are omitted from that process's active pathway lists; the existing dropped-pathway diagnostic is used to expose this partition effect. This is not a dedicated MPI bifurcation parameter product.

Forcing, map science, physical parameters, initial conditions, period, and output cadence follow Tutorial01. Tutorial01 currently covers 2000-01-01 00:00 through 2000-02-10 00:00 exclusive (40 days), uses the Mekong 15-minute map, monthly daily Binary runoff in mm day-1, a 3600-second base timestep with adaptive stepping, bifurcation routing, and daily NetCDF outputs plus an end-of-run NetCDF Restart. Its current script uses one OpenMP thread and the non-MPI executable.

## Proposed experiment matrix

| Experiment | MPI ranks | OpenMP threads | Region map | Role |
| --- | ---: | ---: | --- | --- |
| OMP4 | 1 (MPI disabled) | 4 | none | OpenMP reference |
| MPI2-OMP2 | 2 | 2 | `mpireg-2.nc` | hybrid |
| MPI4-OMP1 | 4 | 1 | `mpireg-4.nc` | MPI reference |

All three use the same scientific inputs and run period, separate project output directories, and an equal total of four worker threads. Distinct MPI partitions can exclude different bifurcation pathways; therefore bit-identical outputs are not an acceptance requirement. Differences should be measured and interpreted alongside region and pathway diagnostics. Elapsed time is descriptive only. The initial Phase 1 vertical slice is MPI2-OMP1 and is not necessarily retained as a learner experiment.

## Development phases

| Phase | Scope | Level | Gate |
| --- | --- | --- | --- |
| 0 | Survey current and legacy assets, propose contract and plan | L0 | This design is reviewed by the maintainer |
| 1 | First local MPI-enabled build, tutorial-owned `mpireg-2.nc`, and MPI2-OMP1 execution | L1 | End-to-end run and output/Restart checks pass |
| 2 | Make MPI build and launch settings usable on the confirmed development platform; document portability limits | L1 | Reproducible setup and launch on that platform |
| 3 | Prepare and visualize 2- and 4-region maps using maintained tools | L1 | Both maps and their diagnostics are inspectable |
| 4 | Run OMP4, MPI2-OMP2, and MPI4-OMP1; compare outputs and descriptive runtime | L2 | Three isolated runs complete and comparisons/limits are recorded |
| 5 | Learner documentation and development-record consolidation | L1 | Guide reviewed; no claim of package validation unless performed |

Phase 0 authorizes no later phase. Phase details and the Phase 1 acceptance plan are in [`design/implementation_plan.md`](design/implementation_plan.md); questions for review are in [`design/maintainer_decisions.md`](design/maintainer_decisions.md).

## Tutorial-owned files and reuse

Tutorial-generated maps, run configurations, logs, outputs, Restart files, analysis tables, and figures should be owned by `tutorial/ext02-mpi_mekong/`. Reuse the shared Mekong base map, runoff, and Tutorial01 settings read-only. MPI map preparation must not overwrite shared map products; the Phase 1 plan proposes a small tutorial-local map-work copy of the generator inputs and outputs. Reuse `x01-mpi_map_setup.sh` and its Python programs where the local-output arrangement permits; any wrapper changes require a separately reviewed Phase 1 implementation.

Future learner materials should describe the current MPI feature and its limits. They should not present the 2024 HPC note's old filenames, Binary-only workflow, or compiler instructions as current v5 procedure.
