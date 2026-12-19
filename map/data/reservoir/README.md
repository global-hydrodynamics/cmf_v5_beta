# Reservoir source data

This directory is the shared global home for reservoir source data and the
maintained GRanD allocation list. The source datasets are kept in their
original formats and are not duplicated for each map or resolution.

```text
map/data/reservoir/
├── README.md                    # Git-managed provenance and use notes
├── GRanD_allocated.csv          # Git-managed processed global allocation list
├── GRSAD.tar.gz                 # Package Additional Data source archive; ignored locally
├── ReGeom.tar.gz                # Package Additional Data source archive; ignored locally
├── GRSAD.nc                     # Ready-to-use converted dataset; ignored locally
├── ReGeom.nc                    # Ready-to-use converted dataset; ignored locally
├── s01-convert_to_netcdf.sh     # Git-managed archive-to-NetCDF workflow
├── GRSAD/                       # Local source copy; excluded from Git and package
└── ReGeom/                      # Local source copy; excluded from Git and package
```

Map-specific allocation products remain with their map. The distinct
Yamazaki Laboratory Mekong extension is
`map/mekong_15min/data/GRanD_alloc+Mekong.csv`; it is not merged into the
global table. Its columns differ from the current `allocate_dam.py` input
contract, so the Mekong wrapper continues to use the allocator-compatible
global processed list; the extension is retained as a separate map-specific
source table. The allocator writes map-specific `GRanD_river.csv`,
`GRanD_small.csv`, and `GRanD_error.csv` at the map root.

## GRSAD

The locally supplied tree retains 7,246 extracted monthly files in
`GRSAD/GRSAD_timeseries/`, named `<GRanD_ID>_intp`. Each inspected file has 418
monthly rows from 1984-03-01 through 2018-12-01 and six tab-separated fields:
`1month` (ISO date), `2cloud_pct` (observed values 0–1; scale meaning remains
uncertain), `3water_enh`, `4water_noenh`, `5water_enh_raw`, and
`6water_noenh_raw`. Area fields are km². Blank fields represent missing data.
GRanD reservoir identifiers are the filenames without `_intp`. The available
series are monthly satellite-derived reservoir surface-water area data
associated with Zhao and Gao (2018), based on the GRanD identifiers.

The supplied source README describes 6,817 reservoirs and Excel serial dates,
which do not match this inspected local tree (7,246 files and ISO dates). The
maintainer has confirmed CC0 and approved redistribution of this local data.
The exact local edition has not been independently matched to a published
archive; preserve that provenance caveat. `GRSAD.tar.gz` retains all 7,246
series, the original README, and a repackaging notice; its source members are
unchanged. `GRSAD.nc` is the standard ready-to-use input with
`grand_id(reservoir)`, `time(time)`, and five Float64 series on
`(reservoir,time)`. Blank observations become NetCDF missing values and zero
remains a value. Time records preserve monthly date labels without assigning
interval bounds or averaging semantics. `cloud_pct` retains its source values
(observed range 0–1) without conversion; its scale interpretation remains
unresolved. The archive omits plotting helpers and duplicate working copies.

## ReGeom

`ReGeom/` contains the locally supplied ReGeomData_WOW_V1 source, including
6,824 per-reservoir curves in `Area_Strg_Dp/`, two dataset-wide metadata
tables, and the source README. After seven curve-header metadata lines, the
fields are `Depth(m)`, `Area(skm)`, and `Storage(mcm)` (metres, km², and
million m³). `ReGeom.tar.gz` retains those source files and a repackaging
notice. `ReGeom.nc` is the standard ready-to-use input with `reservoir` and
`curve_point` dimensions, `npoints`, and Float64 depth/area/storage curves.
Original row order and repeated areas are retained. Missing values inside the
first `npoints` rows are distinct from padding after `npoints`; the two
single-row curves with missing Area/Storage are preserved. NetCDF also
contains the 21-column reservoir metadata table and the per-curve name, mean
depth, and dam-height header fields. Curve-header ID, geometry, length, and
width are checked against the table. Curve dam height is kept distinct from
the table's `DAM_H_m`. ReGeom requires CC BY 4.0 attribution. Its source README
identifies Yigzaw et al. as “in revision”; no unprovided publication details
are inferred.

## Conversion and user inputs

The two source archives and two ready-to-use NetCDF datasets are independently
registered Package Additional Data files. Extracted source directories are
not distributed. Reservoir parameter estimation and future visualization use
the NetCDF files directly; s04 does not convert source data automatically.
To regenerate local NetCDF outputs from the archives, run
`sh map/data/reservoir/s01-convert_to_netcdf.sh` from the repository root
after setting `CMF_V50_ROOT` and using the existing Python environment with
NumPy and netCDF4. Conversion is independent of map resolution and parameter
estimation. See
[`variable_table/reservoir_source_variables.csv`](../../../variable_table/reservoir_source_variables.csv)
for variable names, dimensions, types, units, source fields, and missing-value
representations.

## Package access and use

The local extracted GRSAD/ReGeom directories, both archives, and both NetCDF
files are excluded from Git. The four independently selectable files and
their package destinations are maintained in
[`package/package_data.csv`](../../../package/package_data.csv); distribution
notes are in [`package/PACKAGE_DATA_README.md`](../../../package/PACKAGE_DATA_README.md).
The external Package Additional Data store is not modified by this workflow
and must be synchronized separately. `GRanD_allocated.csv` remains Git-managed.
No reservoir parameter-estimation or operation algorithm is defined by this
data organization.
