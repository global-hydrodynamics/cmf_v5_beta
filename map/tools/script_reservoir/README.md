# Reservoir map preprocessing

This directory contains the maintained shared reservoir allocation wrapper.
Run `s01-allocate_dams.sh` from a map-local copy of `script_reservoir/`. It
uses the shared `map/tools/code/allocate_dam.py` utility to assign the
configured GRanD list to river and small-catchment locations and writes
`GRanD_river.csv`, `GRanD_small.csv`, and `GRanD_error.csv` to the map root.

By default, the shared template reads the Git-managed global source list at
`map/data/reservoir/GRanD_allocated.csv`. For the Mekong sample, the map-local copy uses the same allocator-compatible
global list. Its separate `data/GRanD_alloc+Mekong.csv` table is preserved as
a distinct map-specific dataset and is not merged into this input. The rules and allocation program
are unchanged by this directory move.

This workflow performs location allocation only. It does not estimate
reservoir-operation parameters; the later estimation scripts will be added
when that implementation phase begins. The legacy workflow under
`map/src/src_dam/` remains as a reference.
