"""Estimate reservoir conservation and flood-control storage capacities.

Inputs are the map allocation CSV and the standard ``GRSAD.nc`` and
``ReGeom.nc`` datasets. For each allocated GRanD ID, the workflow takes the
75th percentile of complete enhanced GRSAD water-area observations after the
legacy repeated-value filter, scales that area to the ReGeom curve's maximum
area, interpolates the ReGeom area–storage curve, then scales the interpolated
storage to the GRanD total capacity. The scaled storage is an empirical proxy
for conservation storage, not an observed operational threshold; flood-control
capacity is total capacity minus that estimate.

The header-first CSV records observed and scaled area, flood and total storage,
method, fallback reason, and whether duplicate curve areas required a small
in-memory interpolation-coordinate adjustment. Source NetCDF values and files
are never modified. Invalid or unavailable estimates retain negative storage
sentinels for the parameter-assembly stage, where the established 37%-of-total
fallback is applied.
"""

from __future__ import annotations

import argparse
from pathlib import Path

import netCDF4
import numpy as np

from reservoir_common import csv_number, read_allocations, write_csv_atomic


FIELDS = (
    "GRAND_ID", "ObservedArea75_km2", "ScaledArea75_km2",
    "FloodStorage_mcm", "TotalStorage_mcm", "Method", "FallbackReason",
    "RepeatedAreaRegularized",
)
REGEOM_AREA_RESOLUTION_KM2 = 0.01
AREA_PERTURBATION_FRACTION = 1.0e-6
STORAGE_MISSING_GRSAD = -998.0
STORAGE_INVALID_GRSAD = -997.0
STORAGE_MISSING_REGEOM = -996.0
STORAGE_INVALID_REGEOM = -999.0


def regularize_repeated_areas(areas: np.ndarray, storages: np.ndarray,
                              area_resolution_km2: float = REGEOM_AREA_RESOLUTION_KM2,
                              perturbation_fraction: float = AREA_PERTURBATION_FRACTION):
    """Build a strictly increasing in-memory area coordinate for interpolation.

    Finite-resolution ReGeom curves can contain multiple source rows with the
    same area but different depths and storage. Such repeated x-coordinates do
    not define a unique area-to-storage interpolation. The estimator therefore
    perturbs only a temporary area coordinate by a very small amount; source
    rows, storage values, and row order remain unchanged. The adjustment span
    is one millionth (by default) of the smaller of the source 0.01 km²
    precision and the neighboring distinct-area spacing. Storage-increase
    weights determine positions within a repeated group, with a small row-order
    component resolving equal-storage rows. Lower and upper boundary groups
    retain their original endpoint area, and no point crosses a neighbor.
    """
    source_areas = np.asarray(areas, dtype=np.float64)
    source_storage = np.asarray(storages, dtype=np.float64)
    if source_areas.ndim != 1 or source_storage.shape != source_areas.shape:
        raise ValueError("area and storage curves must be equal-length one-dimensional arrays")
    if source_areas.size < 2 or not np.all(np.isfinite(source_areas)) or not np.all(np.isfinite(source_storage)):
        raise ValueError("area and storage curves require at least two finite rows")
    if np.any(source_areas < 0.0) or np.any(source_storage < 0.0):
        raise ValueError("area and storage values must be nonnegative")
    if np.any(np.diff(source_areas) < 0.0) or np.any(np.diff(source_storage) < 0.0):
        raise ValueError("source area and storage curves must be nondecreasing")
    if not np.isfinite(area_resolution_km2) or area_resolution_km2 <= 0.0:
        raise ValueError("area resolution must be finite and positive")
    if not 0.0 < perturbation_fraction < 1.0:
        raise ValueError("perturbation fraction must be between zero and one")

    adjusted = source_areas.copy()
    distinct = np.unique(source_areas)
    if distinct.size < 2:
        raise ValueError("source curve has no positive area interval")
    start = 0
    while start < source_areas.size:
        stop = start + 1
        while stop < source_areas.size and source_areas[stop] == source_areas[start]:
            stop += 1
        count = stop - start
        if count > 1:
            area = source_areas[start]
            gaps = []
            if start > 0:
                gaps.append(area - source_areas[start - 1])
            if stop < source_areas.size:
                gaps.append(source_areas[stop] - area)
            if not gaps or min(gaps) <= 0.0:
                raise ValueError("repeated-area group has no neighboring distinct area")
            span = min(area_resolution_km2, min(gaps)) * perturbation_fraction
            if not np.isfinite(span) or span <= 0.0:
                raise ValueError("repeated-area perturbation is not representable")

            increments = np.diff(source_storage[start:stop])
            total_increase = float(np.sum(increments))
            row_fraction = np.linspace(0.0, 1.0, count, dtype=np.float64)
            if total_increase > 0.0:
                storage_fraction = np.concatenate(([0.0], np.cumsum(increments))) / total_increase
                positions = 0.99 * storage_fraction + 0.01 * row_fraction
            else:
                positions = row_fraction
            # At the upper boundary, anchor the final source area. Else anchor
            # the first area and use the available gap toward the next value.
            if stop == source_areas.size:
                group = area - span * (1.0 - positions)
                group[-1] = area
                for index in range(group.size - 2, -1, -1):
                    if group[index] >= group[index + 1]:
                        group[index] = np.nextafter(group[index + 1], -np.inf)
                if start > 0 and group[0] <= source_areas[start - 1]:
                    raise ValueError("upper-bound regularization would cross the prior distinct area")
            else:
                group = area + span * positions
                group[0] = area
                for index in range(1, group.size):
                    if group[index] <= group[index - 1]:
                        group[index] = np.nextafter(group[index - 1], np.inf)
                if stop < source_areas.size and group[-1] >= source_areas[stop]:
                    raise ValueError("regularization would cross the next distinct area")
            adjusted[start:stop] = group
        start = stop

    if not np.all(np.diff(adjusted) > 0.0):
        raise ValueError("repeated-area regularization did not produce a strictly increasing curve")
    if adjusted[0] != source_areas[0] or adjusted[-1] != source_areas[-1]:
        raise ValueError("regularization changed the original interpolation range")
    return adjusted, bool(np.any(np.diff(source_areas) == 0.0))


