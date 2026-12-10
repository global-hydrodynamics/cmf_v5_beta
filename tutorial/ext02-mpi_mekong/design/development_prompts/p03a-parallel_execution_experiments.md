# ext02 MPI Mekong — Phase 3a: Parallel Execution Experiments

Project: ext02 MPI Mekong
Working branch: `feature/package-builder`
Development level: L1 — functional completion

## Objective and approved scope

Create four independent, directly editable GOSH scripts and run one 40-day
experiment for each, sequentially on the same machine. Compare OMP1 as the
baseline with OMP4, MPI2-OMP2, and MPI4-OMP1. Preserve the Phase 1 scientific
conditions, existing executables, Tutorial maps, and configured Launcher.
Replace the Phase 1-only MPI2-OMP1 wrapper; preserve its outputs and historical
reports. Do not build the model, alter algorithms or maps, run experiments in
parallel, perform detailed output comparisons, create Figure 02, or write the
learner User Guide.

## Experiment contract

| GOSH | MPI ranks | OpenMP threads per process | Executable | Region map |
| --- | ---: | ---: | --- | --- |
| `s02-run_OMP1.sh` | disabled | 1 | `MAIN_cmf` | none |
| `s03-run_OMP4.sh` | disabled | 4 | `MAIN_cmf` | none |
| `s04-run_MPI2_OMP2.sh` | 2 | 2 | `MAIN_cmf_mpi` | `mpireg-2.nc` |
| `s05-run_MPI4_OMP1.sh` | 4 | 1 | `MAIN_cmf_mpi` | `mpireg-4.nc` |

Use the Mekong 15-minute map and standard `nextxy.nc`, 2000-01-01 00:00 to
2000-02-10 00:00 exclusive, a 3600-second base timestep with adaptive stepping,
bifurcation routing, monthly Binary daily runoff, no initial Restart, daily
`outflw` NetCDF output, and an end-of-run NetCDF Restart. Keep physical
parameters, inputs, initial conditions, precision, and other scientific
conditions common. MPI rank count must match its region map. Use the common
`cmf_launch` and machine-local `config/Launcher` for MPI.

## Timing and acceptance

Each script keeps its own Namelist, executable copy, model/stdout logs, decimal
wall-time record, output, and Restart under `out/{omp1,omp4,mpi2-omp2,mpi4-omp1}/`.
Measure only the model command with Bash's portable `time` keyword: include
launch, initialization, calculation, I/O, and shutdown; exclude preparation.
Record experiment, MPI rank state/count, threads per process, start/end time,
elapsed seconds, and exit status even on model failure. Run OMP1, OMP4,
MPI2-OMP2, MPI4-OMP1 in that order, once each. Check requested parallel
configuration, common Namelist conditions, daily output records, Restart,
logs, and elapsed-time parsing. Treat these as single-machine descriptive
timings, not HPC performance claims. Do not require bitwise equality between
different MPI maps, whose dropped-bifurcation pathways differ.
