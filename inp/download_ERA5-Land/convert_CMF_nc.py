#!/usr/bin/env python3
#==========================================================
# Convert downloaded ERA5-Land NetCDF files to CaMa-Flood
# runoff forcing NetCDF files.
#
# Input file unit:
#   daily   -> read ERA5-Land_runoff_YYYYMMDD.nc
#   monthly -> read ERA5-Land_runoff_YYYYMM.nc
#
# Output:
#   Caller-selected file, e.g. runoff_YYYYMMDD.nc, runoff_YYYYMM.nc or runoff_YYYY.nc
#
# Main processing:
#   1. Read downloaded ERA5-Land NetCDF files.
#   2. Convert accumulated runoff [m] to timestep runoff [mm].
#   3. Merge files over the requested period.
#   4. Write a CaMa-Flood-friendly NetCDF file.
#
# Notes:
#   - ERA5-Land runoff is an accumulated variable in metres.
#   - Output runoff is mm per input timestep, not a rate or a daily mean.
#   - Accumulation differences follow the ERA5-Land daily forecast cycle.
#   - Output time labels are CaMa-Flood interval starts, shifted from source
#     valid times only after the interval runoff amounts have been calculated.
#   - Longitude is kept as stored in the downloaded NetCDF files.
#==========================================================

from __future__ import annotations

import argparse
import calendar
import sys
from datetime import date, timedelta
from pathlib import Path
from typing import Iterable

import numpy as np
import pandas as pd
import xarray as xr


COMMON_RUNOFF_NAMES = [
    "runoff",
    "ro",
    "total_runoff",
    "surface_runoff",
    "sro",
    "sub_surface_runoff",
    "ssro",
]


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Convert ERA5-Land accumulated runoff NetCDF files to CaMa-Flood forcing."
    )

    parser.add_argument("--start", required=True, help="Start date, inclusive: YYYY-MM-DD")
    parser.add_argument("--end", required=True, help="End date, inclusive: YYYY-MM-DD")
    parser.add_argument("--indir", type=Path, required=True, help="Input directory")
    parser.add_argument("--out", type=Path, required=True, help="Output NetCDF file")

    parser.add_argument(
        "--input-file-unit",
        choices=["daily", "monthly"],
        default="daily",
        help="Downloaded input file unit. Default: daily.",
    )
    parser.add_argument(
        "--input-pattern",
        default=None,
        help=(
            "Input filename pattern using strftime syntax. "
            "Default is ERA5-Land_runoff_%%Y%%m%%d.nc for daily, "
            "and ERA5-Land_runoff_%%Y%%m.nc for monthly."
        ),
    )

    parser.add_argument("--input-variable", default="runoff", help="Input variable name. Default: runoff")
    parser.add_argument("--output-variable", default="runoff", help="Output variable name. Default: runoff")
    parser.add_argument("--timestep-hours", type=int, default=24, help="Forcing timestep in hours. Default: 24.")
    parser.add_argument("--fill-value", type=float, default=1.0e20, help="Output _FillValue. Default: 1.0e20.")
    parser.add_argument(
        "--lat-order",
        choices=["NtoS", "StoN", "keep"],
        default="NtoS",
        help="Latitude order in output. Default: NtoS.",
    )
    parser.add_argument("--require-complete-days", action="store_true", help="Require exactly one record at each expected timestep from 00 UTC through the final day.")
    parser.add_argument("--overwrite", action="store_true", help="Overwrite output file.")
    parser.add_argument("--dry-run", action="store_true", help="List input files and exit.")

    return parser.parse_args()


def parse_date(value: str) -> date:
    return date.fromisoformat(value)


def date_range(start: date, end: date) -> Iterable[date]:
    cur = start
    while cur <= end:
        yield cur
        cur += timedelta(days=1)


def month_range(start: date, end: date) -> Iterable[date]:
    cur = date(start.year, start.month, 1)
    last = date(end.year, end.month, 1)

    while cur <= last:
        yield cur
        if cur.month == 12:
            cur = date(cur.year + 1, 1, 1)
        else:
            cur = date(cur.year, cur.month + 1, 1)


def default_pattern(input_file_unit: str) -> str:
    if input_file_unit == "daily":
        return "ERA5-Land_runoff_%Y%m%d.nc"
    if input_file_unit == "monthly":
        return "ERA5-Land_runoff_%Y%m.nc"
    raise ValueError(input_file_unit)