def interpolate_regeom_storage(areas: np.ndarray, storages: np.ndarray,
                               target_area_km2: float,
                               area_resolution_km2: float = REGEOM_AREA_RESOLUTION_KM2,
                               perturbation_fraction: float = AREA_PERTURBATION_FRACTION):
    """Interpolate storage at an in-range area without source-data mutation.

    Duplicate areas are regularized only in the x-coordinate supplied to
    ``numpy.interp``. Storage values remain paired with their source rows and
    no extrapolation is performed. Returns storage [MCM] and the regularization
    flag.
    """
    adjusted_areas, regularized = regularize_repeated_areas(
        areas, storages, area_resolution_km2, perturbation_fraction
    )
    target = float(target_area_km2)
    if not np.isfinite(target) or target < adjusted_areas[0] or target > adjusted_areas[-1]:
        raise ValueError("interpolation target is outside the source curve range")
    value = float(np.interp(target, adjusted_areas, np.asarray(storages, dtype=np.float64)))
    return value, regularized


def scale_storage_to_total(regeom_storage_mcm: float, maximum_regeom_storage_mcm: float,
                           total_storage_mcm: float):
    """Scale ReGeom conservation storage to GRanD total capacity [MCM].

    The ratio reconciles the curve's maximum ReGeom storage with the GRanD
    total reservoir capacity. The returned flood-control capacity is the
    residual of total minus scaled conservation storage.
    """
    values = np.asarray(
        [regeom_storage_mcm, maximum_regeom_storage_mcm, total_storage_mcm],
        dtype=np.float64,
    )
    if (not np.all(np.isfinite(values)) or maximum_regeom_storage_mcm <= 0.0
            or total_storage_mcm <= 0.0):
        raise ValueError("storage scaling requires finite positive denominators and total capacity")
    normal_storage = float(regeom_storage_mcm) * float(total_storage_mcm) / float(maximum_regeom_storage_mcm)
    tolerance = 32.0 * np.finfo(np.float64).eps * max(1.0, float(total_storage_mcm))
    if normal_storage < -tolerance or normal_storage > total_storage_mcm + tolerance:
        raise ValueError("scaled storage is outside total capacity")
    normal_storage = min(max(normal_storage, 0.0), float(total_storage_mcm))
    return normal_storage, float(total_storage_mcm) - normal_storage


