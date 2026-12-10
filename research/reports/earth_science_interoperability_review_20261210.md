# Earth-Science Interoperability Review — CaMa-Flood v5

**Review date:** 2026-12-10  
**Repository revision:** `95b9d522f9ddc9b05498220717dc15893fda7c4e`  
**Branch:** `feature/package-builder`  
**Validation record:** [VR-0324](../records/validation_runs/VR-0324.md)

## 1. Executive summary

This bounded first review exercised representative CaMa-Flood NetCDF map,
runoff, inflow, output and Restart files, a high-resolution COG, and a padded
Inflow CSV using tools already present in the environment. `ncdump`, xarray,
netCDF4, Rasterio and GrADS opened the selected files. The main observed
interoperability friction is that the intentionally padded Inflow CSV header
retains trailing spaces in generic pandas column names; users need to strip
header whitespace before selecting columns by their clean names.

The local system `gdalinfo` executable could not start because its GDAL library
could not load a required HDF5 library, although Rasterio successfully read the
representative COG. GrADS opened the ERA5-Land hourly file but printed a warning
for an unsupported NetCDF attribute type; a subsequent shaded display of its
first hourly field succeeded. Neither warning is evidence of corrupt
CaMa-Flood data. ERA5-Land 24-hour time attribution remains an important
interpretation point already tracked in KG-0019. No new model defect or
scientific data failure was established. This is a representative review, not
a comprehensive tool matrix, model-reader certification, scientific validation,
or release review.

## 2. Review scope and environment

The review used the repository at the revision above and representative files
under `map/mekong_15min/`, `inp/repo-mek_1deg/`,
`inp/repo-ERA5land-jpn_hourly/`, `inp/repo-ERA5land-glb_2day/`,
`tutorial/ext01_inflow_scheme/`, `visualization/output_analysis/out_sample/`,
and `tools/downscale_flddph/`. The Package Additional Data results were reused
from the recent, directly relevant [VR-0323](../records/validation_runs/VR-0323.md);
no external store or dataset was changed in this review.

Available and exercised: `ncdump`, netCDF4, xarray, cftime, pandas, Rasterio,
GrADS 2.2.1.oga.1. Rasterio reported version 1.5.1. The repository environment
reported netCDF4 1.7.5.1.post1, xarray 2026.12.0, cftime 1.6.6.1 and pandas
3.1.2. `ncdump` was supplied by NetCDF tools. `gdalinfo` was present but
unusable at runtime because its shared-library dependency was missing.

CDO, NCO, QGIS, ncview, Panoply, NCL, Metview, ecCodes command-line tools,
cfgrib, eccodes Python bindings, Iris, xclim, R, MATLAB and Cartopy were not
available. GRIB decoding and those applications are UNTESTED. No credentials
were inspected, CDS requests or large downloads were made, packages installed,
data rewritten, model compiled, or simulation run.

## 3. Confirmed compatibility issues

### Padded Inflow CSV headers and generic pandas selection

- **Affected interface:** `tutorial/ext01_inflow_scheme/inflow/vientiane_ubon/inflow.csv`
- **Expected:** CSV parsers can parse the comma-delimited table; a consumer
  selecting the `time`, `Q1` or `Q2` columns by name should account for the
  file's intentionally padded header fields.
- **Observed:** Python's standard `csv.reader` preserved the spaces in header
  fields. `pandas.read_csv(..., skipinitialspace=True)` parsed 731 data rows and
  the numeric fields, but column names remained `time            ` and
  `Q1     `; `skipinitialspace` does not remove trailing header spaces.
- **Reproduction:**

  ```python
  import pandas as pd
  df = pd.read_csv("tutorial/ext01_inflow_scheme/inflow/vientiane_ubon/inflow.csv",
                   skipinitialspace=True)
  print(list(df.columns))
  # ['time            ', 'Q1     ', 'Q2']
  df.columns = df.columns.str.strip()
  ```

- **Cause and impact:** whitespace padding is part of the CSV field text and
  remains visible in generic parser labels. Code that requests `df["time"]`
  before trimming headers will fail. The CaMa-Flood reader and CSV dataset
  format are not shown to fail; the repository guide documents padded CSV.
- **Suggested handling:** generic consumers should strip header whitespace
  (and verify numeric/time fields) after parsing. No file or reader was changed.

## 4. Potential concerns

### ERA5-Land daily sample interval labels

