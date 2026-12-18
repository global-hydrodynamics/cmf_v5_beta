# Reservoir Operation Scheme — Phase 3 Follow-up Work Report

**Task:** DT-0306
**Branch:** `feature/package-builder`
**Date:** 2026-12-18
**Status:** Focused Phase 3 corrections complete; Phase 4 not started.

## Summary

This follow-up resolves the historical Qf documentation discrepancy, corrects
ReGeom interpolation/scaling for repeated area coordinates, and adds the
maintainer-approved `area_Input` same-cell tie-break. Only the two affected
Tutorial stages were rerun using the existing 1981–2010 discharge statistics
and Q100 estimates. The naturalized simulation, source GRSAD/ReGeom/GRanD data,
and final `dam_params.csv` schema were not changed.

## Implemented corrections

### Qf fallback history

The v4 executable's final fallback remains `Qf = 2*Qn`. Inspection of v4 PR
[#105](https://github.com/global-hydrodynamics/CaMa-Flood_v4/pull/105), merged
2026-10-07 as `e718f338cb1c9058501fafd3e24ba8965a436704`, confirmed that it
replaced `1.1*Qn` to avoid a possible inversion against the scheme's effective
normal-flow threshold. The code comment and maintained design now record this
history. The PR explains the motivation; it is not treated as proof of
operation-scheme validity for every parameter combination. KG-0049 is resolved
as a historical documentation discrepancy.

### ReGeom interpolation and scaling

The estimator now retains the existing GRSAD filtering and percentile
calculation and separates the remaining stages:

1. Scale the original observed 75th-percentile area by the ratio of maximum
   ReGeom area to maximum filtered GRSAD area.
2. Interpolate ReGeom storage once at that scaled area.
3. Scale the interpolated storage once by GRanD total storage divided by the
   original ReGeom maximum storage.
4. Set flood-control storage to GRanD total capacity minus conservation
   storage.

Repeated ReGeom area rows are retained in their original order, with their
original depth and storage values. The in-memory area coordinate is adjusted
only within duplicate groups. Its span is `1e-6` times the smaller of the
documented 0.01 km² source precision and the neighboring distinct-area gap.
Positions follow cumulative storage increments, blended with a 1% deterministic
row-order component so equal-storage rows still become strictly increasing.
Lower-bound groups keep their first area; upper-bound groups keep their last;
the adjusted range does not cross adjacent distinct values. No source files are
modified, no storage values are averaged or dropped, and no extrapolation is
performed. Invalid, nonmonotone, insufficient, or out-of-range curves produce
an explicit fallback sentinel, which s05 maps to the existing 37% capacity
fallback.

The storage diagnostic table now distinguishes unscaled
`ObservedArea75_km2` from `ScaledArea75_km2` and includes
`RepeatedAreaRegularized`. Missing area diagnostics are blank. Existing
`Method`, `FallbackReason`, flood-storage sentinel, and total-capacity
conventions are retained. The final `dam_params.csv` fields are unchanged.

### Same-cell selection

After total storage and flood-control storage, tied same-cell candidates are
compared by valid positive `area_Input`. Missing/invalid area on any remaining
candidate leaves the tie ambiguous; equal values also remain ambiguous. No
choice depends on row order or GRanD ID. The report includes `AreaInput_km2`
and an explicit selection/exclusion reason. `area_CaMa` remains the source for
final `UpArea_km2`. Input drainage area is the maintainer-approved practical
proxy for downstream position within a cell, not proof of connectivity across
tributaries.

## Actual Mekong input inspection and numerical sensitivity

The current 244-row Mekong allocation table contains valid positive
`area_Input` for all 244 rows. Of the 244 ReGeom source filenames checked, 114
curves were present. All 114 had finite, nonnegative, nondecreasing area and
storage values. Repeated area values occur in 87 curves (8,657 repeated rows);
the source area precision is 0.01 km². For example, GRanD ID 5286 has 1,236
curve rows, including 1,016 repeated-area rows. Its duplicate groups preserve
varying storage as supplied.

Across all 114 curves with estimates, varying the perturbation fraction from
`1e-4` through `1e-8` changed the actual target-derived flood-storage estimate
by at most `0.000019 MCM`. No scaled GRSAD 75th-percentile target exactly
coincided with a repeated source area. For an exact repeated-area target, the
regularization anchors the first row except at the upper curve boundary, where
it anchors the last row. Repeated source rows still encode a physically
non-unique area–storage relationship; the spread between storage rows at a
single source area is not an uncertainty interval, and the chosen numerical
ordering does not supply additional observations. As an illustration of that
ambiguity, the largest repeated-group storage span in the sample, scaled by
GRanD capacity, is about 118 MCM for ID 5692. This span is not interpreted as a
current estimate or error bar.

## Before/after Mekong results

Original products were copied to a temporary directory before the rerun. Only
`s04-storage_estimates.sh` and `s05-build_dam_params.sh` were executed; the
1981–2010 annual statistics and return-period estimates were reused. The
regenerated products are in the ignored
`tutorial/ext03-reservoir_operation/out/reservoir_parameters/` directory.

| Measure | Before (DT-0305) | After (DT-0306) |
| --- | ---: | ---: |
| Allocation rows / storage rows | 244 / 244 | 244 / 244 |
| ReGeom estimates | 114 | 114 |
| Existing 37% fallback records | 130 | 130 |
| Fallback reason counts | 128 missing ReGeom; 2 missing GRSAD | unchanged |
| Selected final parameters | 234 | 234 |
| Selected GRanD IDs | — | unchanged from baseline |
| Qf values for common selected IDs | — | unchanged from baseline |

Among the 114 estimates, 55 changed by more than `1e-9 MCM`: 38 increased and
17 decreased; 59 were unchanged within that tolerance. Across all 114, the
median absolute change is effectively zero, the 95th percentile is about
`526.7 MCM`, and the largest absolute change is `5,600.56 MCM` (ID 5174). The
largest decrease is `25.97 MCM` (ID 5114). For the largest change, ID 5174's
old flood-storage value was 585 MCM and the corrected estimate is about
6,185.56 MCM, out of a GRanD total of 13,600 MCM. Other large increases include
ID 5692 (`+3,475.07 MCM`) and ID 5782 (`+914.27 MCM`). These differences arise
from the old duplicate-area branch returning a ReGeom storage row without the
GRanD scale factor; interpolation could also be overwritten as the loop
continued. The corrected split always interpolates once and applies the
capacity scale once. The magnitudes warrant scientific review of the source
curve interpretation before reservoir-operation experiments; values were not
manually constrained to reproduce the prior outputs.

The 9 same-cell exclusions remain lower-total-storage candidates; the current
Mekong selection was already resolved by the first criterion, so the
`area_Input` tie-break changed no selected ID. Its behavior is independently
covered by controlled cases.

## Validation evidence

- `./.venv/bin/python -m unittest map.tools.tests.test_reservoir_parameter_estimation -v` — 5 tests passed. Focused cases cover ordinary interpolation, strictly increasing duplicate groups (including lower and upper boundaries), storage/value preservation, capacity scaling once, invalid curves/ranges, selection priority, missing input area, and row-order independence.
- Tutorial `s04-storage_estimates.sh` and `s05-build_dam_params.sh` both completed using existing source files and estimates. The `.venv` Python was selected by putting its `bin/` first in `PATH`; the default Homebrew Python lacked pandas.
- 244 storage records were produced; 114 used GRSAD/ReGeom and 130 used the existing fallback. All 234 final parameter rows have finite required values, valid nonnegative storage components summing to total capacity, Qf ≥ Qn, and unique `(DamIX, DamIY)` assignments.
- Final `dam_params.csv` retains the same 13-field header-first contract. Common selected Qf values match the pre-follow-up file exactly.
- No model simulation, operation run, source-data edit, external Package Additional Data operation, or Phase 4 work was performed.

## Remaining scientific limits

The repeated-area regularization is a small numerical convention for a
non-unique source relationship, not a physical geometry model. The substantial
changes for some reservoirs expose reliance on the previous unscaled branch;
the corrected arithmetic is now internally consistent with the approved
area/storage scaling procedure, but the hydrological interpretation and
appropriateness of these flood-storage estimates still require researcher
review. The local GRSAD edition provenance caveat and the statistical
limitations of extrapolating a 30-year record to Q100 remain. Phase 4 has not
started, and the current Fortran model reader does not consume the Phase 3
header-first CSV.

## Records

- [DT-0306](../research/records/DT-0306.md)
- [ADR-0020](../research/records/decisions/ADR-0020-reservoir-phase-3-follow-up-scientific-and-numerical-corrections.md)
- [VR-0352](../research/records/validation_runs/VR-0352.md)
- [KG-0049](../research/records/knowledge_gaps/KG-0049.md)
