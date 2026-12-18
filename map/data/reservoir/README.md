# Reservoir source data

This directory is the shared global home for reservoir source data and the
maintained GRanD allocation list. The source datasets are kept in their
original formats and are not duplicated for each map or resolution.

```text
map/data/reservoir/
├── README.md                    # Git-managed provenance and use notes
├── GRanD_allocated.csv          # Git-managed processed global allocation list
├── GRSAD/                       # local source data, excluded from Git
└── ReGeom/                      # local source data, excluded from Git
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
archive; preserve that provenance caveat. Package selection includes only the
extracted `_intp` files, not plotting helpers or duplicate archives.

## ReGeom

`ReGeom/` contains the locally supplied ReGeomData_WOW_V1 source, including
6,824 per-reservoir curves in `Area_Strg_Dp/` and static summary metadata.
Curve headers identify the GRanD reservoir ID and name. After seven metadata
lines, the fields are `Depth(m)`, `Area(skm)`, and `Storage(mcm)` (metres,
km², and million m³). A missing curve file means no per-reservoir curve is
provided; one-row curves exist and downstream handling must remain explicit.
The dataset is distributed with CC BY 4.0 attribution as supplied in its local
source documentation. The available citation identifies Yigzaw et al. as “in
revision”; no unprovided publication details are inferred.

## Package access and use

The raw GRSAD and ReGeom directories are excluded from Git. Their directory-level
selections are maintained in [`package/package_data.csv`](../../../package/package_data.csv)
and their distribution notes in [`package/PACKAGE_DATA_README.md`](../../../package/PACKAGE_DATA_README.md).
Users obtain these source datasets through the separately maintained Package
Additional Data store, not by adding them to this repository. The processed
`GRanD_allocated.csv` remains Git-managed. No reservoir parameter-estimation
or operation algorithm is defined by this data organization.
