# ext02 MPI Mekong — Phase 1 Follow-up Work Report

- **Date:** 2026-12-10
- **Branch:** `feature/package-builder`
- **Starting commit:** `c4b1fc5e635371ea61994a9872be72aa18b0b193`
- **Instruction:** `development_prompts/p01b-tutorial01_and_system_setup.md`
- **Development level:** L1 — functional completion

## Work completed

Tutorial01 and the maintained `gosh_test/mek01` reference now select the
standard `map/mekong_15min/nextxy.nc` river network used by the ext02 MPI map
preparation. Other experiments that intentionally use `nextxy_noedge` were
left unchanged. Tutorial01 retains its monthly Binary runoff, daily NetCDF
outputs, final NetCDF Restart, 40-day period, and one-thread non-MPI execution.

Extended `s01-setup_fortran.sh` to report OS, architecture, CPU and memory
information where available, and free disk space. It detects a GNU-backed MPI
Fortran wrapper and launcher, then runs a 2-rank × 2-thread smoke program when
four CPUs are available. The program verifies `MPI_THREAD_FUNNELED`, rank
count, actual OpenMP team size, `MPI_Allreduce`, and NetCDF-Fortran read/write.
The smoke test uses the same `cmf_launch` helper as the ext02 sample. If MPI or
resources are unavailable, the Hybrid test is reported unavailable/skipped
and the non-MPI GNU Fortran/OpenMP path remains available. Resource values do
not select experiment rank/thread counts.

Added `config/Launcher.example` and `tools/cmf_mpi_launcher.sh`. The local
machine-specific `config/Launcher` is ignored and is written only after a
passing test and explicit confirmation. The local Launcher was saved from the
passing candidate. Existing `config/Mkinclude` and `config/Mkinclude_mpi` were
preserved; optional generated build candidates were declined. The ext02
MPI2-OMP1 workflow now calls `cmf_launch` and reports the selected local
Launcher path.

## Functional checks

Environment: macOS arm64; GNU Fortran 16.2.0, Open MPI, GNU Make 3.81,
NetCDF-Fortran 4.6.4, NetCDF-C 4.10.1, and 8 online CPUs. Physical cores,
memory, and disk space were reported by the interactive setup (8, 16.0 GiB,
208.3 GiB respectively).

- `bash -n` passed for the setup script, shared launcher helper, and ext02
  workflow. Non-interactive `s01-setup_fortran.sh` ran diagnostics only and
  made no configuration changes. Its Hybrid smoke test passed: 2 ranks × 2
  real OpenMP threads, MPI collectives, and NetCDF read/write.
- The interactive setup saved `config/Launcher` after confirmation. The user
  declined generated `Mkinclude` candidates; active normal and MPI build
  configurations remained unchanged.
- Tutorial01 was run from an isolated copy at
  `/tmp/tutorial01-get_started.sh` with output under
  `/tmp/out/tutorial01-get_started/`. It exited successfully after 40 days;
  `input_cmf.nam` selected `map/mekong_15min/nextxy.nc`, and the log reached
  `CALCULATION END`. Five configured daily NetCDF output files and the final
  `restart2000021000.nc` were produced. The repository's pre-existing
  Tutorial01 output directory was not touched.
- The developer reference `gosh_test/mek01-default_run.sh` completed in an
  isolated `/tmp/cmf-gosh-mek01` RUNDIR. Its generated Namelist selected
  `nextxy.nc`; the Binary outputs and Restart/CTL products were generated.
- The ext02 `s02-run_MPI2_OMP1.sh` ran from a temporary copy with its existing
  Tutorial-local map-work input copied to `/tmp/cmf-ext02-test/map_work/`.
  It exited successfully through the common saved Launcher. Both rank logs
  reported `REGIONALL=2` and `NSEQMAX=3283`; five daily NetCDF outputs and the
  end Restart were generated in the temporary run directory. Existing
  Tutorial output artifacts were not overwritten.
- The MPI map preparation script already copies and uses the same base
  `nextxy.nc` file; no map generation or shared map products were changed.

## Limits

These checks demonstrate setup and representative execution on one macOS
workstation. Linux, WSL, HPC launchers and scheduler-specific options remain
untested. This work does not assess hydrologic accuracy, MPI partition quality,
speedup, scaling, or numerical equivalence between the standard and noedge
networks. No MPI algorithm, map data, runoff, or Tutorial scientific setting
was changed.
