# ext02 MPI Mekong — Phase 2b Survey

## Scope

The Phase 2 map preparation workflow produces two MPI region maps and a
separate dropped-bifurcation CSV for each region count. Figure 01 also needs
the shared basin-aggregation products, so `s01-mpi_map_setup.sh` must retain
`bifbsn_mpi.nc` and `bifcol_mpi.nc` in the ignored Tutorial `map_work/`.

## Reused visualization methods

- **p01-f01b/c — Raster River Map: Basin / Basin Color:** discrete categories,
  precomputed display indices, and an explicit distinction between colors and
  basin IDs.
- **p01-f03b — Vector River Map: Extended Network:** outlet-based river and
  bifurcation geometry. The MPI Figure additionally uses the maintained
  `analysis_mpi_dropped_bifurcation.py` classifier, whose process-local vector
  traversal is more complete than comparing endpoint region IDs.
- Shared `river_map_common.py` raster/geometry readers,
  `river_network_common.py` connectivity reader, `river_network_layout.py`
  panel geometry metadata, and `visualization/script/combine_panels.py`.

The method descriptions and inputs were checked in the current Visualization
Catalog and scripts. The old HPC note is historical context; v5 NetCDF maps
and current Gallery interfaces define the implementation. No Gallery asset or
catalog entry is published by this Tutorial task.
