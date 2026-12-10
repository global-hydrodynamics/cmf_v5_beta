# Phase 3b Survey — Computation-Time Analysis and Visualization

## Existing evidence and interface

Phase 3a records one sequential run each for OMP1, OMP4, MPI2-OMP2, and
MPI4-OMP1 over the selected 60-day period. Each `out/<experiment>/run_time.log`
uses key-value lines for experiment name, MPI rank state, OpenMP threads per
process, start/end timestamps, decimal elapsed seconds, and exit status. The
logged interval spans the model command, including MPI launcher/startup and
model initialization, calculation, I/O, and shutdown. The run logs are the
current measurement source; metadata and old reports preserve earlier
40-day/one-year measurements but are not inputs to this summary.

The current measured times are OMP1 3.512 s, OMP4 6.345 s, MPI2-OMP2 4.560 s,
and MPI4-OMP1 1.476 s. Expected OMP1-relative speedups are 1.000, 0.554,
0.770, and 2.379. They are single-run observations on one macOS workstation,
not a stable benchmark or profiling evidence.

## Implementation boundary

Use a two-stage data flow: s06 parses the four logs and writes one ordered CSV;
f06 renders only from that CSV. The visualization should show absolute wall
time and the OMP1-relative ratio in separate panels, with a speedup=1 reference
line and a clear note about the small Mekong domain and measured interval.
Visualization Gallery publication is not part of this Tutorial task.

No blocking data, scientific, or design question was found.
