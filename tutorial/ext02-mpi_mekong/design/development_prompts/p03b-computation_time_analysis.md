# ext02 MPI Mekong — Phase 3b: Computation Time Analysis and Visualization

## Objective

Implement a reproducible timing-summary workflow for the four Phase 3a parallel
experiments. Keep data processing and plotting separate: `s06-computation_time.sh`
reads the structured run logs and writes `out/analysis/computation_time.csv`;
`f06-computation_time.sh` reads only that CSV and writes the elapsed-time,
speedup, and combined Figures. Do not rerun the simulations.

## Scientific and workflow requirements

- Use experiment order OMP1, OMP4, MPI2-OMP2, MPI4-OMP1.
- Read measured `ElapsedSeconds`, `MPIRanks`, `OpenMPThreadsPerProcess`, and
  `ExitStatus`; reject missing logs, failed runs, malformed values, and
  non-finite or non-positive elapsed times.
- Set `mpi_ranks` blank when MPI is disabled; calculate total workers using
  one process in that case. Calculate speedup as OMP1 elapsed time divided by
  each experiment's elapsed time.
- Keep measured values derived from the current logs, never hard-code the
  example timings. Print a concise terminal summary.
- Render a zero-based elapsed-time panel and speedup panel. Use identical
  experiment order and neutral, distinguishable colors; draw a speedup=1
  reference line. Label the small Mekong 15-minute case and explain that timing
  includes launcher/startup, initialization, computation, I/O, and shutdown.
- Interpret one-shot timings cautiously. Do not infer that OpenMP or MPI is
  generally superior; detailed profiling and large-scale scalability belong to
  future `large01-mpi_global` work.

## Deliverables and acceptance

- `s06-computation_time.sh` and its Python processor.
- `f06-computation_time.sh` and its Python renderer.
- `out/analysis/computation_time.csv`.
- `figure/f06a-computation_time-elapsed.png`,
  `figure/f06b-computation_time-speedup.png`, and
  `figure/f06-computation_time.png`.
- Update the Tutorial Design, Implementation Plan, metadata, and concise Survey
  and Work Reports.
- Run s06 then f06 using the existing 60-day logs. Confirm the requested
  measured values and speedups, inspect the saved figures, and check Shell and
  Python syntax. Do not rerun model simulations, rebuild, regenerate MPI maps,
  add Gallery entries, or create a learner guide.