`inp/repo-ERA5land-glb_2day/runoff_200001.nc` has two time labels at 00 UTC on
2000-01-01 and 2000-01-02, `runoff` units `mm`, and
`time_step_hours=24`. It has no `time_bounds`. ECMWF documents the ERA5-Land
CDS 00 UTC accumulation as the preceding 24 hours; however, this converted
sample preserves labels and its model-facing first-record/date attribution
has not been tested. The existing README and [KG-0019](../records/knowledge_gaps/KG-0019.md)
already distinguish the converter contract from model-facing validation.
**This is an open interpretation/integration question, not a reproduced
failure.** Preserve the current workflow's documented labels and resolve the
model-facing boundary question before making date-shift assumptions.

### Minimal time metadata in local experiment output

The selected local `o_outflw2001.nc` has `time` units and `outflw` units plus
`cell_methods="time: mean"`; it lacks explicit `calendar`, `standard_name`,
`axis` and time bounds. xarray decoded the 365 timestamps and GrADS opened the
file, but the sample's time meaning must be interpreted with the model output
contract rather than inferred from the filename. The active writer convention
is documented in `docs/netcdf_output_conventions.md`; the local output may
predate current metadata. This review did not compare it with a freshly
generated output.

### GrADS attribute warning on hourly ERA5-Land runoff

