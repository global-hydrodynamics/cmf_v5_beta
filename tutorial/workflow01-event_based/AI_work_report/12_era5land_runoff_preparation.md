# Step 12 ERA5-Land Runoff Preparation — AI Work Report

## Work summary

The original Step 12 setup registered the researcher-prepared runoff data and
its 20-day inspection. On 2026-11-24, the local dataset was reinspected after
the researcher extended it through July 31. The 31 raw and 31 converted files
were not downloaded or converted again during this follow-up. Step 12 metadata,
the local registry, and Step 12 documentation now describe the extended
coverage.

## Inputs and retained evidence

- Product Shell: `inp/download_ERA5-Land/tutorial11-Rhine_2021Jul.sh`
- Shared stages: `s01-download.sh`, `s02-convert_CMF_nc.sh`
- Local dataset: `inp/tutorial11-ERA5land-Rhine2021Jul/`
- Step 2 period/domain context and Step 11 Rhine regional map
- ERA5-Land workflow README, Tutorial rules and KG-0019

The Product Shell is configured for dataset `tutorial11-ERA5land-Rhine2021Jul`,
July 1–31, 2021, requested bounds 2.5–13.5°E and 44.5–53.5°N, hourly TSTEP,
daily download/output grouping, NetCDF and NCPUS=2. The bounds intentionally
extend 0.5° beyond the Step 11 map.

## Registry and Metadata

Created `tutorial/tutorial11-event_evaluation/runoff_dataset.csv` using the
same header/schema as `inp/runoff_datasets.csv`. Its one event-specific row
records the dataset path/pattern, observed NetCDF variable and grid, period,
units, `DROFUNIT`, source and data scope, verification state, and Input Matrix
relationship. It is the specification Registry for Steps 13 and 14. The shared
input Registry was not changed.

Reworked `metadata/12_era5land_runoff.json` as the Step 12 execution record.
It links to the Tutorial Registry and records selected request settings,
processing provenance, file/log counts and checks, the present-but-unvalidated
Step 11 matrix pair, period context, KG-0019, and the Step 13 handoff. Detailed
dataset specification is not repeated as a second Registry.

## Existing dataset checks

Reinspected the local files: 31 original and 31 converted files cover every
date July 1–31. All converted files have 24 hourly timestamps; their combined
744 labels are contiguous. The converted NetCDF files share the previously
recorded 0.1° grid centers: longitude
2.5–13.5°E and latitude 53.5–44.5°N. The converted field is float32
`runoff(time,lat,lon)` in mm per timestep with fill `1e20`, shape
(24,91,111). Retained per-day download and conversion logs cover July 1–20
only; per-day logs for July 21–31 were not present. These are structural
checks, not independent value-by-value conversion validation.

Step 12 does not verify the regional Input Matrix. Although
`map/Rhine_15min/inpmat_ERA5land_global.bin` and its `diminfo` exist, their
correctness for this downloaded runoff and map was assigned to Step 13. Step
13 generated and structurally checked the regional
`ERA5land_Rhine2021Jul` matrix. The July extension retains the same 111 × 91
grid, so the spatial matrix was not regenerated. Step 14's log confirms this
matrix was read for the extended run; see the Step 13 Work Report and metadata.

## Files changed

- Added `runoff_dataset.csv`.
- Updated `p12-era5land_runoff_preparation.md` to define Registry use and the
  Step 13/14 boundaries.
- Updated `metadata/12_era5land_runoff.json` to link to, rather than duplicate,
  the Registry specification.
- Updated the Step 12 Survey Report and `README.md`.
- Updated the Step 11 handoff references and development history as needed.

No generated NetCDF, raw source, or log was changed by this follow-up. The
Product Shell period/target and Tutorial-local records were aligned to the
existing local data. The Tutorial-local runoff data remain ignored.

## Step 13/14 handoff and limitations

Step 13 read the dataset row and generated/checked the regional Input Matrix;
its spatial grid remains unchanged. Step 14 ran 2021-07-01 00:00 through
2021-08-01 00:00 exclusive, consuming all 31 daily files with the standard
Rhine `nextxy.nc` map. The run completed 744 steps and wrote its Restart at
the exclusive end. The earlier noedge output is no longer present in the
reused `experiment/Rhine2021/` directory. Step 15 and Step 22 were regenerated
from the extended outputs. Do not infer simulation conditions from the
acquisition interval.
At the time of the original Step 12 report, KG-0019 was unresolved and this
Step had not run the model. The later corrected-converter regeneration is
recorded in the dated follow-up below. The separate Step 14 simulation and Step
22 exploratory comparison remain in their own reports; neither was repeated
with the regenerated forcing.


