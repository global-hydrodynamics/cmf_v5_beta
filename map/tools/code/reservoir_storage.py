"""Estimate flood-control storage from original GRSAD and ReGeom records.

Inputs: map allocation CSV and per-reservoir GRSAD/ReGeom files.
Output: header-first storage estimates keyed by GRanD ID, with method and
fallback-reason fields. The source datasets are read in place and not altered.
Calculation: preserve the v4 75th-percentile and row-wise ReGeom behavior.
"""

from __future__ import annotations

import argparse
import csv
from pathlib import Path

import numpy as np
import pandas as pd

from reservoir_common import read_allocations, write_csv_atomic


FIELDS = ("GRAND_ID", "ObservedArea75_km2", "FloodStorage_mcm", "TotalStorage_mcm",
          "Method", "FallbackReason")


def estimate_storage(allocation, grsad_dir: Path, regeom_dir: Path,
                      area_percentile: float = 75.0,
                      repeat_value_limit: int = 12) -> dict[str, str]:
    """Return a p03-equivalent estimate and an explicit sentinel/fallback reason."""
    grsad_path = grsad_dir / f"{allocation.grand_id}_intp"
    if not grsad_path.is_file():
        return _row(allocation, np.nan, -998.0, "fallback", "missing_grsad")
    try:
        source = pd.read_table(grsad_path, index_col=0, parse_dates=True)
        if "3water_enh" not in source:
            raise ValueError("missing 3water_enh column")
        filtered = source.dropna()
        values = filtered["3water_enh"].astype(np.float64)
        repeated = values.value_counts()
        remove = repeated[repeated > repeat_value_limit].index
        values = values[~values.isin(remove)].dropna()
    except (OSError, ValueError, pd.errors.ParserError) as error:
        return _row(allocation, np.nan, -997.0, "fallback", f"invalid_grsad:{error}")
    if values.size < 2:
        return _row(allocation, np.nan, -997.0, "fallback", "insufficient_grsad")
    flood_area = float(np.percentile(values.to_numpy(), area_percentile))
    maximum_area = float(np.max(values.to_numpy()))

    regeom_path = regeom_dir / f"{allocation.grand_id}.csv"
    if not regeom_path.is_file():
        return _row(allocation, flood_area, -996.0, "fallback", "missing_regeom")
    try:
        curve = pd.read_csv(regeom_path, header=7)
        if curve.shape[1] < 3:
            raise ValueError("expected depth, area and storage columns")
        curve = curve.iloc[:, :3].copy()
        curve.columns = ["Depth", "Area", "Storage"]
        curve = curve.apply(pd.to_numeric, errors="coerce").dropna()
        if len(curve) <= 1:
            return _row(allocation, flood_area, -999.0, "fallback", "insufficient_regeom")
        if not np.all(np.isfinite(curve.to_numpy())) or curve.iloc[-1]["Storage"] <= 0:
            raise ValueError("non-finite curve or nonpositive final storage")
    except (OSError, ValueError, pd.errors.ParserError) as error:
        return _row(allocation, flood_area, -999.0, "fallback", f"invalid_regeom:{error}")

    areas = curve["Area"].to_numpy(dtype=np.float64)
    storages = curve["Storage"].to_numpy(dtype=np.float64)
    flood_area *= areas[-1] / maximum_area
    flood_storage = 0.0
    found = False
    # Keep the legacy row-by-row branch order. A repeated Area value directly
    # above the target uses the previous Storage without scaling; this is
    # existing behavior and changing it would alter generated parameters.
    for index, area_max in enumerate(areas):
        if area_max < flood_area:
            continue
        if area_max == flood_area:
            normal_storage = float(np.mean(storages[areas == flood_area]))
            normal_storage *= allocation.total_storage_mcm / storages[-1]
            flood_storage = allocation.total_storage_mcm - normal_storage
            found = True
            break
        if area_max > flood_area:
            storage_max = storages[index]
            area_min = areas[index - 1]
            storage_min = storages[index - 1]
            if area_max == area_min:
                normal_storage = storage_min
                flood_storage = allocation.total_storage_mcm - normal_storage
                found = True
                break
            if area_min <= flood_area:
                normal_storage = storage_min + (storage_max - storage_min) * (
                    (flood_area - area_min) / (area_max - area_min)
                )
                normal_storage *= allocation.total_storage_mcm / storages[-1]
                flood_storage = allocation.total_storage_mcm - normal_storage
                if normal_storage > allocation.total_storage_mcm:
                    flood_storage = 0.0
                found = True
    if not found:
        return _row(allocation, flood_area, -999.0, "fallback", "area_above_regeom_curve")
    flood_storage = max(0.0, flood_storage)
    return _row(allocation, flood_area, flood_storage, "grsad_regeom", "")


def _row(allocation, flood_area: float, flood_storage: float, method: str, reason: str):
    return {
        "GRAND_ID": str(allocation.grand_id),
        "ObservedArea75_km2": _fmt(flood_area),
        "FloodStorage_mcm": _fmt(flood_storage),
        "TotalStorage_mcm": _fmt(allocation.total_storage_mcm),
        "Method": method,
        "FallbackReason": reason,
    }


def _fmt(value: float) -> str:
    return format(float(value), ".15g") if np.isfinite(value) else ""


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--allocation", type=Path, required=True)
    parser.add_argument("--grsad-dir", type=Path, required=True)
    parser.add_argument("--regeom-dir", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--area-percentile", type=float, default=75.0)
    parser.add_argument("--repeat-value-limit", type=int, default=12)
    args = parser.parse_args()
    if not 0.0 <= args.area_percentile <= 100.0:
        parser.error("--area-percentile must be between 0 and 100")
    if args.repeat_value_limit < 0:
        parser.error("--repeat-value-limit must be nonnegative")
    allocations = read_allocations(args.allocation)
    rows = [estimate_storage(item, args.grsad_dir, args.regeom_dir,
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
