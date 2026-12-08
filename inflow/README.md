# CaMa-Flood upstream inflow datasets

This directory contains reusable tools for preparing fixed-interval external
river-discharge datasets. The confirmed scientific contract is maintained in
[`docs/upstream_inflow_scheme_design.md`](../docs/upstream_inflow_scheme_design.md).

## Dataset contract

A CSV dataset contains `inflow_points.csv` and one or more Q files. `id` is a
unique positive point identifier; `ix` and `iy` are Fortran 1-based map indices.
Optional `name`, `lat`, `lon`, and `uparea` values are preserved when present.
Each time-series file has a `time` column and one `Q<ID>` column per point.
Values are mean discharge in `m3/s`; timestamps mark the beginning of each
fixed interval, and Q is held constant during that interval. Point-to-Q
correspondence is by ID, not CSV column position. The interval is independent
of the runoff update cadence.

Inflow CSV files keep comma delimiters and may pad fields with spaces so that
columns line up in a text editor. This remains ordinary CSV (not whitespace-
delimited input). Python and Fortran readers accept both padded and unpadded
files; header and field whitespace is handled according to each column's
type. Text and timestamps are left-aligned; numeric Q fields are right-aligned.
Values are not truncated, and generated files omit trailing spaces at line
ends. For example, the checked-in reference point table uses:

```csv
id,name            ,ix,iy,lat  ,lon   ,uparea
 1,Vientiane       ,52,69,17.92,102.62,305453.1
 2,Ubon Ratchathani,60,80,15.22,104.86,106544.1
```

Q files use the same padded comma format; for example, the reference `SEQ`
file begins:

```csv
time            ,Q1     ,Q2
2000-01-01T00:00,    0.0,   0.0
```

CTRL-to-CSV extraction formats Q to one decimal place as before. Generic CSV
reading and CSV-to-NetCDF conversion add no decimal-place rounding; NetCDF
continues to store Q using its declared Float32 type.

Partition names are based on interval-start timestamps:

| Mode | CSV | NetCDF |
|---|---|---|
| `SEQ` | `inflow.csv` | `inflow.nc` |
| `YEAR` | `inflow_YYYY.csv` | `inflow_YYYY.nc` |
| `MON` | `inflow_YYYYMM.csv` | `inflow_YYYYMM.nc` |
| `DAY` | `inflow_YYYYMMDD.csv` | `inflow_YYYYMMDD.nc` |

The optional NetCDF product stores `time`, `time_bounds`, `point_id`, `name`,
`ix`, `iy`, and available point coordinates/upstream area with `inflow(time,
point)`. Time uses CF units/calendar and interval-start bounds; `inflow` is
Float32, `m3/s`, and `time: mean`. CF time uses the `standard` calendar, matching
the model calendar used by the CTRL example. NetCDF uses lossless compression.
The file is self-contained with point metadata. The Phase 3 Fortran Reader supports this schema and resolves discharge values by point ID; NetCDF time and bounds are checked against the model calendar and configured fixed interval.

## Tools

- [`tools/extract_inflow_csv.py`](tools/extract_inflow_csv.py) samples annual
  CaMa-Flood `outflw` NetCDF at point cells. It checks CF time, units, mean
  semantics, index bounds, fixed coverage, finite values, and nonnegative Q.
  Source output timestamps denote interval ends; the tool shifts each label
  back one configured interval to represent the interval start. CTRL-derived Q
  values are separately formatted to one decimal place, so this extraction
  rounds Q (maximum theoretical difference 0.05 m³/s, subject to Float32
  representation); the timestamp shift itself does not change the value.
- [`tools/convert_inflow_csv_to_netcdf.py`](tools/convert_inflow_csv_to_netcdf.py)
  validates CSV points/time/value consistency and converts partitioned CSV to
  partitioned self-contained NetCDF. It supports `SEQ`, `YEAR`, `MON`, and
  `DAY` input/output modes.

The Tutorial CTRL extraction formats its generated CSV Q values to one decimal
place (maximum rounding error 0.05 m³/s, apart from floating-point representation).
This is specific to that CTRL output. Generic CSV reading and CSV-to-NetCDF
conversion do not apply decimal-place rounding; NetCDF values use their declared
Float32 storage type.

The tools use the active Python environment and accept explicit
point metadata, input/output directories, half-open period bounds, interval,
and partition options. For example:

```bash
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s03-ctrl_simulation.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s04-inflow_csv_setup.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s05-inflow_netcdf_setup.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/f04-inflow_hydrograph.sh
```

The reproducible Mekong example stores `inflow_points.csv`, `inflow.csv`, and
`inflow.nc` under `tutorial/ext01_inflow_scheme/inflow/vientiane_ubon/`.
The current reference Q series is Daily, 24-hour, and `SEQ` (`inflow.csv` /
`inflow.nc`), covering the 2000 spin-up and 2001 target periods (731 records
per point, including 2000-02-29). The model runtime still supports Hourly and
other fixed intervals, as well as `YEAR`, `MON`, and `DAY` partitions. These
CTRL-derived series are example inputs, not observed discharge products. The interval-end
CTRL time labels are shifted to interval-start labels; Q is unchanged apart
from the documented one-decimal rounding during CTRL-to-CSV extraction. The
NetCDF conversion adds no decimal-place rounding. The Fortran runtime is available in
`src_main/cmf_ctrl_upsinf_mod.F90`; its focused L1 evidence and limits are
recorded in [DT-0270](../research/records/DT-0270.md) and [VR-0318](../research/records/validation_runs/VR-0318.md).
The current annual CTRL/MASK/INFLOW reference experiment is summarized in the [Extension Tutorial design](../tutorial/ext01_inflow_scheme/tutorial_design.md) and documented in [DT-0273](../research/records/DT-0273.md) and [VR-0321](../research/records/validation_runs/VR-0321.md); hydrological validation and detailed water-budget assessment remain outstanding.

## Fortran runtime interface

Enable the scheme with `LUPSINF=.TRUE.` and provide `&NUPSINF` in the model
namelist. The default interval is 24 hours, matching the current daily Tutorial dataset.
Hourly and other fixed intervals remain supported by explicitly setting
`IFRQ_INF` to the interval length in hours. For CSV, set `CINFFMT="CSV"`, `CINFREQ="SEQ"`, `CINFDIR`,
`CINFPOINT`, `CINFPRE="inflow"`, and `CINFSUF=".csv"`. For self-contained
NetCDF, use `CINFFMT="NC"`, `CINFREQ` as appropriate, and `.nc` suffix; the
point-table path is unused. `SEQ`, `YEAR`, `MON`, and `DAY` are supported
with `inflow.csv` / `inflow_YYYY.csv` / `inflow_YYYYMM.csv` /
`inflow_YYYYMMDD.csv` and corresponding `.nc` files. The current partition
file is loaded into memory; fixed-interval records are selected using the
interval-start timestamps and model time. Serial and OpenMP are supported;
MPI builds reject enabled inflow at runtime. The `runoff` output diagnostic
includes external supply, while `runoffsub` and the routing-only `DERROR` do
not. See the confirmed [design specification](../docs/upstream_inflow_scheme_design.md#b6-model-and-gosh-interface).
