#!/usr/bin/env python3
"""Convert the archived GRSAD monthly area series to a compact NetCDF dataset.

Inputs: GRSAD.tar.gz containing GRSAD/GRSAD_timeseries/*_intp.
Calculation: preserve the source reservoir IDs, monthly labels, Float64 values,
and blank-value masks; no unit or time-interval conversion is performed.
Output: GRSAD.nc with reservoir and time dimensions.
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import io
import tarfile
import tempfile
from pathlib import Path

import netCDF4
import numpy as np


SOURCE_COLUMNS = {
    "cloud_pct": ("2cloud_pct", "Contamination percentage; observed local values are 0–1, interpretation unresolved.", ""),
    "water_enh": ("3water_enh", "Interpolated enhanced area; source README identifies this as the final area time series.", "km2"),
    "water_noenh": ("4water_noenh", "Interpolated raw area.", "km2"),
    "water_enh_raw": ("5water_enh_raw", "Enhanced area before monthly interpolation.", "km2"),
    "water_noenh_raw": ("6water_noenh_raw", "Raw area extracted from the source surface-water product.", "km2"),
}
DATE_UNITS = "days since 1984-03-01 00:00:00"
DATE_CALENDAR = "standard"


def read_series(stream: io.TextIOBase) -> tuple[list[str], dict[str, list[float]]]:
    rows = csv.DictReader(stream, delimiter="\t")
    source_names = rows.fieldnames
    expected = ["1month", *(item[0] for item in SOURCE_COLUMNS.values())]
    if source_names != expected:
        raise ValueError(f"unexpected GRSAD columns: {source_names!r}")
    dates: list[str] = []
    values = {name: [] for name in SOURCE_COLUMNS}
    for row in rows:
        date_text = row["1month"]
        dt.date.fromisoformat(date_text)
        dates.append(date_text)
        for variable, (source_name, _, _) in SOURCE_COLUMNS.items():
            value = row[source_name].strip()
            values[variable].append(np.nan if not value else float(value))
    return dates, values


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path, help="GRSAD source tar.gz")
    parser.add_argument("output", type=Path, help="Output NetCDF path")
    args = parser.parse_args()
    if not args.archive.is_file():
        parser.error(f"source archive not found: {args.archive}")

    members: list[tuple[int, tarfile.TarInfo]] = []
    with tarfile.open(args.archive, "r:gz") as archive:
        for member in archive.getmembers():
            path = Path(member.name)
            if member.isfile() and path.parent.name == "GRSAD_timeseries" and path.name.endswith("_intp"):
                try:
                    reservoir_id = int(path.name[:-5])
                except ValueError as error:
                    raise ValueError(f"non-numeric GRSAD member name: {member.name}") from error
                members.append((reservoir_id, member))
    members.sort(key=lambda item: item[0])
    if not members or len({item[0] for item in members}) != len(members):
        raise ValueError("archive must contain uniquely named GRSAD reservoir series")

    args.output.parent.mkdir(parents=True, exist_ok=True)
    with tarfile.open(args.archive, "r:gz") as archive:
        stream = archive.extractfile(members[0][1])
        if stream is None:
            raise ValueError(f"cannot read archive member: {members[0][1].name}")
        with io.TextIOWrapper(stream, encoding="utf-8-sig", newline="") as text:
            dates, _ = read_series(text)
    with tempfile.NamedTemporaryFile(prefix=f".{args.output.name}.", suffix=".tmp", dir=args.output.parent, delete=False) as tmp:
        temporary = Path(tmp.name)
    try:
        with tarfile.open(args.archive, "r:gz") as archive, netCDF4.Dataset(temporary, "w", format="NETCDF4") as dataset:
            dataset.createDimension("reservoir", len(members))
            dataset.createDimension("time", len(dates))
            time = dataset.createVariable("time", "i4", ("time",))
            time.standard_name = "time"
            time.long_name = "Source monthly date label"
            time.units = DATE_UNITS
            time.calendar = DATE_CALENDAR
            time.axis = "T"
            time[:] = netCDF4.date2num(
                [dt.datetime.combine(dt.date.fromisoformat(value), dt.time()) for value in dates],
                DATE_UNITS, calendar=DATE_CALENDAR,
            )
            grand_id = dataset.createVariable("grand_id", "i4", ("reservoir",))
            grand_id.long_name = "GRanD reservoir identifier"
            grand_id.cf_role = "timeseries_id"
            for name, (_, long_name, units) in SOURCE_COLUMNS.items():
                variable = dataset.createVariable(name, "f8", ("reservoir", "time"),
                                                  zlib=True, complevel=4, shuffle=True,
                                                  fill_value=np.float64(9.969209968386869e36))
                variable.long_name = long_name
                variable.source_column_name = SOURCE_COLUMNS[name][0]
                if units:
                    variable.units = units
            for index, (reservoir_id, member) in enumerate(members):
                stream = archive.extractfile(member)
                if stream is None:
                    raise ValueError(f"cannot read archive member: {member.name}")
                with io.TextIOWrapper(stream, encoding="utf-8-sig", newline="") as text:
                    file_dates, values = read_series(text)
                if file_dates != dates:
                    raise ValueError(f"monthly labels differ in {member.name}")
                grand_id[index] = reservoir_id
                for name, values_for_reservoir in values.items():
                    data = np.asarray(values_for_reservoir, dtype=np.float64)
                    dataset.variables[name][index, :] = np.ma.masked_invalid(data)
            dataset.Conventions = "CF-1.10"
            dataset.title = "GRSAD monthly reservoir surface-water area series"
            dataset.source = "Locally supplied GRSAD time-series edition; see GRSAD/README_GRSAD_area_time_series.txt in the source archive."
            dataset.source_archive = args.archive.name
            dataset.history = "Converted from source tab-separated series without value, date-label, or unit conversion."
            dataset.comment = (
                "The local tree contains 7,246 files and ISO date labels, unlike the source README inventory/date description. "
                "The exact local edition is not independently matched. cloud_pct values are preserved as supplied; "
                "their scale interpretation is unresolved. Monthly date labels do not assert interval bounds or averaging semantics."
            )
        temporary.chmod(0o644)
        temporary.replace(args.output)
    except Exception:
        temporary.unlink(missing_ok=True)
        raise
    print(f"Converted {len(members)} reservoirs × {len(dates)} monthly labels from {args.archive} to {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
