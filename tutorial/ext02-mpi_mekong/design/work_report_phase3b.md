# Phase 3b Work Report — Computation-Time Analysis and Visualization

## Result

Implemented separate log analysis and CSV-driven rendering workflows. The
generated `out/analysis/computation_time.csv` contains the four runs in the
specified order. Values are OMP1 3.512 s / 1.000×, OMP4 6.345 s / 0.554×,
MPI2-OMP2 4.560 s / 0.770×, and MPI4-OMP1 1.476 s / 2.379×. All values were
read from the existing structured logs; the processor does not contain these
measurements as constants.

The two metric panels and combined Figure are in `figure/`. OMP1 uses neutral
gray and the three other layouts use distinct, non-ranking colors. Both plots
start at zero; the speedup panel marks 1×. The caption states that the result
is a single-run comparison for the small Mekong 15-minute case and that the
wall-time interval includes launcher/startup, initialization, calculation,
I/O, and shutdown.

## Interpretation and limits

For this one run, MPI4-OMP1 was fastest, while OMP4 and MPI2-OMP2 took longer
than OMP1. Synchronization or startup overhead could contribute, but no
profiling was performed and these measurements do not establish a general
advantage for MPI or a general disadvantage for OpenMP. Larger-scale
performance and scalability remain future `large01-mpi_global` work.

## Validation

The current run logs were processed by s06 and its values were checked against
the logged measurements. f06 regenerated the three PNGs using only the CSV.
Shell syntax, Python compilation, CSV contents, and the rendered layout were
checked. No simulation, model build, MPI map generation, detailed flow
comparison, or Gallery publication was performed.