def input_files(indir: Path, pattern: str, input_file_unit: str, start: date, end: date) -> list[Path]:
    files: list[Path] = []
    missing: list[Path] = []

    if input_file_unit == "daily":
        for d in date_range(start, end):
            path = indir / d.strftime(pattern)
            if path.exists():
                files.append(path)
            else:
                missing.append(path)

    elif input_file_unit == "monthly":
        for d in month_range(start, end):
            path = indir / d.strftime(pattern)
            if path.exists():
                files.append(path)
            else:
                missing.append(path)

    else:
        raise ValueError(input_file_unit)

    if missing:
        text = "\n".join(str(p) for p in missing[:20])
        more = "" if len(missing) <= 20 else f"\n... and {len(missing) - 20} more"
        raise FileNotFoundError(f"Missing input files:\n{text}{more}")

    return files


def standardize_coords(ds: xr.Dataset) -> xr.Dataset:
    rename = {}

    if "valid_time" in ds.coords and "time" not in ds.coords:
        rename["valid_time"] = "time"
    if "latitude" in ds.coords and "lat" not in ds.coords:
        rename["latitude"] = "lat"
    if "longitude" in ds.coords and "lon" not in ds.coords:
        rename["longitude"] = "lon"

    if rename:
        ds = ds.rename(rename)

    for dim in ["expver", "number"]:
        if dim in ds.dims and ds.sizes[dim] == 1:
            ds = ds.isel({dim: 0}, drop=True)

    return ds


def open_inputs(files: list[Path]) -> xr.Dataset:
    datasets = []

    for path in files:
        ds = xr.open_dataset(path)
        ds = standardize_coords(ds)
        datasets.append(ds)

    if len(datasets) == 1:
        ds_all = datasets[0]
    else:
        ds_all = xr.concat(datasets, dim="time", data_vars="minimal", coords="minimal", compat="override")

    if "time" in ds_all.coords:
        ds_all = ds_all.sortby("time")
        times = pd.DatetimeIndex(pd.to_datetime(ds_all["time"].values))
        if times.has_duplicates:
            raise ValueError("Input files contain duplicate time records.")

    return ds_all


def find_variable(ds: xr.Dataset, requested: str) -> str:
    if requested in ds.data_vars:
        return requested

    for name in COMMON_RUNOFF_NAMES:
        if name in ds.data_vars:
            return name

    for name, da in ds.data_vars.items():
        long_name = str(da.attrs.get("long_name", "")).lower()
        short_name = str(da.attrs.get("GRIB_shortName", "")).lower()
        standard_name = str(da.attrs.get("standard_name", "")).lower()

        if "runoff" in long_name or "runoff" in standard_name or short_name in {"ro", "sro", "ssro"}:
            return name

    raise KeyError(f"Could not find runoff variable. Available variables: {list(ds.data_vars)}")


def normalize_latitude(ds: xr.Dataset, mode: str) -> xr.Dataset:
    if mode == "keep" or "lat" not in ds.coords:
        return ds
    if mode == "NtoS":
        return ds.sortby("lat", ascending=False)
    if mode == "StoN":
        return ds.sortby("lat", ascending=True)
    raise ValueError(mode)


