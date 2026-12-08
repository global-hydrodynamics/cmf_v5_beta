# Phase 1 Follow-up — Work Report

## Changes

- Added explanatory scientific/technical comments to `s01-inflow_point_setup.sh` and `s02-inflow_map_setup.sh` without changing their execution sequence.
- Extended the shared NetCDF writer with optional per-call global, variable, and coordinate attributes. Existing default behavior is unchanged.
- Replaced the private NetCDF implementation in `param_inflow_set_map.py` with a call to `write_raster()`. Product metadata remains prepared by the Inflow tool; the registry continues to define ordinary product variables and attributes.
- Moved Map-dependent ID, index, duplicate-cell, invalid-cell, and routing checks into `build_overlay()`. `read_points()` now parses the CSV and its required fields. Existing rejection behavior is retained and duplicate IDs are covered explicitly.
- Updated `tutorial_design.md` to state that Steps 1–2 and representative Mekong L1 checks are implemented, while later steps, full simulation/scientific evaluation, learner manual, and distribution validation remain pending.

## Result

Both maintained Shells ran on the current Mekong NetCDF sample. The regenerated local `nextxy_inflow.nc` was compared to the saved pre-change file: dimensions, variable names, all `nextx`/`nexty`/`upst_mask` data, coordinate values and attributes, global attributes, variable attributes, dtypes, and fill values matched. Focused tests passed (19 tests); Shell syntax and Python compilation passed.

No Fortran build, model run, or hydrological validation was performed. Existing limitations concerning bifurcation endpoints and routing-cut effects remain unchanged.
