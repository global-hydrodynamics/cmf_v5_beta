# Representative Read-Only Operations

Use only the operation relevant to the review. Substitute a representative
local file; do not assume every installation has every command.

```sh
ncdump -h path/to/file.nc
```

Inspect dimensions, variables, data types, units, fill values, coordinate
attributes, time units/calendar/bounds and global conventions. Follow with a
bounded value/coordinate read when semantics require it.

```python
import xarray as xr

with xr.open_dataset("path/to/file.nc", decode_times=True) as ds:
    print(ds.sizes)
    print(ds.coords)
    print(ds.data_vars)
```

Check decoded time endpoints and calendar, coordinate direction/spacing,
dimension order, missing values and units. For non-standard calendars, use
`cftime` where supported. Compare a conversion against its source with a
stated tolerance and without silently interpolating or aggregating.

```sh
cdo -s sinfo path/to/file.nc
ncks -m path/to/file.nc
grads -blc "sdfopen path/to/file.nc"
gdalinfo path/to/raster.tif
```

These are examples, not prerequisites. GrADS batch output and raster-driver
availability vary. For GRIB, inspect message keys and forecast/valid times
with ecCodes tools or cfgrib only when installed and when a representative
source file is available. For CSV, inspect raw headers and delimiters, then
compare parsed column names, values and time parsing in the intended consumer.

Read-only confirmation should be enough for an interoperability survey. Write
any temporary derivations outside maintained data directories and delete only
files created by that check. Do not rewrite inputs as an incidental part of
inspection.
