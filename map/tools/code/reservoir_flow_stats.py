"""Calculate naturalized discharge statistics at allocated reservoir cells.

Inputs are annual NetCDF ``outflw(time, lat, lon)`` grids and the GRanD map
allocation CSV. One annual grid is loaded at a time and sampled at the
allocation's one-based ``IX/IY`` cell. Annual mean discharge is the arithmetic
mean of that year's daily records. Long-term mean discharge is the equally
weighted mean of annual means, with the legacy lower bound of 1e-10 m³/s.
Annual selected peak discharge is the largest strict local peak found with
the legacy 56-day neighborhood order; the ordinary annual maximum is used
only if no such local peak exists. Thus a selected peak need not be the
absolute annual maximum, including when a maximum lies near a year boundary
or a peak is flat.

The output is ``discharge_statistics.nc``, keyed by stable GRanD ID and year,
with the selected annual peak, annual and long-term means, and finite daily
record counts. Annual filenames define year membership because interval-end
timestamps may fall on the first day of the next calendar year. Incomplete
annual series retain their finite-record count but do not receive annual mean
or peak statistics. The upstream naturalized workflow supplies validated
complete daily files; this reader does not independently require a calendar-
specific expected record count.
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
    """Select the highest strict local peak, or the annual maximum if none.

    ``peak_order`` is the number of neighboring samples on each side used by
    SciPy's strict local-maximum test (56 daily samples in the legacy method).
    Flat peaks are not strict maxima. When any local peak is found, this
    function selects the highest among those peaks, even if a larger absolute
    maximum was not identified as a local peak.
    """
    data = np.asarray(values, dtype=np.float64)
    if data.ndim != 1 or data.size == 0 or not np.all(np.isfinite(data)):
        return float("nan")
    peaks = argrelmax(data, order=peak_order)[0]
    return float(np.max(data[peaks])) if peaks.size else float(np.max(data))


def read_annual_site_values(path: Path, allocations, nx: int, ny: int) -> np.ndarray:
    """Sample one annual ``outflw`` grid at one-based allocated map cells.

    Returns float64 values with NetCDF masks, declared fill values, and values
    at or above the established 1e20 missing sentinel converted to NaN.
    Discharge is expected in m³/s.
    """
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
    """Calculate per-reservoir annual and long-term statistics.

    Each grid is released after its year's reservoir samples are reduced.
    A year receives a mean and selected peak only when every sampled daily
    value is finite; ``valid_daily_records`` still records the finite count.
    The long-term mean gives each complete annual mean equal weight rather
    than weighting years by their number of days.
    """
    allocations = read_allocations(allocation_path)
    annual_maxima = np.full((len(years), len(allocations)), np.nan, dtype=np.float64)
    annual_means = np.full_like(annual_maxima, np.nan)
    valid_counts = np.zeros(annual_maxima.shape, dtype=np.int32)
    for row, year in enumerate(years):
        path = annual_dir / f"{prefix}{year}.nc"
        if not path.is_file():
            raise FileNotFoundError(path)
        # 1. Sample the allocated cells and retain only finite complete years.
        values = read_annual_site_values(path, allocations, nx, ny)
        for column in range(len(allocations)):
            site = values[:, column]
            valid_counts[row, column] = int(np.count_nonzero(np.isfinite(site)))
            if np.all(np.isfinite(site)):
                # 2. Reduce daily discharge to annual mean and selected peak.
                annual_means[row, column] = float(np.mean(site))
                annual_maxima[row, column] = annual_peak(site, peak_order=peak_order_days)
        print(f"Read {year}: {values.shape[0]} daily records")

    # 3. Preserve equal annual weighting and the legacy low-flow floor.
    long_means = np.mean(annual_means, axis=0)
    long_means = np.where(long_means < 1.0e-10, 1.0e-10, long_means)
    return allocations, np.asarray(years, dtype=np.int32), annual_maxima, annual_means, long_means, valid_counts


def write_statistics(path: Path, years: np.ndarray, allocations, annual_maxima: np.ndarray,
                     annual_means: np.ndarray, long_means: np.ndarray,
                     valid_counts: np.ndarray) -> None:
    """Write GRanD-keyed annual statistics and their data meanings to NetCDF."""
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
    parser.add_argument("--allocation", type=Path, required=True,
                        help="GRanD allocation CSV with one-based map IX/IY cells")
    parser.add_argument("--annual-dir", type=Path, required=True,
                        help="directory containing one daily outflw NetCDF per year")
    parser.add_argument("--output", type=Path, required=True,
                        help="destination for GRanD-keyed annual statistics NetCDF")
    parser.add_argument("--start-year", type=int, required=True,
                        help="first annual filename year, inclusive")
    parser.add_argument("--end-year", type=int, required=True,
                        help="last annual filename year, inclusive")
    parser.add_argument("--nx", type=int, required=True, help="map width [cells]")
    parser.add_argument("--ny", type=int, required=True, help="map height [cells]")
    parser.add_argument("--prefix", default="o_outflw",
                        help="annual output filename prefix (default: o_outflw)")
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