GrADS 2.2.1.oga.1 opened
`inp/repo-ERA5land-jpn_hourly/runoff_20070901.nc`, recognized its 120–150°E,
20–50°N axes and 2007-09-01 time, but emitted
`read_ncatts: runoff attribute 4 type 10 not supported`. This is a tool warning
while opening. `type 10` is NetCDF `NC_INT64`; GrADS numbers this attribute
index from zero, so index 4 is the fifth `runoff` attribute,
`time_step_hours=1`. This is descriptive metadata, not the Float32 `runoff`
data variable or a coordinate. GrADS' attribute reader reports unsupported
types through a warning branch rather than failing the file open; see the
[GrADS NetCDF attribute reader](https://sources.debian.org/src/grads/3%3A2.1.0-2/src/gasdf.c/).

A follow-up check used GrADS to select the first timestep, draw `runoff` as a
shaded field, save a temporary PNG and visually inspect it. The field rendered
over the expected Japan-area grid. The warning came from the open-only
invocation; the separate display invocation completed, confirming the warning
is nonfatal for this representative visualization. GrADS emitted
a separate performance warning: the compressed NetCDF chunk is about 8.70 MB,
larger than its roughly 0.72 MB cache, so I/O may be slow; the display completed.
For this sample's basic visualization, no workaround or data-format change is
needed. This does not test all 24 timesteps, numeric agreement against xarray,
or CaMa-Flood Input Matrix/model integration. The file's established NetCDF
contract remains the source for the interval length.

## 5. External tool and environment limitations

- `gdalinfo` failed before reading the COG because its installed GDAL shared
  library could not find the expected HDF5 dynamic library. Rasterio 1.5.1
  independently opened the COG, reporting 1200 × 1800 Float32 pixels,
  EPSG:4326, 1/60-degree resolution, bounds 90–110°E and 5–35°N, NoData
  -9999, and COG/DEFLATE image-structure tags. GDAL CLI interoperability is
  therefore environment-limited; the raster data were readable through
  Rasterio.
- GrADS opened the static map and noted that it had no time coordinate, so it
  assigned default time values. This is expected for this static map product.
  It also rendered the first hourly ERA5-Land runoff field; its unsupported
  int64 metadata warning did not prevent that display. A separate chunk-cache
  warning indicates potentially slow I/O for this file.
- The system has no CDO/NCO, desktop GIS/viewer, or usable GRIB decoding
  packages. No conclusion is made about those tools or GRIB products.
- CDS API access, account terms, source-vintage checks, raw ERA5-Land source
  comparison, ERA5/IFS/ensemble, CMIP6, ISIMIP, NEX-GDDP-CMIP6 and GloFAS were
  not exercised. Product-specific conversion and provenance must be checked
  before use. The maintained ERA5-Land workflow does not establish support for
  arbitrary ECMWF products.

## 6. Verified representative operations

| Product / relative path | Operation and observed result | Status and limits |
| --- | --- | --- |
| `map/mekong_15min/elevtn.nc` | `ncdump -h`, xarray open and `grads -blc "sdfopen …"`; `lat(lat)` descends 34.875→5.125, `lon(lon)` spans 90.125→109.875; GrADS reports the same extent | **PASS** for header/coordinate opening; no model read repeated |
| `map/mekong_15min/COG/1min/1min.elevtn.tif` | Rasterio open; 1200×1800, EPSG:4326, 1/60° pixels, bounds 90–110°E/5–35°N, Float32, NoData -9999, COG/DEFLATE | **PASS** for raster metadata open; system `gdalinfo` unavailable |
| `inp/repo-mek_1deg/runoff2001.nc` | `ncdump -h` and xarray decode; 365 daily time centers from 2001-01-01 12:00 through 2001-12-31 12:00, `time_bounds`, proleptic Gregorian, `runoff` in mm day⁻¹, 20×30 grid and descending latitude | **PASS** for metadata/coordinate decoding; existing exact extraction evidence is in dataset README; no simulation rerun |
| `inp/repo-ERA5land-jpn_hourly/runoff_20070901.nc` | `ncdump`, xarray and GrADS open; 24 records at 00–23 UTC, `runoff(time,lat,lon)` Float32 in mm per 1-hour timestep, latitude 50→20°N, longitude 120→150°E; GrADS rendered a shaded display at t=1 | **PASS** for representative first-timestep display despite the `time_step_hours` NC_INT64 attribute warning; **PARTIAL** for full-period/numerical comparison and model/Input Matrix integration |
| `inp/repo-ERA5land-glb_2day/runoff_200001.nc` | `ncdump` and xarray open; two records at 00 UTC, 3600×1801 grid, descending latitude, `runoff` in mm and 24-hour step attribute | **PARTIAL**: metadata/time decoding only; interval attribution/model integration remains open |
| `tutorial/ext01_inflow_scheme/inflow/vientiane_ubon/inflow.nc` | `ncdump` and xarray open; 731 records, two points, CF time/bounds, interval-start labels, 24-hour mean `inflow` in m³/s | **PASS** for metadata/time decoding; model runtime not rerun |
| `tutorial/ext01_inflow_scheme/inflow/vientiane_ubon/inflow.csv` | Python `csv` and pandas parse 731 rows; numeric Q parses; padded header whitespace persists in pandas column labels | **PARTIAL**: parsing works, column-name usability issue confirmed |
| `tutorial/ext01_inflow_scheme/out/INFLOW-CSV/o_outflw2001.nc` | `ncdump`, xarray and GrADS open; 365 records, `outflw` m³/s and `time: mean`, coordinate range recognized | **PARTIAL**: readable; legacy/minimal time metadata and interval semantics were not independently validated |
| `tutorial/ext01_inflow_scheme/out/INFLOW-CSV/restart2002010100.nc` | `ncdump` and xarray open; Restart dimensions/time and variables are readable | **PARTIAL**: structural read only; no Restart continuation test |
| `ADDITIONAL_DATA` samples | Reused the exact-data and structure checks and four GrADS opens in VR-0323 (including Global/Japan maps and ELSE_GPCC runoff) | **PASS** for the metadata-only operation tested in VR-0323; not a general scientific/package certification |

Additional repository evidence remains relevant: [VR-0321](../records/validation_runs/VR-0321.md)
records representative Inflow CSV/NetCDF experiment agreement; [VR-0322](../records/validation_runs/VR-0322.md)
records writer/coordinate checks and its then-inconclusive GrADS attempts.
These records were reused only for their stated scopes.

## 7. Recommended follow-up

| Priority | Follow-up | Rationale |
| --- | --- | --- |
| Medium | Resolve and document the model-facing first-record/date interpretation for the two-record ERA5-Land global sample, using existing KG-0019; add explicit interval bounds only through an approved metadata task | Prevent date attribution from being guessed from 00 UTC labels; no failure reproduced here |
| Medium | Provide a short pandas example that strips padded CSV header names | Avoid a confirmed generic-consumer column lookup failure without changing the established CSV format |
| Low | Restore a compatible GDAL CLI environment or use Rasterio for raster metadata checks | Local binary/library mismatch; representative COG was readable with Rasterio |
| Low | If GRIB/IFS/ensemble use becomes a requirement, select a real source sample and approved decoder before describing compatibility | No GRIB source/tool combination was available |

Priorities are advisory and do not imply release blocking. No automatic corrections
were made. No new material knowledge gap beyond the existing KG-0019 time-attribution
question was opened.

## References

- [CF Conventions](https://cfconventions.org/cf-conventions/cf-conventions.html)
- [ECMWF ERA5-Land accumulations](https://confluence.ecmwf.int/pages/viewpage.action?pageId=414582130)
- [ERA5-Land hourly time-series Product User Guide](https://confluence.ecmwf.int/pages/viewpage.action?navigatingVersions=true&pageId=536226853)
- [ECMWF ecCodes GRIB guide](https://confluence.ecmwf.int/pages/viewpage.action?navigatingVersions=true&pageId=220430432)
- [CDS API setup](https://cds.climate.copernicus.eu/en/how-to-api)
- [GDAL NetCDF driver](https://gdal.org/en/stable/drivers/raster/netcdf.html)
- [CDO](https://code.mpimet.mpg.de/projects/cdo/wiki/)
- [NCO User Guide](https://nco.sourceforge.net/nco.html)