def read_source_netcdf(grsad_path: Path, regeom_path: Path, reservoir_ids: set[int]):
    """Read GRSAD series and ReGeom curves selected by stable GRanD ID.

    GRSAD ``water_enh`` is the area series used by the estimator. A monthly row
    is complete only when all five source numeric variables are finite, which
    preserves the legacy all-fields-present filter. ReGeom uses ``npoints`` to
    exclude padded array entries. The source arrays are read-only here.
    """
    grsad = {}
    regeom = {}
    with netCDF4.Dataset(grsad_path, "r") as dataset:
        ids = np.asarray(dataset.variables["grand_id"][:], dtype=np.int64)
        lookup = {int(reservoir_id): index for index, reservoir_id in enumerate(ids)}
        for reservoir_id in reservoir_ids.intersection(lookup):
            index = lookup[reservoir_id]
            columns = [
                np.ma.filled(dataset.variables[name][index, :], np.nan).astype(np.float64)
                for name in ("cloud_pct", "water_enh", "water_noenh", "water_enh_raw", "water_noenh_raw")
            ]
            complete = np.logical_and.reduce([np.isfinite(column) for column in columns])
            grsad[reservoir_id] = (columns[1], complete)
    with netCDF4.Dataset(regeom_path, "r") as dataset:
        ids = np.asarray(dataset.variables["grand_id"][:], dtype=np.int64)
        lookup = {int(reservoir_id): index for index, reservoir_id in enumerate(ids)}
        for reservoir_id in reservoir_ids.intersection(lookup):
            index = lookup[reservoir_id]
            count = int(dataset.variables["npoints"][index])
            values = [
                np.ma.filled(dataset.variables[name][index, :count], np.nan).astype(np.float64)
                for name in ("depth", "area", "storage")
            ]
            regeom[reservoir_id] = (values[0], values[1], values[2])
    return grsad, regeom


def estimate_storage(allocation, grsad: dict, regeom: dict,
                     area_percentile: float = 75.0,
                     repeat_value_limit: int = 12) -> dict[str, str]:
    """Estimate storage from GRSAD water area and a scaled ReGeom curve.

    The 75th-percentile observed area is an empirical proxy for representative
    conservation storage, not a directly observed operating threshold. The
    legacy rule removes a complete-series area value if it occurs more than
    ``repeat_value_limit`` times; its historical scientific rationale is not
    established. Area scaling matches the filtered GRSAD maximum to the
    ReGeom curve range. Storage scaling then matches the ReGeom maximum
    storage to GRanD total capacity. Flood storage is the remaining capacity.
    Negative sentinel values distinguish missing GRSAD (-998), invalid or
    insufficient GRSAD (-997), missing ReGeom (-996), and invalid/out-of-range
    ReGeom estimates (-999); final assembly applies the existing fallback.
    """
    if allocation.grand_id not in grsad:
        return _row(allocation, np.nan, np.nan, STORAGE_MISSING_GRSAD, "fallback", "missing_grsad")
    # 1. Select complete enhanced-area observations and apply the legacy repeat filter.
    try:
        enhanced_area, complete = grsad[allocation.grand_id]
        value_array = enhanced_area[complete]
        if value_array.size == 0:
            raise ValueError("no complete source rows")
        unique, counts = np.unique(value_array, return_counts=True)
        remove = unique[counts > repeat_value_limit]
        value_array = value_array[~np.isin(value_array, remove)]
    except (OSError, ValueError) as error:
        return _row(allocation, np.nan, np.nan, STORAGE_INVALID_GRSAD, "fallback", f"invalid_grsad:{error}")
    if (value_array.size < 2 or not np.all(np.isfinite(value_array))
            or np.any(value_array < 0.0)):
        return _row(allocation, np.nan, np.nan, STORAGE_INVALID_GRSAD, "fallback", "insufficient_or_invalid_grsad")
    # 2. Estimate representative area and scale it to the ReGeom area range.
    observed_area = float(np.percentile(value_array, area_percentile))
    maximum_observed_area = float(np.max(value_array))
    if maximum_observed_area <= 0.0:
        return _row(allocation, observed_area, np.nan, STORAGE_INVALID_GRSAD, "fallback", "nonpositive_grsad_max_area")

    if allocation.grand_id not in regeom:
        return _row(allocation, observed_area, np.nan, STORAGE_MISSING_REGEOM, "fallback", "missing_regeom")
    # 3. Check the source curve and interpolate at the scaled target area.
    try:
        depths, areas, storages = regeom[allocation.grand_id]
        curve_values = np.column_stack((depths, areas, storages))
        if len(depths) < 2 or not np.all(np.isfinite(curve_values)):
            raise ValueError("curve requires at least two complete finite rows")
        if np.any(areas < 0.0) or np.any(storages < 0.0):
            raise ValueError("area and storage values must be nonnegative")
        if np.any(np.diff(areas) < 0.0) or np.any(np.diff(storages) < 0.0):
            raise ValueError("source area and storage curves must be nondecreasing")
        maximum_regeom_area = float(np.max(areas))
        maximum_regeom_storage = float(np.max(storages))
        if maximum_regeom_area <= 0.0 or maximum_regeom_storage <= 0.0:
            raise ValueError("nonpositive ReGeom area or storage scaling denominator")
    except (OSError, ValueError) as error:
        return _row(allocation, observed_area, np.nan, STORAGE_INVALID_REGEOM, "fallback", f"invalid_regeom:{error}")

    scaled_area = observed_area * maximum_regeom_area / maximum_observed_area
    if scaled_area < areas[0] or scaled_area > maximum_regeom_area:
        return _row(allocation, observed_area, scaled_area, STORAGE_INVALID_REGEOM, "fallback", "area_outside_regeom_curve")
    try:
        normal_storage_regeom, regularized = interpolate_regeom_storage(areas, storages, scaled_area)
    except ValueError as error:
        return _row(allocation, observed_area, scaled_area, STORAGE_INVALID_REGEOM, "fallback", f"invalid_regeom:{error}")

    # 4. Scale the interpolated ReGeom storage to GRanD total capacity.
    try:
        _, flood_storage = scale_storage_to_total(
            normal_storage_regeom, maximum_regeom_storage, allocation.total_storage_mcm
        )
    except ValueError:
        return _row(allocation, observed_area, scaled_area, STORAGE_INVALID_REGEOM, "fallback", "scaled_storage_outside_total_capacity")
    return _row(allocation, observed_area, scaled_area, flood_storage,
                "grsad_regeom", "", regularized)


