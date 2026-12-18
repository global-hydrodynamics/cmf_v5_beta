"""Check the repository Mekong runoff, map-input mapping, and annual products.

The checks verify file contracts and execution outputs. They do not establish
hydrological validity or the reliability of return-period estimates.
"""

from __future__ import annotations

import argparse
from datetime import date
from pathlib import Path

from netCDF4 import Dataset, num2date


def _year_bounds(dataset: Dataset, year: int) -> tuple[int, object, object]:
    """Validate one annual daily forcing file and return records/bounds."""
    required_dims = {"time", "latitude", "longitude", "bounds"}
    if not required_dims.issubset(dataset.dimensions):
        raise ValueError(f"missing dimensions: {sorted(required_dims - set(dataset.dimensions))}")
    expected_records = (date(year + 1, 1, 1) - date(year, 1, 1)).days
    if len(dataset.dimensions["time"]) != expected_records:
        raise ValueError(f"expected {expected_records} daily records, found {len(dataset.dimensions['time'])}")
    if len(dataset.dimensions["latitude"]) != 30 or len(dataset.dimensions["longitude"]) != 20:
        raise ValueError("runoff grid is not the expected 30 x 20 Mekong regional grid")
    runoff = dataset.variables.get("runoff")
    time = dataset.variables.get("time")
    latitude = dataset.variables.get("latitude")
    longitude = dataset.variables.get("longitude")
    if runoff is None or time is None or latitude is None or longitude is None:
        raise ValueError("runoff, time, latitude, or longitude variable is missing")
    if runoff.dimensions != ("time", "latitude", "longitude") or str(runoff.dtype) != "float32":
        raise ValueError(f"unexpected runoff contract: {runoff.dimensions}, {runoff.dtype}")
    if getattr(runoff, "units", "") != "mm day-1" or float(getattr(runoff, "missing_value", float("nan"))) != -999.0:
        raise ValueError("unexpected runoff units or missing-value convention")
    if len(latitude) != 30 or len(longitude) != 20:
        raise ValueError("coordinate arrays do not match the regional grid dimensions")
    if not getattr(time, "units", "") or getattr(time, "calendar", "") != "proleptic_gregorian":
        raise ValueError("time coordinate must use CF units and proleptic_gregorian calendar")
    bounds_name = getattr(time, "bounds", "")
    if bounds_name not in dataset.variables:
        raise ValueError("CF time-bounds variable is missing")
    bounds = dataset.variables[bounds_name]
    if bounds.dimensions != ("time", "bounds") or bounds.shape != (expected_records, 2):
        raise ValueError(f"unexpected time-bounds shape: {bounds.shape}")
    decoded = num2date(bounds[:], units=time.units, calendar=time.calendar)
    start = decoded[0, 0]
    end = decoded[-1, 1]
    if (start.year, start.month, start.day, start.hour) != (year, 1, 1, 0):
        raise ValueError(f"unexpected first time-bound: {start}")
    if (end.year, end.month, end.day, end.hour) != (year + 1, 1, 1, 0):
        raise ValueError(f"unexpected final time-bound: {end}")
    for index, pair in enumerate(decoded):
        if (pair[1] - pair[0]).total_seconds() != 86400:
            raise ValueError(f"record {index} is not a one-day runoff interval")
        if index and pair[0] != decoded[index - 1, 1]:
            raise ValueError(f"time-bound gap or overlap before record {index}")
    return expected_records, start, end


def check_forcing(runoff_dir: Path, first_year: int, last_year: int, nxin: int, nyin: int) -> None:
    """Validate annual NetCDF coverage and daily CF bounds for each year."""
    if first_year < 1979 or last_year > 2010 or first_year > last_year:
        raise SystemExit("[ERROR] Requested years must fall within the available 1979–2010 repository sample.")
    summary = []
    for year in range(first_year, last_year + 1):
        path = runoff_dir / f"runoff{year}.nc"
        if not path.is_file():
            raise SystemExit(f"[ERROR] Missing annual runoff file: {path}")
        try:
            with Dataset(path) as dataset:
                records, _, _ = _year_bounds(dataset, year)
                if len(dataset.dimensions["longitude"]) != nxin or len(dataset.dimensions["latitude"]) != nyin:
                    raise ValueError(f"runoff grid is not {nxin} x {nyin}")
        except (OSError, RuntimeError, ValueError, IndexError) as error:
            raise SystemExit(f"[ERROR] Invalid annual runoff file {path.name}: {error}") from error
        summary.append((year, records))
    total = sum(records for _, records in summary)
    print(f"Validated {len(summary)} annual repo-mek_1deg NetCDF files ({first_year}–{last_year}), {total} contiguous daily records on the 20 x 30 grid.")


def check_mapping(matrix_path: Path, nx: int, ny: int, nxin: int, nyin: int) -> None:
    """Check input-matrix arrays and dimensions for the map/runoff grids."""
    if not matrix_path.is_file():
        raise SystemExit(f"[ERROR] Missing NetCDF input matrix: {matrix_path}")
    try:
        with Dataset(matrix_path) as matrix:
            expected = {"inpn": 4, "lat": ny, "lon": nx}
            observed = {name: len(matrix.dimensions[name]) for name in expected if name in matrix.dimensions}
            if observed != expected:
                raise ValueError(f"matrix dimensions {observed}; expected {expected}")
            for name in ("inpx", "inpy", "inpa"):
                if name not in matrix.variables or matrix.variables[name].shape != (4, ny, nx):
                    raise ValueError(f"missing or mismatched matrix variable: {name}")
    except (OSError, RuntimeError, ValueError, IndexError) as error:
        raise SystemExit(f"[ERROR] Invalid NetCDF input matrix {matrix_path}: {error}") from error
    if (nxin, nyin) != (20, 30):
        raise SystemExit("[ERROR] This workflow expects the existing 20 x 30 repo-mek_1deg input grid.")
    print(f"Validated input matrix dimensions: four weights for {nx} x {ny} model cells; runoff input grid {nxin} x {nyin}.")


