# Reservoir Operation Scheme — Phase 3 Work Report

**Task:** DT-0305
**Reference commit:** `a1ae343`
**Branch:** `feature/package-builder`
**Date:** 2026-12-18
**Result:** Phase 3 parameter-estimation workflow implemented and run on the full Mekong 1981–2010 estimation period.

## Summary

Added reusable Python implementations for the legacy discharge statistics,
Gumbel Q100 estimation, GRSAD/ReGeom storage estimation, and final parameter
assembly. Added map-oriented and Mekong Tutorial Shell wrappers. The actual
Mekong run produced 30-year statistics for all 244 allocated river reservoirs,
244 Q100 records, 244 storage estimates, and a header-first `dam_params.csv`
containing 234 selected reservoirs. Generated products remain in the ignored
`tutorial/ext03-reservoir_operation/out/reservoir_parameters/` directory; no
Map data or external reservoir source files were modified.

This establishes implementation compatibility and product integrity, not
hydrological validity, reservoir-operation performance, or the reliability of
the 100-year extrapolation from a 30-year sample.

## Implementation

The four reusable scientific implementations are under `map/tools/code/`:

- `reservoir_flow_stats.py` reads one annual `outflw` NetCDF grid at a time,
  samples one-based map indices, and writes keyed `discharge_statistics.nc`.
  It stores `annual_max_discharge`, `annual_mean_discharge`,
  `long_term_mean_discharge`, and `valid_daily_records`, with `grand_id` and
  `year` coordinates, explicit `m3 s-1` units, and a `1e20` missing sentinel.
  Annual filenames define the statistical year, so next-January-1 interval-end
  timestamps remain in the preceding year's file.
- `reservoir_return_flow.py` applies the v4 Gumbel L-moment equations and
  `alpha=0` Weibull positions, writing `return_period_discharge.csv` with Qn,
  Q100, valid-year count, status, and reason keyed by GRanD ID.
- `reservoir_storage.py` reads original GRSAD and ReGeom files in place and
  writes `storage_estimates.csv`, including method and fallback reason.
- `reservoir_parameters.py` joins by GRanD ID, applies eligibility and legacy
  Qf/storage fallback rules, resolves same-cell candidates by total capacity
  then flood capacity, and writes `dam_params.csv` plus `selection_report.csv`.
  Remaining exact ties are marked ambiguous; no drainage-area ordering is
  inferred.

Map-oriented wrappers are `map/tools/script_reservoir/s02-flow_statistics.sh`
through `s05-build_dam_params.sh`. Tutorial-local wrappers with corresponding
stages use the same Python implementations and keep outputs in the Tutorial's
ignored output directory. The generic final wrapper exposes its map-root output
path in its `User settings`; it was not run against the shared Mekong map.

The final header-first schema is registered in
[`variable_table/reservoir_parameters.csv`](../variable_table/reservoir_parameters.csv).
It contains stable GRanD ID/name, latitude/longitude, upstream area, one-based
IX/IY, flood/conservation/total storage, Qn, Qf, and construction year (`-99`
when unavailable). The Phase 3 file is a future Phase 4 named-reader contract;
the current Fortran reader still expects the legacy count-prefixed positional
format, and was not changed or run with this new file.

## Preserved estimator behavior and identified detail

The port uses the executable v4 scripts as its reference. Annual peaks use
`scipy.signal.argrelmax(order=56)` and fall back to the annual maximum only if
there is no strict local peak. Qn is the unweighted mean of annual means,
floored at `1e-10 m3/s`. Q100 uses the v4 L-moment constants and rejects missing,
constant, or nonpositive results. Qf begins at `0.3*Q100`, then applies the
`0.4*Q100` or `2*Qn` adjustment. The v4 manual describes the final branch as
110% of mean flow, while the executable v4 script uses `2*Qn`; this port follows
the script, and the discrepancy remains a scientific/documentation follow-up.

The GRSAD filter uses `3water_enh`, drops rows with any missing column, removes
each area value occurring more than 12 times, and uses the 75th percentile.
ReGeom scaling and the legacy row-wise interpolation behavior are retained. The
legacy loop can overwrite an interpolated storage when a subsequent repeated
area row is reached, using that row's previous storage without scaling. This
behavior was reproduced because it affects the reference output; it was not
recalibrated. Missing GRSAD/ReGeom estimates continue to use the established
37%-of-total-capacity fallback in final assembly.

## Controlled v4–v5 comparison

The preserved v4 scripts `p01`–`p04` were run against a temporary equivalent
fixture derived from the same NetCDF data. Temporary Binary flow arrays used a
one-cell-per-allocation layout for `p01`–`p03`; for `p04`, the allocation table
was supplied with the actual Mekong IX/IY values. Existing source GRSAD/ReGeom
files were accessed read-only. No permanent Binary conversion path was added.