def accumulated_to_increments(
    da: xr.DataArray,
    timestep_hours: int,
    required_start: np.datetime64 | None = None,
    required_end: np.datetime64 | None = None,
) -> xr.DataArray:
    """Convert ERA5-Land forecast accumulations [m] to interval increments [m].

    ERA5-Land accumulation resets at 00 UTC. A record at the first forecast
    step (``timestep_hours`` UTC) is measured from the cycle's zero baseline.
    Other subdaily records are differenced from the exact preceding timestep;
    in particular, 00 UTC is differenced from the previous day's final cycle
    value. Missing predecessor records are an error rather than an implicit
    zero or a fallback to the full accumulated value. Daily records at 00 UTC
    retain the preceding 24-hour accumulation unchanged.
    """
    if "time" not in da.dims:
        raise ValueError("Input runoff variable must have a time dimension.")
    if timestep_hours < 1 or 24 % timestep_hours != 0:
        raise ValueError("timestep_hours must divide 24 exactly.")

    if timestep_hours == 24:
        return da.copy(deep=False)

    times = pd.DatetimeIndex(pd.to_datetime(da["time"].values))
    if times.has_duplicates:
        raise ValueError("Input runoff contains duplicate time records.")
    if not times.is_monotonic_increasing:
        raise ValueError("Input runoff time records must be increasing.")

    cycle_first = times.hour == timestep_hours
    previous_indices = times.get_indexer(times - pd.Timedelta(hours=timestep_hours))
    missing_previous = (~cycle_first) & (previous_indices < 0)
    required = np.ones(len(times), dtype=bool)
    if required_start is not None:
        required &= times >= pd.Timestamp(required_start)
    if required_end is not None:
        required &= times < pd.Timestamp(required_end)
    missing_required = missing_previous & required
    if missing_required.any():
        missing_times = ", ".join(str(value) for value in times[missing_required][:5])
        raise ValueError(
            "Missing preceding ERA5-Land accumulation record(s) needed for "
            f"{timestep_hours}-hour differencing at: {missing_times}. "
            "Download the preceding timestep; no value was synthesized."
        )

    previous = da.isel(time=np.maximum(previous_indices, 0)).assign_coords(time=da["time"])
    first_step = xr.DataArray(cycle_first, dims=("time",), coords={"time": da["time"]})
    return xr.where(first_step, da, da - previous)


def build_output_dataset(ds_raw: xr.Dataset, args: argparse.Namespace, start: date, end: date) -> xr.Dataset:
    varname = find_variable(ds_raw, args.input_variable)
    runoff_acc_m = ds_raw[varname]

    start_dt = np.datetime64(start.isoformat())
    end_dt = np.datetime64((end + timedelta(days=1)).isoformat())
    source_start = start_dt + np.timedelta64(args.timestep_hours, "h")
    source_end_inclusive = end_dt
    runoff_inc_m = accumulated_to_increments(
        runoff_acc_m,
        args.timestep_hours,
        required_start=source_start,
        required_end=source_end_inclusive + np.timedelta64(1, "ns"),
    )

    runoff_mm = runoff_inc_m * 1000.0
    runoff_mm.name = args.output_variable
    # ERA5-Land labels an accumulation at its interval end; CaMa-Flood reads
    # forcing at the interval start, so shift labels after differencing values.
    source_times = pd.DatetimeIndex(pd.to_datetime(runoff_mm["time"].values))
    runoff_mm = runoff_mm.assign_coords(
        time=source_times - pd.Timedelta(hours=args.timestep_hours)
    )
    runoff_mm = runoff_mm.sel(time=(runoff_mm["time"] >= start_dt) & (runoff_mm["time"] < end_dt))
    output_times = pd.DatetimeIndex(pd.to_datetime(runoff_mm["time"].values))
    bounds = np.column_stack((
        output_times.values,
        (output_times + pd.Timedelta(hours=args.timestep_hours)).values,
    ))
    runoff_mm.attrs = {
        "long_name": "runoff accumulated over each input timestep",
        "units": "mm",
        "description": f"ERA5-Land runoff converted from accumulated metres to mm per {args.timestep_hours}-hour timestep",
        "cell_methods": "time: sum",
        "time_step_hours": args.timestep_hours,
        "source_variable": varname,
        "source_units": str(ds_raw[varname].attrs.get("units", "m")),
    }

    out = runoff_mm.to_dataset()
    out["time_bounds"] = xr.DataArray(
        bounds,
        dims=("time", "bounds"),
        coords={"time": runoff_mm["time"], "bounds": [0, 1]},
        attrs={"long_name": "runoff accumulation interval bounds"},
    )
    out = normalize_latitude(out, args.lat_order)

    for name, role, units, axis in (
        ("lon", "longitude", "degrees_east", "X"),
        ("lat", "latitude", "degrees_north", "Y"),
    ):
        if name in out.coords:
            out[name].attrs.setdefault("units", units)
            out[name].attrs.setdefault("standard_name", role)
            out[name].attrs.setdefault("long_name", role)
            out[name].attrs.setdefault("axis", axis)

    if "time" in out.coords:
        out["time"].attrs.update({
            "standard_name": "time",
            "long_name": "start time of runoff accumulation interval",
            "axis": "T",
            "bounds": "time_bounds",
            "description": "UTC start time of each runoff input interval",
        })

    out.attrs.update({
        "title": "ERA5-Land runoff forcing for CaMa-Flood",
        "source_dataset": "reanalysis-era5-land",
        "processing": "Differenced source accumulations by ERA5-Land forecast valid time, then shifted labels to CaMa-Flood interval starts.",
        "source_time_semantics": "ERA5-Land accumulation valid time is the interval end.",
        "output_time_semantics": "CaMa-Flood time coordinate is the interval start; bounds are half-open [start, end).",
        "period_start": start.isoformat(),
        "period_end": end.isoformat(),
        "input_file_unit": args.input_file_unit,
        "input_pattern": args.input_pattern,
        "Conventions": "CF-1.8",
    })

    return out


