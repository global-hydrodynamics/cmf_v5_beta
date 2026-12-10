# ext02 MPI Mekong — Phase 3a Work Report

- **Date:** 2026-12-11 (Tokyo; run logs use local `-08:00` timestamps on Dec 10)
- **Branch:** `feature/package-builder`
- **Development level:** L1 — functional completion
- **Authorization:** [Phase 3a Workflow Prompt](development_prompts/p03a-parallel_execution_experiments.md)
- **Research:** DT-0286; VR-0332

## Implementation

Replaced the current Phase 1-only `s02-run_MPI2_OMP1.sh` with four independent
scripts: `s02-run_OMP1.sh`, `s03-run_OMP4.sh`, `s04-run_MPI2_OMP2.sh`, and
`s05-run_MPI4_OMP1.sh`. Each script exposes the comparison settings, writes its
own self-explanatory Namelist, copies the prebuilt executable before timing,
and saves logs, outputs, and Restart in its isolated run directory. The MPI
scripts use the existing `cmf_launch` and `config/Launcher`. The shell's Bash
`time` keyword records three decimal places in a common key/value `run_time.log`
with start/end timestamps and exit status. Existing `out/mpi2-omp1/` files and
Phase 1 reports were left intact.

The active ordinary and MPI configuration files agree on `-O3`, OpenMP,
NetCDF, and `SinglePrec_CMF`; the MPI configuration additionally enables
`UseMPI_CMF`. The MPI compiler wrapper resolves to GNU Fortran. Existing
executables were reused; no model recompilation or map regeneration occurred.

## Sequential runs and results

All runs used the same 40-day period, Mekong 15-minute map, standard
`nextxy.nc`, monthly Binary daily runoff, base timestep, adaptive stepping,
bifurcation routing, physical parameters, daily `outflw` NetCDF output, and
end-of-run NetCDF Restart. Order: OMP1, OMP4, MPI2-OMP2, MPI4-OMP1.

| Experiment | Workers | Elapsed [s] | Speedup vs OMP1 |
| --- | ---: | ---: | ---: |
| OMP1 | 1 | 2.502 | 1.000× |
| OMP4 | 4 | 4.323 | 0.579× |
| MPI2-OMP2 | 4 | 3.460 | 0.723× |
| MPI4-OMP1 | 4 | 1.235 | 2.026× |

Each run exited with status 0. OpenMP-only runtime environment logs reported
1 and 4 threads; the MPI GOSH files pass 2 and 1 threads per process to
`cmf_launch`. MPI rank logs reported `REGIONALL=2` or `4`, with
`NSEQMAX` values consistent with the corresponding map. Each `o_outflw2000.nc`
contains 40 time records, only the configured `outflw` data variable, and
finite values; each run has `restart2000021000.nc`. The Namelists are
identical after removing the MPI-only `CMPIREG` line.

The MPI rank logs contain expected warnings that some bifurcation channels lie
outside each rank's active domain. This matches the previously diagnosed
partition-dependent exclusions; it was not treated as a fatal error. The
2-region map previously diagnosed 21 dropped paths and the 4-region map 30.

## Environment and interpretation

macOS 14.3, Apple Silicon (`arm64`), GNU Fortran 16.2.0, OpenMP, NetCDF, and
the configured Open MPI launcher. Timing was one sequential observation per
configuration. OMP4 was slower than OMP1 in this run, while MPI4-OMP1 had the
lowest elapsed time. These measurements include process startup, model
initialization, calculation, I/O, and shutdown, but exclude preparation.
They are descriptive for this machine and order only; they do not establish
parallel efficiency, stable performance, or hydrologic equivalence. No
detailed numerical comparison, simulation-duration extension, repeated run,
or Figure 02 was performed.

## Outputs

- Machine-readable experiment record: `metadata/03a_parallel_experiments.json`.
- Per-run configuration, logs, daily output, and Restart: ignored
  `out/omp1/`, `out/omp4/`, `out/mpi2-omp2/`, and `out/mpi4-omp1/`.
- The historical `out/mpi2-omp1/` products remain present and unchanged.
