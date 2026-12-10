# ext02 MPI Mekong — Phase 3a Survey

## Existing implementation and constraints

Phase 1 provides `s02-run_MPI2_OMP1.sh`, the 40-day scientific settings,
Tutorial-owned 2/4-region maps and diagnostics, and a configured shared MPI
Launcher. The old script is a validation vertical-slice, not one of the
approved final four experiments. Existing ordinary and MPI executables are
present and can be reused; no rebuild is needed. Existing local `config/Mkinclude`
and `config/Mkinclude_mpi` both use `-O3`, OpenMP, NetCDF, and
`-DSinglePrec_CMF`. The MPI configuration adds `-DUseMPI_CMF`; the `mpifort`
wrapper resolves to GNU Fortran, the same compiler family as the ordinary
build. The current Launcher uses `/opt/homebrew/bin/mpiexec -n`.

## Design decisions

Create four standalone scripts with repeated visible scientific settings and
Namelists, varying only parallel layout and the MPI map field. Use dedicated
output directories and a shared key/value timing-log format. A single
sequential observation per configuration is appropriate for this exploratory
stage; it cannot establish stable performance or general scaling. Keep
`out/mpi2-omp1/` and prior work reports untouched when retiring the old script.

## Risks and limits

MPI partitions have different dropped-bifurcation counts, so model outputs
need not be bitwise identical. Timings include launch and model setup and are
machine-specific. The local macOS run is not an HPC benchmark. Figure 02,
scientific output comparison, repeated timing, and cross-platform checks are
outside Phase 3a.