## Subsequent data-regeneration follow-up — 2026-12-03

The affected Rhine hourly forcing was regenerated after the cycle-aware converter correction (DT-0257). The 31 existing July raw files were reused unchanged; only 2021-06-30 was downloaded to supply the predecessor required for the July 1 00 UTC interval. The corrected Product Shell generated 31 daily NetCDF outputs (744 hourly labels) from 32 raw daily files.

Cellwise output values match the corresponding ERA5-Land accumulated-runoff interval differences converted from metres to millimetres. Thirty complete cycles were checked against their 24-hour accumulations. Coordinates, masks, timestamps, dimensions, units, float32 dtype, fill value and compression passed. Maximum arithmetic residual from float32 source values was 4.77e-7 mm. Compared with the previous products, 00 UTC changed at 291,865/291,958 valid cells (maximum 70.49 mm), and 01 UTC at 241 cells (maximum 5.9067 mm). Four tiny negative float32 increments (~−1.49e-5 mm) were retained without clipping.

The Tutorial-local raw data, regenerated outputs and logs remain ignored by Git and are not redistributed. Step 14 and downstream results were not rerun; retained simulation products still use the earlier forcing. See [DT-0259](../../../research/records/DT-0259.md), [VR-0307](../../../research/records/validation_runs/VR-0307.md), and [Step 12 metadata](../metadata/12_era5land_runoff.json).

## Temporal-attribution correction — 2026-12-10

### Changes and execution

Implemented the maintainer-approved interval-start convention. The converter
still computes ERA5-Land accumulation differences at original source valid
times, then assigns `t_valid - TSTEP` to the output coordinate. Product date
settings select inclusive interval-start dates; the physical period ends at
00 UTC on the following day. Download planning now includes that final source
boundary, without requesting the preceding day for ordinary day-aligned
periods. CF `time_bounds` and `runoff:cell_methods = "time: sum"` are written.
Accumulation arithmetic, units, grid, grouping and model core were not changed.

Regenerated the tracked products with:

- `PYTHON_CMD="$PWD/.venv/bin/python" bash inp/download_ERA5-Land/sample-global_2day.sh --overwrite`
- `PATH="$PWD/.venv/bin:$PATH" bash inp/download_ERA5-Land/sample-japan_hourly.sh --overwrite`
- `PATH="$PWD/.venv/bin:$PATH" bash tutorial/tutorial11-event_evaluation/run_script/s12-prepare_runoff.sh --overwrite`

The global sample used Jan 2 and Jan 3 00 UTC source records for Jan 1–2
intervals. Japan used source dates Sep 1–11, generating 10 daily files / 240
hourly intervals. Rhine reused 31 July originals and downloaded Aug 1 00 UTC
as the closing boundary, generating 31 daily files / 744 hourly intervals.
Rhine raw/converted event data remain ignored; the tracked Japan and global
NetCDF products were replaced in place.

### Validation and limits

The focused suite passed: `PYTHONDONTWRITEBYTECODE=1 .venv/bin/python -B -m
unittest inp.download_ERA5-Land.tests.test_era5land_tools
inp.download_ERA5-Land.tests.test_workflow` (19 tests). The 31-file Rhine
output matched source differences exactly; all 744 bounds and structural
metadata passed. Thirty complete daily cycles agreed with their next-midnight
source accumulations within 1.15e-5 mm. Japan's 240 records matched source
differences exactly and ten full cycles were checked. The global output's two
records matched source 24-hour amounts. In each case output labels and bounds
represent interval starts and ends; no clipping or interpolation was applied.

The existing CF reader was exercised with temporary synthetic, distinguishable
Daily and Hourly forcing on the available Mekong map/Input Matrix. Both short
model runs completed, with record selection and time-varying runoff output in
the expected order. This is a reader/model timing check, not an ERA5-Land
hydrological validation. The Rhine map and regional Input Matrix are absent in
this checkout, so the real Rhine field was not fed to the model. Step 14 and
downstream analyses were not rerun and still refer to the prior forcing
attribution. The temporary model fixtures were kept outside the repository.

## Files updated in this follow-up

- `inp/download_ERA5-Land/` converter, planner, workflow, documentation, and
  focused tests.
- The global and Japan product READMEs and tracked NetCDF samples.
- Shared and Tutorial 11 runoff registries.
- Tutorial 11 Step 12 Prompt, top-level README, Survey Report, Work Report,
  metadata, and development log.
- `research/records/DT-0278.md`, `research/records/validation_runs/VR-0325.md`,
  KG-0019, and the research indexes.
