"""Extract annual discharge statistics from NetCDF naturalized-flow outputs.

Inputs: annual `outflw(time, lat, lon)` files and the map river-allocation CSV.
Output: a GRanD-ID-keyed NetCDF with annual local peaks, annual means, long-term
means, and valid daily-record counts.
Workflow:
    1. Read one annual grid file at a time and sample one-based IX/IY cells.
    2. Select the legacy 56-day-order local peak, falling back to annual max.
    3. Write keyed statistics with explicit units and missing-value metadata.
Annual filenames define year membership; interval-end timestamps are not
reassigned by calendar year.
"""

from __future__ import annotations

import argparse
import os
from pathlib import Path
import tempfile

import netCDF4
import numpy as np
from scipy.signal import argrelmax

from reservoir_common import read_allocations


def annual_peak(values: np.ndarray, peak_order: int = 56) -> float:
    """Match the legacy strict local-peak selection, including its fallback."""
    data = np.asarray(values, dtype=np.float64)
    if data.ndim != 1 or data.size == 0 or not np.all(np.isfinite(data)):
        return float("nan")
    peaks = argrelmax(data, order=peak_order)[0]
    return float(np.max(data[peaks])) if peaks.size else float(np.max(data))


def read_annual_site_values(path: Path, allocations, nx: int, ny: int) -> np.ndarray:
    """Read one annual NetCDF outflw file at the one-based allocation cells."""
    with netCDF4.Dataset(path) as dataset:
        if "outflw" not in dataset.variables:
            raise ValueError(f"{path}: missing NetCDF variable 'outflw'")
        variable = dataset.variables["outflw"]
        if variable.ndim != 3 or variable.shape[1:] != (ny, nx):
            raise ValueError(f"{path}: expected outflw(time, {ny}, {nx}), got {variable.shape}")
        if getattr(variable, "units", "") not in ("", "m3/s"):
            raise ValueError(f"{path}: expected outflw units m3/s, got {variable.units!r}")
        values = np.ma.asarray(variable[:])
        result = np.empty((values.shape[0], len(allocations)), dtype=np.float64)
        for column, allocation in enumerate(allocations):
            x, y = allocation.ix - 1, allocation.iy - 1
            if x >= nx or y >= ny:
                raise ValueError(f"{path}: GRanD ID {allocation.grand_id} index is outside {nx}x{ny}")
            site = np.ma.asarray(values[:, y, x])
            site_data = np.asarray(site.filled(np.nan), dtype=np.float64)
            fill_value = getattr(variable, "_FillValue", None)
            if fill_value is not None:
                site_data[np.isclose(site_data, float(fill_value), rtol=0.0, atol=0.0)] = np.nan
            site_data[site_data >= 1.0e20] = np.nan
            result[:, column] = site_data
        return result


def build_statistics(years: list[int], allocation_path: Path, annual_dir: Path,
                     nx: int, ny: int, prefix: str, peak_order_days: int):
    """Calculate site statistics one annual grid at a time to bound memory."""
    allocations = read_allocations(allocation_path)
    annual_maxima = np.full((len(years), len(allocations)), np.nan, dtype=np.float64)
    annual_means = np.full_like(annual_maxima, np.nan)
    valid_counts = np.zeros(annual_maxima.shape, dtype=np.int32)
    for row, year in enumerate(years):
        path = annual_dir / f"{prefix}{year}.nc"
        if not path.is_file():
            raise FileNotFoundError(path)
        values = read_annual_site_values(path, allocations, nx, ny)
        for column in range(len(allocations)):
            site = values[:, column]
            valid_counts[row, column] = int(np.count_nonzero(np.isfinite(site)))
            if np.all(np.isfinite(site)):
                annual_means[row, column] = float(np.mean(site))
                annual_maxima[row, column] = annual_peak(site, peak_order=peak_order_days)
        print(f"Read {year}: {values.shape[0]} daily records")

    long_means = np.mean(annual_means, axis=0)
    long_means = np.where(long_means < 1.0e-10, 1.0e-10, long_means)
    return allocations, np.asarray(years, dtype=np.int32), annual_maxima, annual_means, long_means, valid_counts


