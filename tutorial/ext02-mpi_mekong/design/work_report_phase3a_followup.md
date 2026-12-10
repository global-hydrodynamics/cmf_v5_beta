# ext02 MPI Mekong — Phase 3a Follow-up Work Report: One-year experiments

- **Date:** 2026-12-11 (Tokyo; run logs use local `-08:00` timestamps on Dec 10)
- **Branch:** `feature/package-builder`
- **Development level:** L1 — functional completion
- **Research:** DT-0287; VR-0333

## Scope and input

Extended the four Phase 3a GOSH runs from 40 days to the full leap year
2000: 2000-01-01 00:00 through the exclusive 2001-01-01 00:00 boundary. The
Mekong 1-degree Binary fixture contains only January and February, while the
existing `inp/repo-mek_1deg/runoff2000.nc` contains all 366 daily records. The
annual file uses the same 20 × 30 grid, daily `mm day-1` fields, and paired
NetCDF input matrix. Its first 60 fields were compared exactly with the
January-February Binary fixture (all array values equal; maximum absolute
difference 0). The scripts therefore use the existing annual NetCDF form of
the same runoff series; no forcing values, spatial mapping, unit, or daily
update frequency changed. No source data were regenerated.

## Execution and results

Used the existing ordinary/MPI executables, Tutorial-owned region maps,
configured Launcher, and the existing isolated `out/` directories. Runs were
executed sequentially once, in the requested order.

| Experiment | Workers | Elapsed time (40 days) | Elapsed time (1 year) | Speedup vs OMP1 (1 year) |
| --- | ---: | ---: | ---: | ---: |
| OMP1 | 1 | 2.502 s | 26.777 s | 1.000× |
| OMP4 | 4 | 4.323 s | 42.662 s | 0.628× |
| MPI2-OMP2 | 4 | 3.460 s | 29.028 s | 0.922× |
| MPI4-OMP1 | 4 | 1.235 s | 9.044 s | 2.961× |

All commands exited with status 0. Every output NetCDF contains exactly 366
`outflw` time records on the 80 × 120 grid, labelled from 2000-01-02 through
2001-01-01, with all 3,513,600 grid/time values finite. Each run wrote
`restart2001010100.nc`; the model log(s) report calculation completion. The
MPI runs used 2 ranks with `mpireg-2.nc` and 4 ranks with `mpireg-4.nc`; the
configured OpenMP threads per process were 2 and 1 respectively.

The historical 40-day elapsed times and outputs are documented in the
original [Phase 3a report](work_report_phase3a.md), [metadata history](../metadata/03a_parallel_experiments.json),
and DT-0286 / VR-0332. Run directories and `run_time.log` were reused as
requested; the original 40-day values were preserved before those logs and
products were replaced.

## Interpretation and limits

OMP4 remained slower than OMP1 in this single run; MPI4-OMP1 was fastest,
while MPI2-OMP2 was slightly slower than OMP1. The one-year runs reduce the
relative weight of fixed startup overhead compared with the 40-day runs, but
these single observations still depend on the Mekong problem size, this
macOS arm64 machine, runtime scheduling, communication/synchronization cost,
and run order. They do not establish that one parallelization method is
generally superior or provide an HPC benchmark. There was no repeated timing,
detailed discharge comparison, or scientific evaluation. No model rebuild or
MPI map regeneration was performed; Figure 02 remains outside scope.
