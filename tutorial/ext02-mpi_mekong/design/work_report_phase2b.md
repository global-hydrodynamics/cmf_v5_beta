# ext02 MPI Mekong — Phase 2b Work Report

- **Date:** 2026-12-11
- **Branch:** `feature/package-builder`
- **Development level:** L1 — functional completion
- **Authorization:** [Phase 2b Workflow Prompt](development_prompts/p02b-mpi_region_map_visualization.md)
- **Research:** DT-0285; VR-0331

## Changes

Updated `s01-mpi_map_setup.sh` to retain the aggregated basin ID and display
color rasters needed for Figure 01. Added `f01-mpi_region_map.sh` and its
Python renderer. The renderer uses the existing shared raster and network
readers, renders original/aggregated basin IDs with their precomputed display
indices and explicit ID boundaries, and overlays outlet-based main channels
and retained, dropped, and invalid/unassigned bifurcations. The dropped set is
read from each s01 CSV and checked against the maintained process-local vector
classifier. The existing Gallery panel-layout metadata and combiner preserve
equal map extents and physical map areas.

## Execution and observations

Commands, from the repository root:

```sh
CMF_V50_ROOT="$PWD" PYTHON_CMD="$PWD/.venv/bin/python" \
  ./tutorial/ext02-mpi_mekong/s01-mpi_map_setup.sh
MPLCONFIGDIR=/tmp/cmf-ext02-mpl PYTHON_CMD="$PWD/.venv/bin/python" \
  ./tutorial/ext02-mpi_mekong/f01-mpi_region_map.sh
```

s01 completed and regenerated both maps, both diagnostics, `bifbsn_mpi.nc`, and
`bifcol_mpi.nc` in Tutorial-local `map_work/`. The original basin map contains
414 positive IDs; aggregation contains 372. The diagnostic reported:

| MPI regions | Cells per region | Retained paths | Dropped paths | Invalid/unassigned |
| --- | --- | ---: | ---: | ---: |
| 2 | 3,283; 3,283 | 404 | 21 | 0 |
| 4 | 1,642; 1,642; 1,641; 1,641 | 395 | 30 | 0 |

Each map has 6,566 assigned river cells. Percentages and counts are partition
balance indicators, not runtime measurements. Dropped CSV endpoint counts
matched the maintained classifier for both maps.

The four rendered panels report the same `90–110°E, 5–35°N` extent, identical
765×1080 canvas dimensions, and identical map-area pixel bounds. The combined
Figure is 1626×2256 pixels. Visual inspection confirmed the basin changes,
region colors, river network, highlighted dropped paths, labels, and legends
are readable in the 2×2 layout.

![Figure 01 — MPI region maps](../figure/f01-mpi_region_map.png)

## Validation limits

`s01` and the Figure workflow ran with the existing Mekong map data. Shell
syntax, Python syntax, map dimensions and IDs, diagnostic counts, panel layout,
and the rendered Figure were checked. No CaMa-Flood rebuild or MPI simulation
was performed. This is operational and visual evidence only; it does not
establish partition quality, performance, or hydrologic accuracy. Phase 3
experiments remain unstarted.
