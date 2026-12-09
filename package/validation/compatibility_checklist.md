# CaMa-Flood External Compatibility Review Checklist

This checklist identifies representative interfaces and questions. It is not
an inventory of all files and is not a mandatory gate for ordinary changes.
Use only relevant entries; sample files by product/workflow and record exactly
what was exercised. Paths below are relative to the named logical root.

## Logical roots

| Root | Meaning |
| --- | --- |
| `REPO` | CaMa-Flood v5 Git repository |
| `ADDITIONAL_DATA` | Maintainer-managed Package Additional Data store; separate from the Git checkout |
| `PACKAGE` | Assembled distribution package, separate from both repository and Additional Data |
| `EXPERIMENT` | Existing model experiment outputs and Restart products |
| `EXTERNAL_DATA` | Original meteorological, climate or other external source products |

Confirm which roots are available in the current environment. Do not infer that
a data path exists from a catalog entry, package selection, or previous copy.

## CaMa-Flood tools and repository products

| Root / relative directory | Representative interface | Questions to check |
| --- | --- | --- |
| `REPO: map/mekong_15min/` | Base map rasters, `nextxy`, basin, bifurcation, MPI products | Grid coordinates/order, data type, missing codes, map format, connectivity and map/input-matrix match |
| `REPO: map/mekong_15min/COG/1min/` | High-resolution COG rasters | CRS, bounds, pixel size/alignment, NoData, dtype and COG/raster-reader support |
| `REPO: inp/repo-mek_1deg/` | Annual daily NetCDF runoff | CF time/bounds/calendar, `mm day-1`, N-to-S grid and matching matrix; distinguish value-preservation evidence from model use |
| `REPO: inp/repo-mek_1deg_bin/` | Short monthly Binary runoff fixture | Endianness, dtype, record layout, row/column ordering, time partition and legacy map-specific CTL/matrix |
| `REPO: inp/repo-ERA5land-jpn_hourly/` | Converted hourly ERA5-Land runoff | Timestep amounts, valid-time labels, forecast-cycle differences, prior interval coverage, axes and `DROFUNIT`; Matrix/model integration status |
| `REPO: inp/repo-ERA5land-glb_2day/` | Converted 24-hour ERA5-Land sample | Daily amount versus instantaneous value, 00 UTC label, bounds/coverage, grid conventions and model time attribution |
| `REPO: inp/download_ERA5-Land/` | CDS download/conversion workflows | Retrieval dates, cycle-aware differencing, interval boundaries, output units/grouping, source attribution and current CDS terms |
| `REPO: tutorial/ext01_inflow_scheme/inflow/` | Inflow point table, padded CSV, self-contained NetCDF | Stable IDs, CSV field whitespace, interval-start semantics, bounds, units, calendar and CSV/NetCDF reader compatibility |
| `REPO: variable_table/` | Map/output/Restart metadata tables | Variable names, types, dimensions, units, missing values and interface consistency |
| `REPO: visualization/output_analysis/out_sample/` | Model-output analysis samples | Coordinate/time decoding and downstream analysis assumptions; not a substitute for model-reader validation |
| `REPO: tools/downscale_flddph/` | Downscaled depth/duration products | Output CRS/grid, period semantics, class/mask meaning and source-to-output traceability |
| `EXPERIMENT: tutorial/ext01_inflow_scheme/out/` | CTRL/MASK/INFLOW output and Restart NetCDF | Time axes, required variables/dimensions, experiment provenance and Restart workflow; avoid broad reruns for a file-interface question |
| `ADDITIONAL_DATA: map/glb_15min/` | Separate global map and high-resolution products | Availability, NetCDF/raster interoperability, provenance and any root-specific path rules |
| `ADDITIONAL_DATA: map/TE-Japan_01min/` | Separate Japan map/high-resolution products | Coordinate system, map grid, native high-resolution data and provenance |
| `ADDITIONAL_DATA: map/mekong_15min/` | Unregistered backup map | Treat as backup; do not infer package registration or synchronize it with Git-tracked map |
| `ADDITIONAL_DATA: inp/ELSE_GPCC/` | Global annual runoff | Source/provenance, units, period/grid, input matrix, redistribution terms and attribution |
| `PACKAGE: <selected package-relative path>` | Assembled representative product | Verify only if package exists; catalog inclusion is not proof of successful use, provenance or license compliance |
| `EXTERNAL_DATA: <product-relative source path>` | Original ERA5-Land, ERA5/IFS GRIB, CMIP6, ISIMIP or other data, if provided | Edition, provenance/terms, raw time/grid semantics, forecast cycle and transformation chain |

`ADDITIONAL_DATA` entries have previous representative evidence for the 2026-12-09
coordinate-metadata operation; see [VR-0323](../../research/records/validation_runs/VR-0323.md).
That evidence proves preservation for that operation, not general scientific
validity, package readiness, or continued availability.

## External products and intended role

| Product family | Intended compatibility question | Distinguish from |
| --- | --- | --- |
| ERA5-Land hourly/daily | Forecast cycle, accumulated runoff, interval amount, valid time, grid and conversion workflow | ERA5 or another product's accumulation rules |
| ERA5 | Product-specific variables, forecast/analysis fields, units and conversion path | ERA5-Land, despite similar names |
| ECMWF IFS forecasts | Reference time, lead/step range, valid time, runoff variable, forecast cycles and GRIB decoding | Direct instantaneous/time-series input |
| ECMWF ensemble | Member, cycle, step and file organization in addition to variable/grid/time semantics | Deterministic forecast product |
| ECMWF GRIB products | Message keys, grid, bitmap, accumulation interval, parameter identity and decoder support | NetCDF reader compatibility |
| CMIP6 / ISIMIP | Variable identity, runoff units, calendar, grid, scenario/member and temporal aggregation | Directly interchangeable forcing products |
| NEX-GDDP-CMIP6 | Workflow that produces/uses hydrological runoff, where applicable | Direct CaMa-Flood runoff without an established transformation |
| ELSE_GPCC | Daily runoff units/grid, file periods and input-matrix correspondence | Precipitation and other GPCC products |
| GloFAS | Discharge variable, location/grid and temporal meaning for evaluation | Land runoff forcing |

Do not mark a product DIRECT solely because its container opens. Use the generic
Skill's DIRECT, CONFIGURED, CONVERTED, CUSTOM, UNSUPPORTED and UNKNOWN modes only
when useful, and support each mode with actual interface evidence.

## Review record fields

For each relevant sample, record root and relative path, product/version,
interface or scientific contract, named tool and version, exact read-only
operation, observed result/warning, status, interpretation, and validation
limits. Note whether evidence is current execution, source/document inspection,
or a reused prior validation. Do not change data or create broad test suites in
the name of completing this checklist.
