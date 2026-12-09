# Meteorological and Climate Data

Treat each product edition and delivery pathway as its own interface. Similar
variable names do not imply identical units, time semantics, grid geometry or
availability.

## Temporal interpretation

For forecast/reanalysis products, distinguish forecast reference time, forecast
step, valid time, interval start/end, and accumulation reset. Check whether a
value is instantaneous, a rate, an interval mean, or an accumulation. A daily
file grouping does not imply a daily mean. Use time bounds where supplied; do
not invent missing bounds, calendars, or reference times from filenames.

ERA5-Land short-forecast accumulations reset at 00 UTC. The CDS 00 UTC value
represents the preceding 24 hours; subdaily increments require cycle-aware
differencing against the appropriate previous accumulation. Confirm product
and delivery-path specifics in the [ERA5-Land documentation](https://confluence.ecmwf.int/pages/viewpage.action?pageId=414582130)
and [hourly time-series Product User Guide](https://confluence.ecmwf.int/pages/viewpage.action?navigatingVersions=true&pageId=536226853).
Do not transfer the ERA5-Land rule to ERA5 or another forecast product without
checking its own documentation.

For GRIB forecasts, preserve the distinction between reference time, step
range and valid time; see the [ecCodes GRIB guide](https://confluence.ecmwf.int/pages/viewpage.action?navigatingVersions=true&pageId=220430432).
CDS retrieval requires applicable account access, API credentials and terms
acceptance; a review must not inspect credentials or trigger a download unless
the task authorizes it. See [CDS API setup](https://cds.climate.copernicus.eu/en/how-to-api).

## Spatial and physical interpretation

Check longitude convention, latitude order, grid-cell centers versus edges,
regular versus Gaussian/reduced grids, seams and poles, CRS, masks and
regridding. Keep accumulated water depth distinct from rate, runoff distinct
from precipitation, and river discharge distinct from land-surface forcing.
Verify units and timestep conversion in the receiving model configuration.

ERA5-Land's CDS regular 0.1-degree grid and alternative native-grid access are
not interchangeable; identify the delivery path used. For ERA5, IFS, ensemble
forecasts, CMIP6, ISIMIP, NEX-GDDP-CMIP6 and GloFAS, verify variable definitions,
calendar, grid and intended role independently. A precipitation or atmospheric
product is not automatically a CaMa-Flood runoff input; GloFAS discharge is
typically a comparison product rather than runoff forcing.

## Evidence discipline

Use official documentation for the product version and delivery path; use the
actual local header and values to characterize the file at hand. Record missing
source data or unavailable decoding tools as untested. Do not infer a converter's
scientific correctness solely from successful file opening.
