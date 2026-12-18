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

This directory also contains map-oriented wrappers for the reusable Phase 3
estimators. Run them from a map-local `script_reservoir/` copy, in order:

1. `s02-flow_statistics.sh` reads annual NetCDF `outflw` files and writes
   `reservoir_parameters/discharge_statistics.nc`.
2. `s03-return_period_discharge.sh` writes the keyed
   `return_period_discharge.csv` using the legacy Gumbel L-moment estimator.
3. `s04-storage_estimates.sh` reads the original shared GRSAD/ReGeom source
   files and writes `storage_estimates.csv`.
4. `s05-build_dam_params.sh` writes header-first `dam_params.csv` to the map
   root by default and writes a candidate/exclusion/tie report under the
   intermediate output directory. Its allocation, naturalized-output, year,
   grid, and output paths are in each wrapper's `User settings` section; review
   them for the target map before running.

The scientific Python implementations are shared in `map/tools/code/`.
The Mekong Extension Tutorial uses separate wrappers and keeps all generated
products under its ignored `out/reservoir_parameters/` directory. The legacy
workflow under `map/src/src_dam/` remains the reference implementation.

These parameter estimates reproduce the existing estimator behavior; they do
not establish hydrological validity. In particular, a 100-year estimate from
a 30-year record is an extrapolation. See the [Phase 3 Survey](../../../docs/reservoir_operation_phase3_survey.md)
and [Phase 3 Work Report](../../../docs/reservoir_operation_phase3_work_report.md)
for methods, comparisons, fallback counts, and limitations.
