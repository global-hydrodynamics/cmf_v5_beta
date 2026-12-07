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
The file is self-contained with point metadata. The Fortran Reader's eventual view of
the NetCDF dimensions remains a Phase 3 integration check.

## Tools

- [`tools/extract_inflow_csv.py`](tools/extract_inflow_csv.py) samples annual
  CaMa-Flood `outflw` NetCDF at point cells. It checks CF time, units, mean
  semantics, index bounds, fixed coverage, finite values, and nonnegative Q.
  Source output timestamps denote interval ends; the tool shifts labels back
  one configured interval without changing Q.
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
Its Q series comes from the 2001 hourly CTRL run after a 2000 spin-up. This is
an example input dataset, not an observed discharge product or proof that the
full upstream-inflow runtime is implemented.
