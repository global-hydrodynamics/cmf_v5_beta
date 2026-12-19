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
3. `s04-storage_estimates.sh` reads the shared ready-to-use
   `map/data/reservoir/GRSAD.nc` and `ReGeom.nc` datasets and writes
   `storage_estimates.csv`. It does not run conversion; if either file is
   missing, prepare the source archives with
   `map/data/reservoir/s01-convert_to_netcdf.sh`.
4. `s05-build_dam_params.sh` writes header-first `dam_params.csv` to the map
   root by default and writes a candidate/exclusion/tie report under the
   intermediate output directory. Its allocation, naturalized-output, year,
   grid, and output paths are in each wrapper's `User settings` section; review
   them for the target map before running.

The scientific Python implementations are shared in `map/tools/code/`.
The Mekong Extension Tutorial uses separate wrappers and keeps all generated
products under its ignored `out/reservoir_parameters/` directory. The legacy
workflow under `map/src/src_dam/` remains the reference implementation.

These parameter estimates do not establish hydrological validity. In
particular, a 100-year estimate from a 30-year record is an extrapolation. The
storage estimator writes these diagnostics by GRanD ID:

| Field | Meaning |
| --- | --- |
| `ObservedArea75_km2` | Unscaled 75th-percentile GRSAD enhanced surface area. |
| `ScaledArea75_km2` | Observed percentile area scaled to the original ReGeom maximum-area range. |
| `FloodStorage_mcm` | Estimated flood-control storage; negative sentinels indicate unavailable/invalid storage (`-998` missing GRSAD, `-997` invalid/insufficient GRSAD, `-996` missing ReGeom, `-999` invalid/insufficient curve or out-of-range estimate). |
| `TotalStorage_mcm` | GRanD capacity used for the capacity split. |
| `Method`, `FallbackReason` | Whether ReGeom estimation or a fallback sentinel was produced, and its reason. |
| `RepeatedAreaRegularized` | `true` when duplicate ReGeom area coordinates were adjusted in memory; otherwise `false`. |

Area diagnostic fields are blank when they could not be calculated. The final
parameter assembler maps unavailable storage sentinels to the established 37%
of total capacity fallback. The estimator preserves repeated ReGeom rows and
their storage values, perturbs only duplicate area coordinates by a tiny amount
bounded by the source 0.01 km² precision and adjacent spacing, then performs a
single linear interpolation and one storage-capacity scaling. This numerical
regularization does not resolve the physical ambiguity of equal observed areas.

For same-cell candidates the final screen uses total capacity, flood-control
storage, then valid allocation `area_Input`; this last field is a practical
drainage-area proxy, not a proof of tributary connectivity. Missing or tied
values leave the candidates ambiguous. The final `UpArea_km2` continues to
represent allocated CaMa `area_CaMa`.

The Qf fallback remains `2*Qn` when `0.4*Q100` is still below Qn. This follows
the historical v4 correction in [PR #105](https://github.com/global-hydrodynamics/CaMa-Flood_v4/pull/105),
which addressed a possible inversion of the storage–outflow relation under the
former `1.1*Qn` fallback. See the [Phase 3 Survey](../../../docs/reservoir_operation_phase3_survey.md),
[Phase 3 Work Report](../../../docs/reservoir_operation_phase3_work_report.md),
and [Phase 3 follow-up Work Report](../../../docs/reservoir_operation_phase3_followup_work_report.md)
for methods, comparisons, fallback counts, and limitations.
