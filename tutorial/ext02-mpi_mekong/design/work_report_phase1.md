# ext02 MPI Mekong — Phase 1 Work Report

- **Date:** 2026-12-10
- **Branch:** `feature/package-builder` (maintainer-selected `package-builder`)
- **Starting commit:** `8ab0eb3facaf96b04360667c7ef3acb9f50e20ef`
- **Instruction:** `design/development_prompts/p01-mpi_mekong_phase1.md`
- **Development level:** L1 — functional completion

## Work completed

Extended the root `s01-setup_fortran.sh` with an independent MPI configuration
candidate. It finds an MPI wrapper and launcher, then compiles, links, and runs
a two-process check combining MPI, OpenMP, and NetCDF. After confirmation, the
setup created the local `Mkinclude_mpi` candidate and ignored
`config/Mkinclude_mpi`; the existing normal `config/Mkinclude` and ordinary
`src_main/` artifacts were not changed. Added the tracked GNU template
`config/Mkinclude_gfortran_mpi`.

The shared `src_main/Makefile` now accepts the source and configuration paths
from an isolated build directory. `src_main/mpi/Makefile` reuses those build
rules while producing objects, modules, archive, and `MAIN_cmf_mpi` only under
`src_main/mpi/`. The existing `.F90` sources remain shared. The ordinary build
entry point and executable name are unchanged. A disposable ordinary `make clean all`
using `config/Mkinclude` also succeeded under `/tmp/cmf-ext02-normal-build-check`;
the repository ordinary executable and active configuration were left untouched.

Added `s01-mpi_map_setup.sh` and `s02-run_MPI2_OMP1.sh` to the ext02 Tutorial.
The map script copies only `params.nml`, `basin.nc`, `bifprm.csv`, and the full
`nextxy.nc` into ignored `map_work/`, then invokes maintained map tools there.
The run script uses Tutorial01's scientific and I/O settings, but selects the
full `nextxy.nc` and generated `mpireg-2.nc`; output and Restart files go to
ignored `out/mpi2-omp1/`. The default shared `x01-mpi_map_setup.sh` count list
and the shared Mekong map were not changed. No MPI-specific bifurcation table
was created.

## Execution and results

- Environment: macOS arm64; GNU Fortran 16.2.0, Open MPI 5.0.7, GNU Make 3.81,
  NetCDF-Fortran 4.6.4, NetCDF-C 4.10.1.
- Setup: `./s01-setup_fortran.sh`; accepted creation and activation of the
  MPI-specific candidate, declined regeneration of the existing normal
  candidate. Combined MPI/OpenMP/NetCDF and 2-rank launcher check passed.
- Build: `make -C src_main/mpi clean all`; produced
  `src_main/mpi/MAIN_cmf_mpi`. Build products are isolated. One existing unused
  import warning appeared; no compile or link failure remained.
- Map: `CMF_V50_ROOT="$PWD" PYTHON_CMD="$PWD/.venv/bin/python" ./tutorial/ext02-mpi_mekong/s01-mpi_map_setup.sh`.
  The first attempt with system `python3` stopped because NumPy was unavailable;
  the repository `.venv` retry succeeded. `mpireg-2.nc` assigns 3,283 river
  cells to each region. The diagnostic examined 425 bifurcation paths: 404
  retained, 21 dropped (5 channel, 16 floodplain-only), 0 invalid/unassigned.
  The dropped CSV is diagnostic only.
- Simulation: `CMF_V50_ROOT="$PWD" MPIEXEC="$(command -v mpiexec)" ./tutorial/ext02-mpi_mekong/s02-run_MPI2_OMP1.sh`.
  Completed 2000-01-01 00:00 through the exclusive 2000-02-10 00:00 boundary
  using two MPI ranks and one OpenMP thread per rank. Both per-rank logs report
  `REGIONALL=2` and `NSEQMAX=3283`.
- Output: `o_outflw2000.nc`, `o_storge2000.nc`, `o_sfcelv2000.nc`,
  `o_flddph2000.nc`, and `o_fldfrc2000.nc` each contain 40 daily records.
  `restart2000021000.nc` contains the end-of-run NetCDF Restart. The logs reach
  timestep 960 and end time 2000-02-10 00:00. No fatal/runtime error or
  NaN/Infinity marker was found. A warning about bifurcation channels outside
  the active domain appears and is documented alongside the 21 dropped paths.

## Implementation findings

The first isolated Makefile attempt used broad `VPATH`; GNU Make found the
ordinary build's existing `.o` files and skipped MPI compilation. The rule now
searches only parent `.F90`/`.f90` source files, preventing object/module reuse.
The shared Makefile also required an explicit mapping from `MAIN_cmf.F90` to
`MAIN_cmf_mpi.o`; this is now provided without duplicating source.

No MPI algorithm, scientific parameter, forcing dataset, shared map product,
ordinary executable, or normal active configuration was changed. The setup's
MPI candidate and the generated Tutorial map/run products are machine-local or
ignored and are not repository deliverables.

## Validation limits and handoff

This validates build, map-preparation, and operational execution on one macOS
Mekong setup. It does not establish hydrologic accuracy, bitwise equivalence to
Tutorial01, partition quality, speedup, other process/thread counts, or
Linux/WSL/HPC portability. Phase 2 visualization, Phase 3 comparisons, Phase 4
learner documentation, package assembly, and scientific evaluation remain
outside this completed Phase 1.

The five NetCDF output files total 3,356,546 bytes (about 3.20 MiB), each has
shape `(40, 120, 80)`, and the configured fields contain only finite values.
The end Restart is 178,560 bytes and has one time record.
