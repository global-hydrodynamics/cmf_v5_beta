# Phase 1 — Inflow Point Setup and Map Preprocessing

## Purpose

Use a selected CaMa-Flood Base Map to inspect inflow locations, record their current grid allocation, and prepare a scenario-local routing overlay. This workflow covers point setup and Map preprocessing only; it does not add inflow time series or run the model.

## Agent workflow

1. Read the confirmed contract in [`docs/upstream_inflow_scheme_design.md`](../../../../docs/upstream_inflow_scheme_design.md), this extension's [`tutorial_design.md`](../../tutorial_design.md), and the current Map metadata.
2. Inspect each proposed location against the chosen Base Map with `analysis_river_point_info.py`. Check the one-based Fortran indices, cell/outlet coordinates, drainage area, and network context. Do not copy old indices without checking the current Map.
3. Save the reviewed points in `inflow/<scenario>/inflow_points.csv` using the documented columns. The CSV records the point ID, name, one-based `ix`/`iy`, coordinates, and drainage area.
4. Run `s02-inflow_map_setup.sh` (or call `map/tools/code/param_inflow_set_map.py`) to create `nextxy_inflow.nc` in a scenario-owned output directory. The default mode is `INFLOW_BASINS`; `ALL_BASINS` is also available to the generic tool.
5. Inspect the generated NetCDF variables, dimensions, mask counts, and selected point IDs. Keep the shared Base Map unchanged.
6. Report the chosen cells, generated overlay path, checks, and remaining limitations. Human review is recommended for scientific point placement, but is not a program execution gate.

## Reproducible commands

From the repository root, after activating the configured Python environment:

```bash
CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s01-inflow_point_setup.sh
CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s02-inflow_map_setup.sh
```

The sample shells use the current Mekong 15-minute NetCDF Base Map and Vientiane/Ubon example. Edit the scenario CSV and shell settings for another Map or points. Generated Map outputs under `tutorial/ext01_inflow_scheme/map/` are local learner products and are Git-ignored.

## Scientific and implementation limits

The preprocessing tool traces upstream cells on the original main-channel `nextxy` network and excludes the point's upstream cells while retaining the point cell. `INFLOW_BASINS` selects basin groups with `bifbsn.nc` by default; `basin.nc` can be selected explicitly. `ALL_BASINS` skips basin-group exclusion. Both modes cut the upstream cells. The diagnostic `upst_mask` values are `-9999` invalid, `-3` other basin excluded, `-2` upstream excluded, `0` ordinary active, and positive values for point IDs.

This workflow does not test Fortran bifurcation endpoint handling, inflow time-series reading, water-budget effects, restart behavior, or hydrological response. In particular, bifurcation pathways crossing an excluded upstream area remain a later scientific integration check.