def _row(allocation, observed_area: float, scaled_area: float,
         flood_storage: float, method: str, reason: str,
         regularized: bool = False) -> dict[str, str]:
    return {
        "GRAND_ID": str(allocation.grand_id),
        "ObservedArea75_km2": csv_number(observed_area),
        "ScaledArea75_km2": csv_number(scaled_area),
        "FloodStorage_mcm": csv_number(flood_storage),
        "TotalStorage_mcm": csv_number(allocation.total_storage_mcm),
        "Method": method,
        "FallbackReason": reason,
        "RepeatedAreaRegularized": "true" if regularized else "false",
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--allocation", type=Path, required=True,
                        help="map allocation CSV with stable GRanD IDs and total capacity")
    parser.add_argument("--grsad-netcdf", type=Path, required=True,
                        help="monthly GRSAD source-area dataset")
    parser.add_argument("--regeom-netcdf", type=Path, required=True,
                        help="ReGeom reservoir area-storage curves")
    parser.add_argument("--output", type=Path, required=True,
                        help="destination for the header-first storage estimate CSV")
    parser.add_argument("--area-percentile", type=float, default=75.0,
                        help="GRSAD water-area percentile used as a proxy (default: 75)")
    parser.add_argument("--repeat-value-limit", type=int, default=12,
                        help="exclude areas occurring more often than this count (default: 12)")
    args = parser.parse_args()
    if not 0.0 <= args.area_percentile <= 100.0:
        parser.error("--area-percentile must be between 0 and 100")
    if args.repeat_value_limit < 0:
        parser.error("--repeat-value-limit must be nonnegative")
    for path, label in ((args.grsad_netcdf, "GRSAD"), (args.regeom_netcdf, "ReGeom")):
        if not path.is_file():
            parser.error(
                f"{label} NetCDF not found: {path}; obtain the source archive and run "
                "map/data/reservoir/s01-convert_to_netcdf.sh first"
            )
    allocations = read_allocations(args.allocation)
    grsad, regeom = read_source_netcdf(
        args.grsad_netcdf, args.regeom_netcdf, {item.grand_id for item in allocations}
    )
    rows = [estimate_storage(item, grsad, regeom,
                             args.area_percentile, args.repeat_value_limit)
            for item in allocations]
    write_csv_atomic(args.output, FIELDS, rows)
    counts = {}
    for row in rows:
        counts[row["Method"]] = counts.get(row["Method"], 0) + 1
    print(f"Wrote {len(rows)} storage estimates: {args.output}; methods={counts}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
