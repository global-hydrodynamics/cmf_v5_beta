# Common Earth-Science Tools

Availability depends on the machine and environment. A tool opening a file
does not prove that it interpreted the variable's scientific meaning correctly.
Record tool version, exact operation, warnings, and data contract; leave
unavailable combinations untested rather than installing tools during review.

| Tool | Common role | Review boundary |
| --- | --- | --- |
| `ncdump` / netCDF4 | Inspect NetCDF structure, types, attributes, coordinates and values | Header readability alone does not validate CF meaning or model use |
| xarray / cftime | Decode labeled arrays and CF time; select, combine and transform datasets | Check calendar, bounds, ordering, missing values and aggregation meaning |
| NCO / CDO | Inspect and manipulate NetCDF arrays; subset, combine or aggregate | Confirm the operation is scientifically appropriate; do not assume metadata inference is correct |
| GrADS | Read and display gridded NetCDF, GRIB and control-file datasets | Check its reported axes and warnings; recognized time or coordinates may be incomplete |
| GDAL / Rasterio / QGIS | Inspect and display geospatial rasters, CRS, extent and NoData | NetCDF may expose subdatasets; a readable raster view does not validate other variables or array ordering |
| ecCodes / cfgrib / Metview | Inspect or decode GRIB messages and forecast metadata | Preserve forecast reference time, step range, valid time, grid and product edition |
| pandas / Excel / LibreOffice | Read and inspect tabular data such as CSV | Delimiters, quoting, whitespace, missing values, types and date parsing can differ |
| MATLAB / R | Read, analyze or display scientific arrays | Check dimension order, calendar, CRS and missing-value conventions explicitly |
| Panoply / ncview | Interactive NetCDF inspection | Useful for exploratory display; not a substitute for reproducible value/metadata checks |

Prefer official product and library documentation when behavior is uncertain.
Selected references: [CF Conventions](https://cfconventions.org/cf-conventions/cf-conventions.html),
[GDAL NetCDF driver](https://gdal.org/en/stable/drivers/raster/netcdf.html),
[CDO](https://code.mpimet.mpg.de/projects/cdo/wiki/), and
[NCO User Guide](https://nco.sourceforge.net/nco.html).
