# External Tool and Scientific Data Compatibility

This is an optional review aid for data-interface changes, external-tool
questions, and package preparation. It is not a new mandatory test gate and
does not certify scientific validity or release readiness. Use the generic
[`earth-science-interoperability` Skill](../.agents/skills/earth-science-interoperability/SKILL.md)
and the [CaMa-Flood review checklist](../package/validation/compatibility_checklist.md)
when a focused review is requested or materially useful.

## Keep compatibility questions distinct

- **Tool interoperability:** can a named tool open and represent a specific
  file using a stated operation?
- **Data-product interoperability:** do the actual variables, dimensions,
  coordinates, units, time meaning, masks and missing values match the
  receiving workflow?
- **Scientific-data standards:** are metadata and semantics described
  consistently with the applicable standard, such as CF conventions?

Successful file opening only answers part of the first question. It does not
prove correct physical interpretation, data provenance, model ingestion, or
scientific validity.

## CaMa-Flood data boundaries

| Boundary | Maintained interface | Review emphasis |
| --- | --- | --- |
| Map | Map-specific NetCDF/Binary layout and `variable_table/map_variables.csv`; regular geographic coordinates for NetCDF map products | Axis order, grid center/edge, cell alignment, NoData, variable identity, map resolution and matching input matrix |
| Runoff | `inp/runoff_datasets.csv`, map-specific Input Matrix and model runoff settings | Physical quantity and units, timestep amount versus rate, record interval, calendar/time labels, latitude order, longitude range and spatial mapping |
| Inflow | [`inflow/README.md`](../inflow/README.md) and confirmed scheme design | Point IDs, index origin, interval-start timestamps, fixed-interval mean Q, units, CSV whitespace, NetCDF bounds and reader support |
| Model Output / Restart | Current model NetCDF writers and `docs/netcdf_output_conventions.md` | CF time and calendar, output-interval meaning, coordinate recognition, variable metadata, Restart-specific dimensions and model restart compatibility |
| High-resolution / COG | Map-local products, `location.csv`, GDAL/Rasterio raster interfaces | CRS, transform, extent, resolution, pixel-center/edge alignment, NoData, compression and layer meaning |
| External products | Product-specific documentation and conversion workflow | Edition, source terms, variable semantics, forecasts/accumulations, calendars, grids and explicit conversion provenance |

Raw precipitation or atmospheric fields are not automatically runoff inputs.
Runoff is the land-surface forcing expected by the runoff interface; river
discharge products such as GloFAS ordinarily serve comparison/evaluation
purposes unless a separately defined workflow says otherwise.

## Environment and dependency boundary

Compatibility-review tools are not part of the model's required environment by
default. Do not add review-only packages to repository `requirements.txt` or
standard setup scripts, install tools system-wide, or upgrade an existing
environment solely to complete a review. Use available read-only tools and
representative evidence; mark unavailable checks UNTESTED. Keep CDS credentials
and restricted data outside records.

## Result labels

Use PASS, FAIL, PARTIAL, UNTESTED, or N/A for a specific operation, not as a
general product certification. Distinguish an **observed compatibility issue**
from a **potential concern** supported by specification or source inspection,
and from a **tool/environment limitation**. Suggested priority in review reports
is advisory, not automatic release blocking.

See the dated [initial interoperability review](../research/reports/earth_science_interoperability_review_20261210.md)
for a bounded v5 example and evidence limits. Its results describe the
reviewed branch and representative local files only.