def validate_year(output_path: Path, restart_path: Path, year: int, nx: int, ny: int) -> None:
    """Validate a year's daily outflw and its final standard NetCDF Restart."""
    if not output_path.is_file():
        raise SystemExit(f"[ERROR] Missing annual outflw file: {output_path}")
    if not restart_path.is_file():
        raise SystemExit(f"[ERROR] Missing annual NetCDF Restart: {restart_path}")
    expected_records = (date(year + 1, 1, 1) - date(year, 1, 1)).days
    try:
        with Dataset(output_path) as output:
            if "outflw" not in output.variables or "time" not in output.variables:
                raise ValueError("outflw or time variable is missing")
            discharge = output.variables["outflw"]
            times = output.variables["time"]
            if discharge.dimensions != ("time", "lat", "lon"):
                raise ValueError(f"unexpected outflw dimensions: {discharge.dimensions}")
            if discharge.shape != (expected_records, ny, nx):
                raise ValueError(f"unexpected outflw shape {discharge.shape}; expected {(expected_records, ny, nx)}")
            if getattr(discharge, "units", "") != "m3/s":
                raise ValueError(f"unexpected outflw units: {getattr(discharge, 'units', '(missing)')}")
            if len(times) != expected_records or not getattr(times, "units", ""):
                raise ValueError("time coordinate is missing units or annual records")
            calendar = getattr(times, "calendar", "standard")
            stamps = num2date(times[:], units=times.units, calendar=calendar)
            if any((stamps[index + 1] - stamps[index]).total_seconds() != 86400 for index in range(len(stamps) - 1)):
                raise ValueError("time coordinate is not continuous at a daily interval")
            if (stamps[0].year, stamps[0].month, stamps[0].day) != (year, 1, 2):
                raise ValueError(f"unexpected first interval-end label: {stamps[0]}")
            if (stamps[-1].year, stamps[-1].month, stamps[-1].day) != (year + 1, 1, 1):
                raise ValueError(f"unexpected last interval-end label: {stamps[-1]}")
        with Dataset(restart_path) as restart:
            if "time" not in restart.variables or len(restart.variables["time"]) != 1:
                raise ValueError("Restart must contain one time record")
            restart_time = restart.variables["time"]
            if not getattr(restart_time, "units", ""):
                raise ValueError("Restart time coordinate has no units")
            restart_calendar = getattr(restart_time, "calendar", "standard")
            restart_stamp = num2date(restart_time[:], units=restart_time.units, calendar=restart_calendar)[0]
            if (restart_stamp.year, restart_stamp.month, restart_stamp.day, restart_stamp.hour) != (year + 1, 1, 1, 0):
                raise ValueError(f"Restart time is not the following January 1 at 00:00: {restart_stamp}")
            for variable_name in ("rivsto", "fldsto"):
                if variable_name not in restart.variables:
                    raise ValueError(f"Restart state variable is missing: {variable_name}")
                if restart.variables[variable_name].shape != (1, ny, nx):
                    raise ValueError(f"unexpected {variable_name} shape: {restart.variables[variable_name].shape}")
    except (OSError, RuntimeError, ValueError, IndexError) as error:
        raise SystemExit(f"[ERROR] Invalid annual model products for {year}: {error}") from error
    print(f"Validated {output_path.name}: {expected_records} daily outflw records (m3/s), plus readable final Restart {restart_path.name}.")


def main() -> None:
    """Run a focused forcing, mapping, or output-contract check."""
    parser = argparse.ArgumentParser(description=__doc__)
    subparsers = parser.add_subparsers(dest="command", required=True)
    forcing_parser = subparsers.add_parser("check-forcing", help="check annual NetCDF forcing and CF daily bounds")
    forcing_parser.add_argument("runoff_dir", type=Path)
    forcing_parser.add_argument("first_year", type=int)
    forcing_parser.add_argument("last_year", type=int)
    forcing_parser.add_argument("nxin", type=int)
    forcing_parser.add_argument("nyin", type=int)
    matrix_parser = subparsers.add_parser("check-mapping", help="check map input matrix dimensions")
    matrix_parser.add_argument("matrix", type=Path)
    matrix_parser.add_argument("nx", type=int)
    matrix_parser.add_argument("ny", type=int)
    matrix_parser.add_argument("nxin", type=int)
    matrix_parser.add_argument("nyin", type=int)
    output_parser = subparsers.add_parser("validate-year", help="validate annual outflw and Restart products")
    output_parser.add_argument("output", type=Path)
    output_parser.add_argument("restart", type=Path)
    output_parser.add_argument("year", type=int)
    output_parser.add_argument("nx", type=int)
    output_parser.add_argument("ny", type=int)
    args = parser.parse_args()
    if args.command == "check-forcing":
        check_forcing(args.runoff_dir, args.first_year, args.last_year, args.nxin, args.nyin)
    elif args.command == "check-mapping":
        check_mapping(args.matrix, args.nx, args.ny, args.nxin, args.nyin)
    else:
        validate_year(args.output, args.restart, args.year, args.nx, args.ny)


if __name__ == "__main__":
    main()
