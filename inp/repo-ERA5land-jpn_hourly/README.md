# ERA5-Land Japan hourly repository sample

**Status: regenerated from ERA5-Land source accumulations on 2026-12-10 and
validated for interval arithmetic, CF interval bounds, and file structure.
CaMa-Flood/Input Matrix integration has not been tested.**

This is a ten-day hourly ERA5-Land runoff sample and converter example. The
corrected conversion uses ERA5-Land forecast-cycle timing: 00 UTC is differenced
from the preceding timestamp; the first post-reset step uses the cycle
accumulation from its zero baseline; later steps use their exact predecessor.

## Specification and files

| Item | Specification |
| --- | --- |
| Product Shell | [`sample-japan_hourly.sh`](../download_ERA5-Land/sample-japan_hourly.sh) |
| Period | 2007-09-01 through 2007-09-10 inclusive |
| Requested area | 120–150°E, 20–50°N |
| Grid | 0.1°; 301 × 301; centers 120..150°E and 50..20°N |
| Output | Ten daily NetCDF-4 files, 24 hourly records each; 240 records total |
| Variable | `runoff(time,lat,lon)`, float32, mm per hourly interval; fill value `1e20` |
| Encoding | Deflate level 3 with shuffle |
| Converted output size | 17,106,554 bytes (about 16.31 MiB) |

The observed coordinate centers are 120..150°E and 50..20°N; inferred cell
edges are 119.95..150.05°E and 19.95..50.05°N. The matching model input
settings are `CROFFREQ="DAY"`, `IFRQ_INP=1`, `DROFUNIT=3600000`,
`CVNROF="runoff"`, and `CVNTIME="time"`. These settings document the data
contract; they do not establish a working Input Matrix or model ingestion.

The ignored `original/` directory contains source valid-time dates 2007-09-01
through 2007-09-11. The first output interval starts at 2007-09-01 00 UTC and
uses the source accumulation ending at 01 UTC. The last output interval ends
at 2007-09-11 00 UTC. Output time bounds explicitly record each hourly
`[start, end)` interval. Raw files and logs are local ignored inputs, not
Git-tracked products.

## Regeneration

With CDS credentials and repository Python dependencies configured, inspect the
request first:

```sh
bash inp/download_ERA5-Land/sample-japan_hourly.sh --dry-run
```

Omit `--dry-run` to download missing source data and convert. Existing outputs
are skipped unless `--overwrite` is specified. The Product Shell uses the
shared downloader and corrected converter documented in
[`download_ERA5-Land/README.md`](../download_ERA5-Land/README.md).

## Validation and comparison

All 240 converted records were compared cell-by-cell with source accumulation
differences at the corresponding interval-end valid times. Ten complete
forecast cycles (01 through 23 UTC plus the following 00 UTC) sum to their
source 24-hour accumulation. Coordinates, masks, shape, interval-start labels,
hourly time bounds, units, dtype, fill value and compression were checked.
The regenerated output matched the source-difference calculation exactly.
Small negative residuals from float32 source precision were retained; no
clipping or interpolation was applied.

Compared with the pre-fix files, the 00 UTC record changed at 229,393 of
229,950 valid cells across ten days, with a maximum absolute cell-depth change
of 174.53 mm. At 01 UTC, 199 valid cells changed, maximum 5.484 mm; remaining
differences were sparse and generally small. Since the previous raw Japan
source was unavailable, differences beyond the corrected interval arithmetic
may also reflect a change in CDS source vintage and cannot be fully separated.
The output was not verified through a CaMa-Flood Input Matrix or simulation.

## Source and redistribution

Source: Copernicus Climate Change Service ERA5-Land,
[dataset catalogue](https://cds.climate.copernicus.eu/datasets/reanalysis-era5-land),
[DOI 10.24381/cds.e2161bac](https://doi.org/10.24381/cds.e2161bac). The current
CDS catalogue identifies the data under CC BY 4.0. When redistributing, retain
attribution to ECMWF/Copernicus, link the licence and DOI, identify the regional
extraction and accumulation/unit conversion, and do not imply endorsement.
The original files remain ignored; the converted ten-file sample is already
Git-tracked. Review the download-time notices and attribution at release time.
