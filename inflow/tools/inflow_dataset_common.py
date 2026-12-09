"""Shared CSV, point metadata, time-partition, and Inflow NetCDF helpers."""

from __future__ import annotations

import csv
from datetime import datetime, timedelta
from pathlib import Path

import numpy as np
from netCDF4 import Dataset, date2num

PARTITIONS = ("SEQ", "YEAR", "MON", "DAY")


def parse_datetime(value: str) -> datetime:
    """Parse the timezone-naive model-calendar timestamps used by the dataset."""
    parsed = datetime.fromisoformat(value.strip())
    if parsed.tzinfo is not None:
        raise ValueError(f"timezone offsets are not part of the inflow time contract: {value}")
    return parsed


def expected_times(start: datetime, end: datetime, interval_hours: int) -> list[datetime]:
    """Return fixed interval-start labels in the half-open [start, end) period."""
    if interval_hours <= 0:
        raise ValueError("interval-hours must be positive")
    duration = end - start
    interval = timedelta(hours=interval_hours)
    if duration.total_seconds() <= 0 or duration.total_seconds() % interval.total_seconds():
        raise ValueError("period must be positive and an exact multiple of interval-hours")
    count = int(duration.total_seconds() // interval.total_seconds())
    return [start + index * interval for index in range(count)]


def read_points(path: Path) -> list[dict]:
    """Read required point IDs and grid indices plus available optional metadata."""
    with path.open(newline="", encoding="utf-8") as stream:
        reader = csv.DictReader(stream)
        fields = [field.strip() for field in (reader.fieldnames or [])]
        if len(fields) != len(set(fields)):
            raise ValueError(f"{path}: duplicate point columns after trimming padding")
        reader.fieldnames = fields
        required = {"id", "ix", "iy"}
        missing = required - set(fields)
        if missing:
            raise ValueError(f"{path}: missing point columns: {', '.join(sorted(missing))}")
        points = []
        ids = set()
        for line_number, row in enumerate(reader, start=2):
            try:
                point_id = int(row["id"])
                ix = int(row["ix"])
                iy = int(row["iy"])
                optional = {
                    name: (float(row[name]) if row.get(name, "").strip() else None)
                    for name in ("lat", "lon", "uparea")
                }
            except (TypeError, ValueError) as exc:
                raise ValueError(f"{path}:{line_number}: invalid point metadata") from exc
            if point_id <= 0 or ix <= 0 or iy <= 0 or point_id in ids:
                raise ValueError(f"{path}:{line_number}: IDs and 1-based indices must be positive and IDs unique")
            ids.add(point_id)
            points.append({
                "id": point_id,
                "name": (row.get("name") or "").strip(),
                "ix": ix,
                "iy": iy,
                **optional,
            })
    if not points:
        raise ValueError(f"{path}: no point records")
    return points


def partition_path(directory: Path, mode: str, timestamp: datetime, suffix: str) -> Path:
    """Build the established SEQ/YEAR/MON/DAY filename for one time label."""
    mode = mode.upper()
    if mode not in PARTITIONS:
        raise ValueError(f"unsupported partition {mode!r}; choose {', '.join(PARTITIONS)}")
    if mode == "SEQ":
        tag = ""
    elif mode == "YEAR":
        tag = f"_{timestamp:%Y}"
    elif mode == "MON":
        tag = f"_{timestamp:%Y%m}"
    else:
        tag = f"_{timestamp:%Y%m%d}"
    return directory / f"inflow{tag}.{suffix}"


def partitions_for_times(directory: Path, mode: str, times: list[datetime], suffix: str) -> list[Path]:
    """Return unique partition paths in chronological order."""
    paths = []
    seen = set()
    for timestamp in times:
        path = partition_path(directory, mode, timestamp, suffix)
        if path not in seen:
            paths.append(path)
            seen.add(path)
    return paths


def validate_values(times: list[datetime], values: np.ndarray, expected: list[datetime], interval_hours: int) -> None:
    """Require an exact continuous time axis and finite nonnegative m3/s values."""
    if times != expected:
        missing = sorted(set(expected) - set(times))[:3]
        extra = sorted(set(times) - set(expected))[:3]
        raise ValueError(f"time coverage does not match requested period; missing={missing}, extra={extra}")
    if values.ndim != 2 or values.shape[0] != len(expected):
        raise ValueError("inflow values must have shape (time, point)")
    if not np.isfinite(values).all():
        raise ValueError("inflow values contain non-finite data")
    if np.any(values < 0):
        index = np.argwhere(values < 0)[0]
        raise ValueError(
            f"negative inflow is invalid at {expected[int(index[0])]} point index {int(index[1])}"
        )
    interval = timedelta(hours=interval_hours)
    if any(right - left != interval for left, right in zip(times, times[1:])):
        raise ValueError("inflow timestamps are not separated by the configured fixed interval")


def format_time(value: datetime) -> str:
    return value.isoformat(timespec="minutes")


def read_csv_partitions(
    directory: Path,
    points: list[dict],
    mode: str,
    expected: list[datetime],
) -> tuple[list[datetime], np.ndarray]:
    """Read expected CSV partitions and map Q columns by point ID, not column order."""
    point_ids = [point["id"] for point in points]
    expected_fields = {"time", *(f"Q{point_id}" for point_id in point_ids)}
    times: list[datetime] = []
    rows: list[list[float]] = []
    for path in partitions_for_times(directory, mode, expected, "csv"):
        if not path.is_file():
            raise FileNotFoundError(f"missing expected inflow CSV partition: {path}")
        with path.open(newline="", encoding="utf-8") as stream:
            reader = csv.DictReader(stream)
            columns = [field.strip() for field in (reader.fieldnames or [])]
            if len(columns) != len(set(columns)):
                raise ValueError(f"{path}: duplicate inflow columns after trimming padding")
            reader.fieldnames = columns
            fields = set(columns)
            if fields != expected_fields:
                raise ValueError(f"{path}: expected columns {sorted(expected_fields)}, found {sorted(fields)}")
            for line_number, record in enumerate(reader, start=2):
                try:
                    times.append(parse_datetime(record["time"]))
                    row = [float(record[f"Q{point_id}"]) for point_id in point_ids]
                except (TypeError, ValueError) as exc:
                    raise ValueError(f"{path}:{line_number}: invalid time or discharge") from exc
                rows.append(row)
    if len(set(times)) != len(times):
        raise ValueError("input CSV contains duplicate timestamps")
    order = np.argsort(times)
    sorted_times = [times[index] for index in order]
    values = np.asarray(rows, dtype=np.float64)[order]
    return sorted_times, values


def write_aligned_csv(stream, fields: list[str], rows: list[list[str]], right_aligned=()) -> None:
    """Write comma-delimited fields padded for readable fixed-width display."""
    widths = [len(field) for field in fields]
    for row in rows:
        for index, value in enumerate(row):
            widths[index] = max(widths[index], len(value))
    right_aligned = set(right_aligned)
    writer = csv.writer(stream, lineterminator="\n")
    writer.writerow([
        field.ljust(widths[index]) if index < len(fields) - 1 else field
        for index, field in enumerate(fields)
    ])
    for row in rows:
        formatted = []
        for index, (field, value) in enumerate(zip(fields, row)):
            cell = value.rjust(widths[index]) if field in right_aligned else value.ljust(widths[index])
            if index == len(fields) - 1:
                cell = cell.rstrip()
            formatted.append(cell)
        writer.writerow(formatted)


def write_csv_partitions(
    directory: Path, points: list[dict], partition: str,
    times: list[datetime], values: np.ndarray,
    decimal_places: int | None = None,
) -> list[Path]:
    """Write ID-keyed CSV values, optionally using fixed decimal places."""
    directory.mkdir(parents=True, exist_ok=True)
    grouped: dict[Path, list[int]] = {}
    for index, timestamp in enumerate(times):
        grouped.setdefault(partition_path(directory, partition, timestamp, "csv"), []).append(index)
    fields = ["time", *(f"Q{point['id']}" for point in points)]
    right_aligned = set(fields[1:])
    for path, indices in grouped.items():
        rows = []
        for index in indices:
            formatted = [
                format(value, f".{decimal_places}f") if decimal_places is not None
                else format(value, ".17g")
                for value in values[index]
            ]
            rows.append([format_time(times[index]), *formatted])
        with path.open("w", newline="", encoding="utf-8") as stream:
            write_aligned_csv(stream, fields, rows, right_aligned)
    return list(grouped)


def write_netcdf_partitions(
    directory: Path, points: list[dict], partition: str,
    times: list[datetime], values: np.ndarray, interval_hours: int,
    reference_time: datetime, source_description: str,
) -> list[Path]:
    """Write self-contained CF NetCDF-4 files with interval-start time bounds."""
    directory.mkdir(parents=True, exist_ok=True)
    grouped: dict[Path, list[int]] = {}
    for index, timestamp in enumerate(times):
        grouped.setdefault(partition_path(directory, partition, timestamp, "nc"), []).append(index)
    units = f"hours since {reference_time:%Y-%m-%d %H:%M:%S}"
    for path, indices in grouped.items():
        selected_times = [times[index] for index in indices]
        selected_values = values[indices].astype(np.float32)
        with Dataset(path, "w", format="NETCDF4") as output:
            output.createDimension("time", len(indices))
            output.createDimension("point", len(points))
            output.createDimension("bounds", 2)
            time_var = output.createVariable("time", "f8", ("time",))
            bounds = output.createVariable("time_bounds", "f8", ("time", "bounds"), zlib=True, complevel=3, shuffle=True)
            time_var[:] = date2num(selected_times, units, calendar="standard")
            end_times = [value + timedelta(hours=interval_hours) for value in selected_times]
            bounds[:, 0] = date2num(selected_times, units, calendar="standard")
            bounds[:, 1] = date2num(end_times, units, calendar="standard")
            time_var.units = units
            time_var.calendar = "standard"
            time_var.bounds = "time_bounds"
            time_var.standard_name = "time"
            time_var.axis = "T"
            time_var.long_name = "beginning of represented inflow interval"
            bounds.units = units

            point_id = output.createVariable("point_id", "i4", ("point",))
            point_id[:] = [point["id"] for point in points]
            point_id.units = "1"
            name = output.createVariable("name", str, ("point",))
            for point_index, point in enumerate(points):
                name[point_index] = point["name"]
            for variable_name, key, units_name in (
                ("ix", "ix", "1-based map grid column index"),
                ("iy", "iy", "1-based map grid row index"),
            ):
                variable = output.createVariable(variable_name, "i4", ("point",))
                variable[:] = [point[key] for point in points]
                variable.units = units_name
                variable.index_origin = 1
            for variable_name, key, units_name in (
                ("lat", "lat", "degrees_north"),
                ("lon", "lon", "degrees_east"),
                ("uparea", "uparea", "km2"),
            ):
                variable = output.createVariable(variable_name, "f8", ("point",), fill_value=-9999.0)
                variable[:] = [point[key] if point[key] is not None else -9999.0 for point in points]
                variable.units = units_name
                if variable_name == "lat":
                    variable.standard_name = "latitude"
                    variable.long_name = "latitude"
                elif variable_name == "lon":
                    variable.standard_name = "longitude"
                    variable.long_name = "longitude"
            inflow = output.createVariable(
                "inflow", "f4", ("time", "point"), fill_value=-9999.0,
                zlib=True, complevel=3, shuffle=True,
            )
            inflow[:] = selected_values
            inflow.units = "m3/s"
            inflow.long_name = "mean external river discharge for each fixed interval"
            inflow.cell_methods = "time: mean"
            inflow.interval_hours = interval_hours
            inflow.timestamp_convention = "interval_start"
            output.Conventions = "CF-1.8"
            output.title = "CaMa-Flood upstream inflow dataset"
            output.source = source_description
            output.time_interval_hours = interval_hours
            output.time_semantics = "Fixed-interval mean discharge; time labels mark interval start; Q is held constant within each interval."
            output.point_metadata = "point_id maps to ix/iy (Fortran 1-based); optional metadata use _FillValue when absent."
    return list(grouped)