def write_statistics(path: Path, years: np.ndarray, allocations, annual_maxima: np.ndarray,
                     annual_means: np.ndarray, long_means: np.ndarray,
                     valid_counts: np.ndarray) -> None:
    """Write keyed intermediate statistics with explicit IDs, years, and units."""
    path.parent.mkdir(parents=True, exist_ok=True)
    descriptor, temporary_name = tempfile.mkstemp(prefix=f".{path.name}.", suffix=".tmp", dir=path.parent)
    os.close(descriptor)
    temporary_path = Path(temporary_name)
    try:
        with netCDF4.Dataset(temporary_path, "w", format="NETCDF4") as dataset:
            dataset.createDimension("reservoir", len(allocations))
            dataset.createDimension("year", years.size)
            dataset.Conventions = "CF-1.8"
            dataset.title = "CaMa-Flood reservoir-site naturalized discharge statistics"
            dataset.source = "Annual interval-end outflw NetCDF files; year assigned by annual file"
            ids = dataset.createVariable("grand_id", "i4", ("reservoir",))
            ids.long_name = "GRanD reservoir identifier"
            ids[:] = [item.grand_id for item in allocations]
            year_variable = dataset.createVariable("year", "i4", ("year",))
            year_variable.long_name = "simulation year from annual output filename"
            year_variable[:] = years
            annual_max = dataset.createVariable(
                "annual_max_discharge", "f8", ("reservoir", "year"),
                fill_value=1.0e20, zlib=True, complevel=4,
            )
            annual_max.long_name = "annual selected local-peak discharge or annual maximum fallback"
            annual_max.units = "m3 s-1"
            annual_max[:] = _filled(annual_maxima.T)
            annual_mean = dataset.createVariable(
                "annual_mean_discharge", "f8", ("reservoir", "year"),
                fill_value=1.0e20, zlib=True, complevel=4,
            )
            annual_mean.long_name = "annual mean daily discharge"
            annual_mean.units = "m3 s-1"
            annual_mean[:] = _filled(annual_means.T)
            long_mean = dataset.createVariable(
                "long_term_mean_discharge", "f8", ("reservoir",),
                fill_value=1.0e20, zlib=True, complevel=4,
            )
            long_mean.long_name = "unweighted mean of annual mean daily discharges, floored at 1e-10"
            long_mean.units = "m3 s-1"
            long_mean[:] = _filled(long_means)
            counts = dataset.createVariable("valid_daily_records", "i4", ("reservoir", "year"))
            counts.long_name = "number of finite daily discharge values at the allocated cell"
            counts[:] = valid_counts.T
        os.replace(temporary_path, path)
    finally:
        if temporary_path.exists():
            temporary_path.unlink()


def _filled(values: np.ndarray) -> np.ndarray:
    data = np.asarray(values, dtype=np.float64)
    return np.where(np.isfinite(data), data, 1.0e20)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--allocation", type=Path, required=True)
    parser.add_argument("--annual-dir", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--start-year", type=int, required=True)
    parser.add_argument("--end-year", type=int, required=True)
    parser.add_argument("--nx", type=int, required=True)
    parser.add_argument("--ny", type=int, required=True)
    parser.add_argument("--prefix", default="o_outflw")
    parser.add_argument("--peak-order-days", type=int, default=56,
                        help="Strict local-peak order in days; legacy default is 56.")
    args = parser.parse_args()
    if args.end_year < args.start_year:
        parser.error("--end-year must be >= --start-year")
    if args.peak_order_days < 1:
        parser.error("--peak-order-days must be positive")
    allocations, years, annual_maxima, annual_means, long_means, valid_counts = build_statistics(
        list(range(args.start_year, args.end_year + 1)), args.allocation, args.annual_dir,
        args.nx, args.ny, args.prefix, args.peak_order_days,
    )
    write_statistics(args.output, years, allocations, annual_maxima, annual_means,
                     long_means, valid_counts)
    print(f"Wrote {len(allocations)} reservoirs × {len(years)} years: {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
