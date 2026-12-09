# ERA5-Land Hourly Runoff Preparation — Survey Report

## Summary

ERA5-Land hourly runoff was selected by the researcher as input for a future
CaMa-Flood event simulation. The hourly product supplies time-varying runoff
around the July 2021 flood. This report covers data preparation only; it does
not report a simulation or model evaluation.

The acquisition dates are **2021-07-01 through 2021-07-31**. The original
July 1–20 interval was extended through July 31 to cover the full simulation.
These periods have separate roles: the core event context is July 13–15; the
July 10–25 window remains the initial analysis candidate; July 1–31 is the
runoff acquisition period. Step 14 used 2021-07-01 00:00 through
2021-08-01 00:00 exclusive. A July 1 start does not prove sufficient spin-up.

The Step 11 Rhine map is 3–13°E, 45–53°N. The requested CDS bounds are
2.5–13.5°E, 44.5–53.5°N, intentionally 0.5° wider on each edge to avoid input
grid correspondence problems at the map boundary. Inspection found actual
coordinate centers at 2.5–13.5°E and 53.5–44.5°N, spaced by 0.1°; derived
outer cell edges are 2.45–13.55°E, 44.45–53.55°N. Requested bounds, centers,
and cell edges are distinct.

## Existing data and registered product

The local data directory contains 31 original daily files and 31 converted
daily files for every date July 1–31. Retained per-day download and conversion
logs cover July 1–20 only; the added July 21–31 files were present locally but
their per-day logs were not present during this inspection. The extension was
not downloaded or converted again for this update.

Each converted file has 24 hourly records with dimensions
`runoff(time,lat,lon) = (24,91,111)`. The sequence spans 744 hourly labels from
2021-07-01 00:00 through 2021-07-31 23:00 UTC, with no duplicate or missing
labels. The field is float32 `runoff` in mm per input timestep, with fill and
missing values `1e20`. The raw ERA5-Land field is `ro` in metres. Daily file
grouping does not average the hourly data. The dataset specification, file pattern, grid, units, conversion factor and
provenance are registered in [Tutorial 11 runoff_dataset.csv](../runoff_dataset.csv).

## Model input and Step 13 responsibility

The Step 11 map has an `ERA5land_global` Input Matrix and `diminfo` pair. Their
presence was only a candidate handoff at Step 12; Step 12 did not establish
that the global mapping was correct for this regional runoff subset. **Step 13
owns Input Matrix preparation and validation.** Step 13 compared the registered
NetCDF grid to the regional map and created the dedicated
`ERA5land_Rhine2021Jul` pair because the global matrix uses a different input
shape. The July extension retains the same 111 × 91 spatial grid; the matrix
was not regenerated. Step 14 used that matrix in the 744-hour run. See the [Step 13 Survey
Report](13_runoff_input_matrix.md).

The Tutorial-local Registry uses the shared runoff registry's column schema
and is authoritative for this event dataset. It is not synchronized to
`inp/runoff_datasets.csv`; raw/converted event data remain local and ignored.
The separate `metadata/12_era5land_runoff.json` records selected settings,
processing state, checks and handoff and points to the Registry rather than
duplicating the full dataset specification.

## Scientific limitations and next steps

At the time of the initial Step 12 review, KG-0019 remained open: the converter
had not yet been corrected for forecast-cycle boundaries, and no source-value
validation was available. The later correction and regeneration of the Japan
and Rhine hourly products are recorded in the dated follow-up below. They
resolve the identified converter/product issue, while model ingestion and
hydrological impacts remain untested.

The Step 14 log confirms that the July 31 runoff file was read and 744 steps
completed at 2021-08-01 00:00. This is an operational coverage check, not
validation of forcing time attribution. The model was not rerun for this Step
12 record update, and no flood-skill evaluation was performed.

See the [Step 12 Prompt](../p12-era5land_runoff_preparation.md),
[Step 12 Metadata](../metadata/12_era5land_runoff.json), and the
[event process](../00_event_evaluation_process.md).


## Subsequent data-regeneration follow-up — 2026-12-03

The affected Rhine hourly forcing was regenerated after the cycle-aware converter correction (DT-0257). The 31 existing July raw files were reused unchanged; only 2021-06-30 was downloaded to supply the predecessor required for the July 1 00 UTC interval. The corrected Product Shell generated 31 daily NetCDF outputs (744 hourly labels) from 32 raw daily files.

Cellwise output values match the corresponding ERA5-Land accumulated-runoff interval differences converted from metres to millimetres. Thirty complete cycles were checked against their 24-hour accumulations. Coordinates, masks, timestamps, dimensions, units, float32 dtype, fill value and compression passed. Maximum arithmetic residual from float32 source values was 4.77e-7 mm. Compared with the previous products, 00 UTC changed at 291,865/291,958 valid cells (maximum 70.49 mm), and 01 UTC at 241 cells (maximum 5.9067 mm). Four tiny negative float32 increments (~−1.49e-5 mm) were retained without clipping.

The Tutorial-local raw data, regenerated outputs and logs remain ignored by Git and are not redistributed. Step 14 and downstream results were not rerun; retained simulation products still use the earlier forcing. See [DT-0259](../../../research/records/DT-0259.md), [VR-0307](../../../research/records/validation_runs/VR-0307.md), and [Step 12 metadata](../metadata/12_era5land_runoff.json).

## Temporal-attribution correction — 2026-12-10

The maintainer-approved convention now labels converted CaMa-Flood forcing
with each runoff interval's **start** time. Original ERA5-Land valid times
remain unchanged in the source; source accumulations are differenced first,
then the output label is shifted backward by one input timestep. Inclusive
`START_DATE`/`END_DATE` refer to interval-start dates, and the output covers
`[START_DATE 00:00, (END_DATE + 1 day) 00:00)`. A source record at that final
boundary closes the last interval. Each output includes CF `time_bounds` and
`runoff:cell_methods = "time: sum"`. See [DT-0278](../../../research/records/DT-0278.md)
and [VR-0325](../../../research/records/validation_runs/VR-0325.md).

The global two-day product was regenerated from the two required source
valid times and has two 24-hour intervals labelled Jan 1 and Jan 2, 2000.
Japan was regenerated from 11 source dates (Sep 1–11) into 10 files and 240
hourly intervals; all output values matched source interval differences and
ten complete daily cycles matched the 24-hour source accumulations. The local
Rhine product was regenerated from 32 source dates (July 1–Aug 1) into 31
files and 744 hourly intervals. Values matched source differences exactly;
daily sums differed from the next-midnight source accumulation by at most
1.15e-5 mm, consistent with Float32 arithmetic. All interval bounds,
coordinates, masks and encoding checks passed. Focused automated tests passed
(19 tests), and the current model reader completed short synthetic Daily and
Hourly input checks.

The local Rhine Step 11 map and Step 13 Input Matrix are absent from this
checkout, so no model run used the real Rhine forcing. Step 14 and downstream
results were not rerun; their retained output still reflects the earlier
interval-end attribution. This report does not claim event-simulation
validation.
