# ext02 MPI Mekong — Phase 3a Finalization: 60-day experiments

- **Date:** 2026-12-11 (Tokyo; run logs use local `-08:00` timestamps on Dec 10)
- **Branch:** `feature/package-builder`
- **Development level:** L1 — functional completion
- **Research:** DT-0288; VR-0334

## Period and input

The final interval is 2000-01-01 00:00 through the exclusive 2000-03-01
00:00 boundary (60 days). The existing annual `repo-mek_1deg` NetCDF runoff,
matching input matrix, and daily 24-hour update remain in use. No Binary input
was substituted. Other scientific settings, parallel layouts, daily `outflw`
NetCDF output, end Restart, and the Bash timing method were unchanged.

The one-year experiment showed the same qualitative single-run ordering as the
40-day run: OMP4 and MPI2-OMP2 took longer than OMP1, while MPI4-OMP1 was
fastest. The 60-day period is retained to keep the Tutorial lightweight.

## Sequential results

Each script ran once, sequentially, in the required order.

| Experiment | Workers | Elapsed time | Speedup vs OMP1 |
| --- | ---: | ---: | ---: |
| OMP1 | 1 | 3.512 s | 1.000× |
| OMP4 | 4 | 6.345 s | 0.554× |
| MPI2-OMP2 | 4 | 4.560 s | 0.770× |
| MPI4-OMP1 | 4 | 1.476 s | 2.379× |

All four commands exited with status 0. Each `outflw` NetCDF contains 60
records on the 80 × 120 grid, labelled 2000-01-02 through 2000-03-01; all
576,000 values are finite. Each run has a readable
`restart2000030100.nc`, and model logs report calculation completion. MPI rank
counts match their existing 2-/4-region maps.

## Interpretation and limits

The relative ordering matches the prior 40-day and one-year measurements,
though exact speedups vary by period and run conditions. These are one-shot
macOS workstation timings for this small Mekong map, not a general parallel
performance or HPC claim. No model rebuild, map regeneration, repeated timing,
detailed discharge comparison, or scientific validation was performed.

The 40-day results remain in `work_report_phase3a.md` / DT-0286 / VR-0332. The
one-year results remain in `work_report_phase3a_followup.md` / DT-0287 /
VR-0333. Their timing and output metadata are retained in
`metadata/03a_parallel_experiments.json` under historical run sections; current
settings and `experiments` describe this final 60-day run.
