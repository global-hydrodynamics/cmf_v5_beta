#!/usr/bin/env python3
"""Convert ID-keyed fixed-interval inflow CSV files to self-contained NetCDF.

Inputs: one point-metadata CSV, partitioned Q CSV, and a half-open period.
Output: compressed CF NetCDF-4 files with time bounds and point metadata.
"""

from __future__ import annotations

import argparse
from datetime import datetime
from pathlib import Path

from inflow_dataset_common import (
    PARTITIONS,
    expected_times,
    parse_datetime,
    read_csv_partitions,
    read_points,
    validate_values,
    write_netcdf_partitions,
)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--points", type=Path, required=True)
    parser.add_argument("--input-dir", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    parser.add_argument("--start", required=True, help="Inclusive interval-start label, ISO date/time")
    parser.add_argument("--end", required=True, help="Exclusive period end, ISO date/time")
    parser.add_argument("--interval-hours", type=int, default=1)
    parser.add_argument("--input-partition", choices=PARTITIONS, default="SEQ")
    parser.add_argument("--output-partition", choices=PARTITIONS, default="SEQ")
    args = parser.parse_args()

    start, end = parse_datetime(args.start), parse_datetime(args.end)
    requested = expected_times(start, end, args.interval_hours)
    points = read_points(args.points)
    times, values = read_csv_partitions(args.input_dir, points, args.input_partition, requested)
    validate_values(times, values, requested, args.interval_hours)
    written = write_netcdf_partitions(
        args.output_dir, points, args.output_partition, times, values,
        args.interval_hours, start, f"CSV files in {args.input_dir}",
    )
    print(f"CSV input: {args.input_dir}; points: {args.points}")
    print(f"Interval: {args.interval_hours} h; time labels are interval starts")
    print(f"Converted {len(times)} records for {len(points)} points; wrote {len(written)} NetCDF file(s) under {args.output_dir}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as exc:
        raise SystemExit(f"Inflow NetCDF conversion failed: {exc}") from exc
