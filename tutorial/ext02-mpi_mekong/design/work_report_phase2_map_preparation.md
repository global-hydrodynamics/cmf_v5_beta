# ext02 MPI Mekong — Phase 2 Map Preparation Work Report

- **Date:** 2026-12-11
- **Branch:** `feature/package-builder`
- **Starting commit:** `d9d24f6f0de0a179855311a5b0d315a8552e7cb5`
- **Development level:** L1 — functional completion

## Work completed

Updated `s01-mpi_map_setup.sh` to generate the 2- and 4-region maps from the
standard Mekong `nextxy.nc` workflow. The script copies the four required base
map inputs into the ignored Tutorial-local `map_work/`, performs `standard`
basin aggregation once, and uses that shared aggregation for both region
assignments. It creates a distinct dropped-bifurcation CSV for each count and
removes the temporary aggregated-basin and visualization-only color products
after both assignments finish. `tutorial_design.md` now records these outputs
and the partial Phase 2 status.

## Execution and observed results

Command:

```sh
CMF_V50_ROOT="$PWD" PYTHON_CMD="$PWD/.venv/bin/python" \
  ./tutorial/ext02-mpi_mekong/s01-mpi_map_setup.sh
```

The run completed successfully using the maintained map tools and the shared
Mekong map inputs. It generated ignored Tutorial-local products:

- `map_work/mpireg-2.nc`: 80 × 120, `mpireg` IDs `-9999`, 1, 2; 3,283 cells
  in each region.
- `map_work/mpireg-4.nc`: 80 × 120, `mpireg` IDs `-9999`, 1–4; region sizes
  1,642, 1,642, 1,641, and 1,641 cells.
- `map_work/dropped_bifurcation_paths-2.csv`: 21 dropped paths out of 425.
- `map_work/dropped_bifurcation_paths-4.csv`: 30 dropped paths out of 425.

The newly generated 2-region `mpireg` array exactly matches the pre-run map.
SHA-256 checks before and after confirmed that the four shared source files
(`params.nml`, `basin.nc`, `bifprm.csv`, and `nextxy.nc`) were unchanged; the
Tutorial-local copies also match those source hashes. Temporary aggregation
products and the former unqualified diagnostic CSV were removed by the
workflow. `sh -n` and `git diff --check` passed.

## Limits

This confirms map generation, region IDs, per-count diagnostic creation, and
input preservation. It does not run an MPI simulation, assess hydrologic
accuracy, or evaluate partition quality. Comparative visualization remains in
Phase 2; experiment comparison remains in Phase 3.