def save_output(ds: xr.Dataset, path: Path, varname: str, fill_value: float, overwrite: bool) -> None:
    if path.exists() and not overwrite:
        raise FileExistsError(f"Output file already exists: {path}. Use --overwrite to replace it.")

    path.parent.mkdir(parents=True, exist_ok=True)

    fill = np.float32(fill_value)
    # Daily differencing may move time last in xarray; keep the CaMa-Flood file layout explicit.
    ds[varname] = ds[varname].transpose("time", "lat", "lon").astype("float32")
    ds[varname].attrs["missing_value"] = fill
    ds["time_bounds"] = ds["time_bounds"].transpose("time", "bounds")

    encoding = {
        varname: {
            "dtype": "float32",
            "zlib": True,
            "complevel": 3,
            "shuffle": True,
            "_FillValue": fill,
        },
        "time": {
            "units": "hours since 1970-01-01 00:00:00",
            "calendar": "proleptic_gregorian",
        },
        "time_bounds": {
            "units": "hours since 1970-01-01 00:00:00",
            "calendar": "proleptic_gregorian",
        },
    }

    ds.to_netcdf(path, encoding=encoding)


def main() -> int:
    args = parse_args()

    try:
        start = parse_date(args.start)
        end = parse_date(args.end)

        if end < start:
            raise ValueError("--end is earlier than --start")

        if args.timestep_hours < 1 or 24 % args.timestep_hours != 0:
            raise ValueError("--timestep-hours must divide 24 exactly.")

        if args.input_pattern is None:
            args.input_pattern = default_pattern(args.input_file_unit)

        input_start = start + timedelta(days=1) if args.timestep_hours == 24 else start
        input_end = end + timedelta(days=1)
        files = input_files(args.indir, args.input_pattern, args.input_file_unit, input_start, input_end)

        print("[INFO] convert_CMF_nc.py")
        print(f"[INFO] Period          : {start} to {end}")
        print(f"[INFO] Source valid time: {input_start} to {input_end} inclusive; converted labels cover the requested interval starts.")
        print(f"[INFO] Input directory : {args.indir}")
        print(f"[INFO] Input file unit : {args.input_file_unit}")
        print(f"[INFO] Input pattern   : {args.input_pattern}")
        print(f"[INFO] Output          : {args.out}")
        print(f"[INFO] Input files     : {len(files)}")
        print(f"[INFO] Timestep hours  : {args.timestep_hours}")
        print(f"[INFO] Variable        : {args.input_variable} -> {args.output_variable}")

        if args.dry_run:
            print("[INFO] Dry run. Input files:")
            for path in files:
                print(path)
            return 0

        ds_raw = open_inputs(files)
        ds_out = build_output_dataset(ds_raw, args, start, end)
        if args.require_complete_days:
            expected = pd.date_range(start.isoformat(), (end + timedelta(days=1)).isoformat(),
                                     freq=f"{args.timestep_hours}h", inclusive="left")
            actual = pd.DatetimeIndex(ds_out["time"].values)
            if not actual.equals(expected):
                raise ValueError("Incomplete or duplicate daily time records: expected each timestep "
                                 "exactly once from 00 UTC; no records are padded or synthesized.")

        save_output(
            ds_out,
            args.out,
            varname=args.output_variable,
            fill_value=args.fill_value,
            overwrite=args.overwrite,
        )

        print(f"[INFO] Wrote: {args.out}")
        print(f"[INFO] Output dimensions: {dict(ds_out.sizes)}")

        return 0

    except Exception as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
