#!/usr/bin/env python3
"""Plot the daily CTRL-derived inflow dataset at each configured point."""

from __future__ import annotations

import argparse
import csv
from datetime import datetime
from pathlib import Path

import matplotlib.dates as mdates
import matplotlib.pyplot as plt
import numpy as np


def read_series(path: Path, points_path: Path):
    """Read the point-order CSV series and its ID-keyed discharge columns."""
    with points_path.open(newline="", encoding="utf-8") as stream:
        point_reader = csv.DictReader(stream)
        point_fields = [field.strip() for field in (point_reader.fieldnames or [])]
        if len(point_fields) != len(set(point_fields)):
            raise ValueError(f"{points_path}: duplicate point columns after trimming padding")
        point_reader.fieldnames = point_fields
        points = [
            {key: (value.strip() if isinstance(value, str) else value) for key, value in row.items()}
            for row in point_reader
        ]
    if not points:
        raise ValueError(f"{points_path}: no points")
    point_ids = [int(point["id"]) for point in points]
    times, values = [], []
    with path.open(newline="", encoding="utf-8") as stream:
        reader = csv.DictReader(stream)
        fields = [field.strip() for field in (reader.fieldnames or [])]
        if len(fields) != len(set(fields)):
            raise ValueError(f"{path}: duplicate inflow columns after trimming padding")
        reader.fieldnames = fields
        expected = {"time", *(f"Q{point_id}" for point_id in point_ids)}
        if set(fields) != expected:
            raise ValueError(f"{path}: CSV columns do not match point IDs {point_ids}")
        for line, record in enumerate(reader, start=2):
            try:
                times.append(datetime.fromisoformat(record["time"].strip()))
                values.append([float(record[f"Q{point_id}"].strip()) for point_id in point_ids])
            except (TypeError, ValueError) as exc:
                raise ValueError(f"{path}:{line}: invalid time or discharge") from exc
    array = np.asarray(values, dtype=float)
    if not times or not np.isfinite(array).all():
        raise ValueError(f"{path}: no finite series data")
    return points, times, array


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--csv", type=Path, required=True)
    parser.add_argument("--points", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--start", default="2001-01-01T00:00", help="Inclusive display start")
    parser.add_argument("--end", default="2002-01-01T00:00", help="Exclusive display end")
    args = parser.parse_args()

    points, times, values = read_series(args.csv, args.points)
    start, end = datetime.fromisoformat(args.start), datetime.fromisoformat(args.end)
    selected = np.asarray([start <= time < end for time in times])
    if not selected.any():
        raise ValueError(f"no inflow records in display interval [{start}, {end})")
    times = [time for time, keep in zip(times, selected) if keep]
    values = values[selected, :]
    figure, axes = plt.subplots(len(points), 1, figsize=(10, max(4, 2.8 * len(points))), sharex=True, squeeze=False)
    for index, (point, axis) in enumerate(zip(points, axes[:, 0])):
        axis.plot(times, values[:, index], color="#1769aa", linewidth=0.65)
        axis.set_title(point.get("name", "") or f"Point {point['id']}", loc="left")
        axis.set_ylabel("River discharge\n(m³/s)")
        axis.grid(True, color="#b5b5b5", linewidth=0.45, alpha=0.65)
        axis.margins(x=0.01, y=0.08)
    axes[-1, 0].set_xlabel("Daily interval start")
    axes[-1, 0].xaxis.set_major_locator(mdates.MonthLocator())
    axes[-1, 0].xaxis.set_major_formatter(mdates.DateFormatter("%Y-%m"))
    figure.suptitle("Daily inflow dataset derived from the Mekong CTRL simulation", y=0.99)
    figure.subplots_adjust(left=0.14, right=0.98, top=0.91, bottom=0.12, hspace=0.42)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    figure.savefig(args.output, dpi=200, format="png")
    plt.close(figure)
    print(f"Plotted {len(points)} inflow series over {times[0]} to {times[-1]}; wrote {args.output}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as exc:
        raise SystemExit(f"Inflow hydrograph failed: {exc}") from exc
