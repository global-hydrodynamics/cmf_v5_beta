#!/usr/bin/env python3
"""Extract fixed-interval inflow CSV from annual CaMa-Flood outflw files.

Inputs: annual CF NetCDF outflw, point metadata, and a half-open target period.
CaMa-Flood time-mean outputs are stamped at interval end; values are retained
while labels are shifted to interval starts. Outputs use ID-keyed Q columns.
"""

from __future__ import annotations

import argparse
from datetime import timedelta
from pathlib import Path

import numpy as np
from netCDF4 import Dataset, num2date

from inflow_dataset_common import PARTITIONS, expected_times, read_points, validate_values, write_csv_partitions


def read_annual_output(path: Path, points: list[dict], start, end, interval_hours: int):
    """Sample configured cells and convert CF interval-end labels to starts."""
    with Dataset(path) as source:
        for name in ("time", "lat", "lon", "outflw"):
            if name not in source.variables:
                raise ValueError(f"{path}: missing variable {name!r}")
        data = source.variables["outflw"]
        if data.dimensions != ("time", "lat", "lon"):
            raise ValueError(f"{path}: outflw dimensions must be (time, lat, lon), found {data.dimensions}")
        if getattr(data, "units", "") != "m3/s" or getattr(data, "cell_methods", "") != "time: mean":
            raise ValueError(f"{path}: outflw must be a time-mean discharge in m3/s")
        time_var = source.variables["time"]
        if not getattr(time_var, "units", ""):
            raise ValueError(f"{path}: time has no CF units")
        calendar = getattr(time_var, "calendar", "standard")
        decoded = num2date(time_var[:], time_var.units, calendar=calendar, only_use_cftime_datetimes=False)
        end_labels = [value.replace(tzinfo=None) for value in decoded]
        if any(right <= left for left, right in zip(end_labels, end_labels[1:])):
            raise ValueError(f"{path}: time labels are not strictly increasing")
        interval = timedelta(hours=interval_hours)
        selected = [index for index, label in enumerate(end_labels) if start < label <= end]
        selected_times = [end_labels[index] - interval for index in selected]
        if not selected:
            return [], np.empty((0, len(points)), dtype=np.float64)

        lat = np.asarray(source.variables["lat"][:], dtype=float)
        lon = np.asarray(source.variables["lon"][:], dtype=float)
        values = np.empty((len(selected), len(points)), dtype=np.float64)
        for point_index, point in enumerate(points):
            row, column = point["iy"] - 1, point["ix"] - 1
            if not (0 <= row < len(lat) and 0 <= column < len(lon)):
                raise ValueError(f"{point['name']}: Fortran indices ({point['ix']}, {point['iy']}) are outside {len(lon)}x{len(lat)} output grid")
            values[:, point_index] = np.ma.asarray(data[selected, row, column], dtype=np.float64).filled(np.nan)
    return selected_times, values


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, required=True)
    parser.add_argument("--source-pattern", default="o_outflw{year}.nc")
    parser.add_argument("--points", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    parser.add_argument("--start", required=True, help="Inclusive interval-start label, ISO date/time")
    parser.add_argument("--end", required=True, help="Exclusive period end, ISO date/time")
    parser.add_argument("--interval-hours", type=int, default=1)
    parser.add_argument("--partition", choices=PARTITIONS, default="SEQ")
    args = parser.parse_args()

    from inflow_dataset_common import parse_datetime
    start, end = parse_datetime(args.start), parse_datetime(args.end)
    requested = expected_times(start, end, args.interval_hours)
    points = read_points(args.points)
    times, chunks = [], []
    first_year, last_year = start.year, (end - timedelta(seconds=1)).year
    for year in range(first_year, last_year + 1):
        path = args.source_dir / args.source_pattern.format(year=year)
        if not path.is_file():
            raise FileNotFoundError(f"missing CTRL output for year {year}: {path}")
        year_times, year_values = read_annual_output(path, points, start, end, args.interval_hours)
        times.extend(year_times)
        if len(year_values):
            chunks.append(year_values)
    values = np.concatenate(chunks, axis=0) if chunks else np.empty((0, len(points)))
    if len(set(times)) != len(times):
        raise ValueError("CTRL outputs contain duplicate represented intervals")
    order = np.argsort(times)
    times = [times[index] for index in order]
    values = values[order]
    validate_values(times, values, requested, args.interval_hours)
    written = write_csv_partitions(
        args.output_dir, points, args.partition, times, values, decimal_places=1,
    )
    print(f"CTRL input: {args.source_dir} ({args.source_pattern})")
    print(f"Points: {args.points}; interval: {args.interval_hours} h; source end-stamps shifted to starts")
    print(f"Extracted {len(times)} records for {len(points)} points; wrote {len(written)} CSV file(s) under {args.output_dir}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as exc:
        raise SystemExit(f"Inflow CSV extraction failed: {exc}") from exc
