# Mekong reservoir allocation example

Run `./s01-allocate_dams.sh` from this directory to allocate the Mekong-specific
global processed input `../../data/reservoir/GRanD_allocated.csv` using the maintained shared
`allocate_dam.py` program. The script writes map-root `GRanD_river.csv`,
`GRanD_small.csv`, and `GRanD_error.csv` products. Allocation logic is shared
with `map/tools/script_reservoir/`; the wrapper uses the shared allocator-compatible input. The distinct `data/GRanD_alloc+Mekong.csv` remains a map-local source table and is not merged into the processed allocator input. Its field layout differs from the allocator contract.

This is allocation, not reservoir-operation parameter estimation. The legacy
v4 tools under `map/src/src_dam/` remain preserved as references.