| Quantity | Comparison result |
| --- | --- |
| Annual selected peaks | All 30 × 244 values matched exactly (max absolute difference 0 m³/s). |
| Qn | Maximum absolute difference: `5.35e-5 m³/s` versus v4 p01 and `8.17e-5 m³/s` in final p04 values. The legacy code reduces float32 daily arrays to float32 annual means before its long-term mean; the v5 path accumulates the sampled values in float64. |
| Q100 | 243 valid estimates compared; maximum absolute difference `0.00681 m³/s`, consistent with the legacy float32 annual-maximum intermediate and storage precision. One ID has constant annual maxima and is invalid in both workflows. |
| Flood storage | All 244 values matched the v4 p03 intermediate; maximum absolute difference `4.77e-12 million m³`. |
| Same-cell/final eligibility | The 234 selected GRanD IDs exactly match v4 p04 when supplied the actual IX/IY allocation values. |
| Qf | Maximum absolute difference `0.00254 m³/s`, from float32 legacy Qn/Q100 intermediate values. |

The Qn/Q100/Qf differences are small floating-point serialization/accumulation
differences; no formula or eligibility difference was introduced. The same-cell
selection output is not evidence that all possible exact ties are resolved: a
future tie after both capacity criteria is reported as ambiguous.

The manual's 1.1×Qn statement conflicts with the executable 2×Qn fallback.
Phase 3 follows the executable as required for compatibility, without deciding
which rule is scientifically intended. This discrepancy is tracked as
[KG-0049](../research/records/knowledge_gaps/KG-0049.md) for maintainer review.

## Full Mekong run and validation

Inputs were the 244-row `map/mekong_15min/GRanD_river.csv`, all 30 existing
annual NetCDF files for 1981–2010, and original GRSAD/ReGeom files under
`map/data/reservoir/`. The annual files contain 10,957 daily records per
reservoir in total, including leap years. All four Tutorial wrappers completed:

| Stage | Wall time |
| --- | ---: |
| s02 discharge statistics | 5.31 s |
| s03 Q100 | 0.41 s |
| s04 storage estimates | 1.09 s |
| s05 final assembly | 0.35 s |
| **Total** | **7.16 s** |

| Result | Count / check |
| --- | ---: |
| Allocated river reservoirs | 244 |
| Annual statistics | 244 reservoirs × 30 years; 10,957 records per reservoir |
| Valid Q100 estimates | 243 |
| Invalid Q100 | 1 (`constant_annual_maximum`, GRanD ID 5790) |
| GRSAD + ReGeom estimates | 114 |
| 37% fallback: ReGeom missing | 128 |
| 37% fallback: GRSAD missing | 2 (IDs 7191, 7254) |
| Selected final reservoirs | 234 |
| Same-cell lower-capacity exclusions | 9 |
| Other exclusions | 1, invalid Q100 |
| Remaining same-cell exact ties | 0 |

Checks confirmed that storage components sum to total capacity, all final Qf
values are at least Qn, no duplicate `(DamIX, DamIY)` cells remain, all required
final values are present, and all intermediate tables use unique stable GRanD
IDs. The five final products total approximately 195,603 bytes (about 191 KiB).
The 30-year estimate does not validate hydrological accuracy or establish the
statistical reliability of Q100. No reservoir-operation simulation was run.

Focused tests (`test_reservoir_parameter_estimation.py`), Shell syntax checks,
controlled v4 comparisons, and the full Mekong workflow passed. Existing
dependencies `netCDF4`, NumPy, pandas, and SciPy are already present in the
maintained Python profiles; requirements files were not changed.

## Documentation and research records

Updated the authoritative reservoir scheme design, development status, Tutorial
Design, shared reservoir-tools README, and variable-table index/schema. The
Phase 3 Survey Report and this Work Report document source behavior, data
contracts, comparisons, fallback details, limitations, and the header-first
interface boundary. Research record DT-0305 was opened before implementation;
Validation Record VR-0351 captures the full generation and controlled
comparison. DT-0305 and KG-0049 are linked through the research manager. The
source GRSAD/ReGeom datasets, existing map data,
naturalized model outputs, and external Package Additional Data store were not
modified. Generated Tutorial products remain ignored and are not included in
Git.

## Follow-up history

The findings above record the original DT-0305 compatibility implementation at
that time. Subsequent corrections, decisions, and regenerated parameter
products are recorded separately in the [Phase 3 follow-up Work Report](reservoir_operation_phase3_followup_work_report.md)
for DT-0306. That follow-up supersedes the then-open Qf question and corrects
the ReGeom repeated-area interpolation behavior; the original comparison and
its measurements remain unchanged as historical evidence.
