# ext02 MPI Mekong — Maintainer Review Items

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
