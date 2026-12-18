"""Validate the local test-glb_1deg daily runoff and annual model products.

This helper checks file completeness and output interfaces. It does not assess
scientific validity or whether the short sample supports return-period analysis.
"""

from __future__ import annotations

import argparse
from datetime import date, timedelta
from pathlib import Path
import sys

from netCDF4 import Dataset, num2date


RUNOFF_BYTES = 360 * 180 * 4


def _iter_dates(first_year: int, last_year: int):
    current = date(first_year, 1, 1)
    stop = date(last_year + 1, 1, 1)
    while current < stop:
        yield current
        current += timedelta(days=1)


def check_forcing(runoff_dir: Path, first_year: int, last_year: int) -> None:
    """Require one correctly sized global daily Binary file for each date."""
    missing = []
    wrong_size = []
    for day in _iter_dates(first_year, last_year):
        path = runoff_dir / f"Roff____{day:%Y%m%d}.one"
        if not path.is_file():
            missing.append(path.name)
        elif path.stat().st_size != RUNOFF_BYTES:
            wrong_size.append(f"{path.name} ({path.stat().st_size} bytes)")
    if missing or wrong_size:
        if missing:
            print(f"[ERROR] Missing {len(missing)} daily runoff file(s): {', '.join(missing[:8])}", file=sys.stderr)
        if wrong_size:
            print(f"[ERROR] Wrong-size runoff file(s); expected {RUNOFF_BYTES} bytes: {', '.join(wrong_size[:8])}", file=sys.stderr)
        raise SystemExit(1)
    print(f"Confirmed daily Binary runoff files for {first_year}-01-01 through {last_year}-12-31 ({(date(last_year + 1, 1, 1) - date(first_year, 1, 1)).days} records).")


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
            first_stamp = stamps[0]
            last_stamp = stamps[-1]
            if (first_stamp.year, first_stamp.month, first_stamp.day) != (year, 1, 2):
                raise ValueError(f"unexpected first interval-end label: {first_stamp}")
            if (last_stamp.year, last_stamp.month, last_stamp.day) != (year + 1, 1, 1):
                raise ValueError(f"unexpected last interval-end label: {last_stamp}")
        with Dataset(restart_path) as restart:
            if "time" not in restart.variables or len(restart.variables["time"]) != 1:
                raise ValueError("Restart must contain one time record")
            for variable_name in ("rivsto", "fldsto"):
                if variable_name not in restart.variables:
                    raise ValueError(f"Restart state variable is missing: {variable_name}")
            for variable_name in ("rivsto", "fldsto"):
                if restart.variables[variable_name].shape != (1, ny, nx):
                    raise ValueError(f"unexpected {variable_name} shape: {restart.variables[variable_name].shape}")
    except (OSError, RuntimeError, ValueError, IndexError) as error:
        raise SystemExit(f"[ERROR] Invalid annual model products for {year}: {error}") from error
    print(f"Validated {output_path.name}: {expected_records} daily outflw records (m3/s), plus readable final Restart {restart_path.name}.")


def main() -> None:
    """Run one of the two focused data-contract checks."""
    parser = argparse.ArgumentParser(description=__doc__)
    subparsers = parser.add_subparsers(dest="command", required=True)
    forcing_parser = subparsers.add_parser("check-forcing", help="check daily Binary forcing coverage and sizes")
    forcing_parser.add_argument("runoff_dir", type=Path)
    forcing_parser.add_argument("first_year", type=int)
    forcing_parser.add_argument("last_year", type=int)
    output_parser = subparsers.add_parser("validate-year", help="validate annual outflw and Restart products")
    output_parser.add_argument("output", type=Path)
    output_parser.add_argument("restart", type=Path)
    output_parser.add_argument("year", type=int)
    output_parser.add_argument("nx", type=int)
    output_parser.add_argument("ny", type=int)
    args = parser.parse_args()
    if args.command == "check-forcing":
        check_forcing(args.runoff_dir, args.first_year, args.last_year)
    else:
        validate_year(args.output, args.restart, args.year, args.nx, args.ny)


if __name__ == "__main__":
    main()
