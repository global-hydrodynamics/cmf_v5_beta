# ext02 MPI Mekong — Maintainer Review Items

## Phase 1 approval update

The maintainer subsequently approved Phase 1 on `feature/package-builder` via
the archived [Phase 1 Workflow Prompt](development_prompts/p01-mpi_mekong_phase1.md).
The approved decisions are: generate a separate MPI configuration while
leaving the ordinary configuration unchanged; build in `src_main/mpi/`; keep
shared Fortran source; create Tutorial-owned 2-region products without
modifying the shared Mekong map; use `nextxy.nc` for both preparation and run;
use the existing bifurcation table and retain the dropped-pathway diagnostic;
and complete the 40-day MPI2-OMP1 sample on the current macOS environment.
Phases 2–4, Linux/WSL or HPC validation, performance claims, and the learner
manual are not included in this approval. See the Phase 1 [implementation plan](implementation_plan.md)
and [Work Report](work_report_phase1.md) for actual outcomes.

## Phase 2b approval

The maintainer authorized Figure 01 on `feature/package-builder`: visualize
original and MPI-aggregated basins, compare the 2- and 4-region maps, use the
existing dropped-pathway CSVs and model-local vector diagnostic, and retain the
two aggregation rasters needed by the Figure. The task is limited to map
visualization and its documentation/records. It does not authorize Phase 3
MPI/OpenMP experiment comparisons or changes to shared Map data or MPI
algorithms.

## Phase 3a approval

The maintainer authorized four independent parallel-execution GOSH files on
`feature/package-builder`: OMP1, OMP4, MPI2-OMP2, and MPI4-OMP1. Preserve the
40-day Phase 1 scientific inputs and output/Restart requirements, use the
existing executables, region maps, and configured MPI Launcher, and run each
once sequentially with decimal wall-clock timing. Replace the current Phase 1
MPI2-OMP1 wrapper while preserving its historical records and existing output
directory. This approval does not include Figure 02, detailed numerical
comparison, model changes, or the learner User Guide.

The recommendations below describe the original Phase 0 review boundary and
are retained as design history; the Phase 1 approval above supersedes the
Phase 0-only authorization statement.

These are the decisions that materially affect the design or Phase 1 scope. The survey makes recommendations, but the next phase should wait for review.

| Item | Recommendation | Why it matters |
| --- | --- | --- |
| Phase boundary | Approve Phase 0 artifacts first; issue a separate Phase 1 instruction after review. | The current task only authorizes survey and design. |
| MPI map counts | Keep shared `x01-mpi_map_setup.sh` defaults at 4/8/16; ext02 requests only 2 and 4 using maintained tools. | Avoid changing shared workflows solely for one Tutorial. |
| Map output ownership | Generate into a Tutorial-owned map-work copy, using only required input files copied from the shared Mekong Map. | Prevent `bifcol_mpi.nc`, temporary basins, or region maps from overwriting shared products. |
| Bifurcation handling | Continue using the standard bifurcation table; use and report the existing dropped-pathway diagnostic. No dedicated MPI table. | Current Fortran only activates paths with both endpoints in a process-local sequence; changing the table risks diverging from current behavior. |
| OMP4 control | Use the normal non-MPI build for OMP4; use an MPI-enabled build for MPI2-OMP2 and MPI4-OMP1. | This produces a true OpenMP control but means compile-time feature set differs. State that caveat when interpreting differences. |
| Portability claim | Validate first on this macOS/Open MPI environment; keep Linux/WSL as unverified future portability targets, not Phase 1 acceptance. | `s01-setup_fortran.sh` checks standalone MPI wrapper compilation but does not configure or validate the combined model build and launcher. |
| ext02 project registration | Keep the tutorial registry status as draft/design; do not mark it as an approved/implemented v5 project in `docs/dev_status.md` until the design is accepted. | The maintainer authorized Phase 0 on this branch, not implementation or release. |

No decision about GEDATSU/MONOLIS or a new MPI algorithm is needed here; those remain future architecture work.
