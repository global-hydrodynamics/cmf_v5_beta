"""Shared data contracts and CSV utilities for reservoir parameter estimation.

The estimators join map allocations, naturalized-discharge statistics, and
GRSAD/ReGeom storage estimates by stable GRanD reservoir ID. This module keeps
the allocation fields and header-first CSV conventions consistent across
those independent processing stages.
"""

from __future__ import annotations

import csv
import os
import tempfile
from dataclasses import dataclass
from pathlib import Path
from typing import Optional

import numpy as np


@dataclass(frozen=True)
class ReservoirAllocation:
    """A GRanD record allocated to one CaMa-Flood map cell.

    ``grand_id`` is the stable external reservoir identifier. ``latitude``
    and ``longitude`` are the source reservoir coordinates in degrees.
    ``upstream_area_km2`` is the drainage area represented by the
    CaMa-Flood river network, while ``input_area_km2`` is the source dataset's
    drainage area and may be NaN when unavailable; the two values have
    different provenance and are not interchangeable. ``ix`` and ``iy`` are
    one-based CaMa-Flood column and row indices. Python raster sampling
    converts them to zero-based indices. ``total_storage_mcm`` is total
    reservoir capacity in million cubic metres. ``construction_year`` is the
    construction year, with -99 retained for an unspecified year. Names are
    source labels used for reports and model metadata.
    """

    grand_id: int
    latitude: float
    longitude: float
    upstream_area_km2: float
    input_area_km2: float
    ix: int
    iy: int
    total_storage_mcm: float
    construction_year: int
    name: str
    river_name: str


def read_allocations(path: Path) -> list[ReservoirAllocation]:
    """Read and validate map-allocated reservoir records from a CSV.

    ``area_CaMa`` supplies the model-network upstream area in km²;
    ``area_Input`` is a separate, optional source drainage-area value. ``IX``
    and ``IY`` are preserved as positive one-based map indices, and capacity
    is read from ``cap_mcm`` in million cubic metres.
    """
    required = {
        "ID", "lat", "lon", "area_CaMa", "ix", "iy", "cap_mcm",
        "year", "damname", "rivname",
    }
    with path.open(newline="", encoding="utf-8-sig") as stream:
        reader = csv.DictReader(stream)
        missing = required - set(reader.fieldnames or ())
        if missing:
            raise ValueError(f"{path}: missing allocation columns: {sorted(missing)}")
        records = []
        seen_ids = set()
        for line_number, row in enumerate(reader, start=2):
            try:
                item = ReservoirAllocation(
                    grand_id=int(row["ID"]),
                    latitude=float(row["lat"]),
                    longitude=float(row["lon"]),
                    upstream_area_km2=float(row["area_CaMa"]),
                    input_area_km2=_optional_positive_float(row.get("area_Input")),
                    ix=int(row["ix"]),
                    iy=int(row["iy"]),
                    total_storage_mcm=float(row["cap_mcm"]),
                    construction_year=int(float(row["year"])),
                    name=row["damname"].strip(),
                    river_name=row["rivname"].strip(),
                )
            except (TypeError, ValueError) as error:
                raise ValueError(f"{path}:{line_number}: invalid allocation value: {error}") from error
            values = np.asarray(
                [item.latitude, item.longitude, item.upstream_area_km2, item.total_storage_mcm],
                dtype=np.float64,
            )
            if item.grand_id <= 0 or item.ix <= 0 or item.iy <= 0:
                raise ValueError(f"{path}:{line_number}: ID and one-based IX/IY must be positive")
            if not np.all(np.isfinite(values)) or item.upstream_area_km2 < 0 or item.total_storage_mcm <= 0:
                raise ValueError(f"{path}:{line_number}: non-finite or invalid area/storage value")
            if item.grand_id in seen_ids:
                raise ValueError(f"{path}:{line_number}: duplicate GRanD ID {item.grand_id}")
            seen_ids.add(item.grand_id)
            records.append(item)
    if not records:
        raise ValueError(f"{path}: no river allocations found")
    return records


def _optional_positive_float(value: Optional[str]) -> float:
    """Return a finite positive source drainage area, or NaN if unavailable.

    NaN keeps missing or nonpositive ``area_Input`` distinguishable from a
    valid value for same-cell tie resolution without changing the CSV schema.
    """
    try:
        number = float(value)
    except (TypeError, ValueError):
        return float("nan")
    return number if np.isfinite(number) and number > 0.0 else float("nan")


def write_csv_atomic(path: Path, fieldnames: tuple[str, ...], rows: list[dict]) -> None:
    """Write the established header-first table and atomically replace it.

    Rows retain caller order; the temporary file is placed beside the target
    so replacement occurs on the same filesystem.
    """
    path.parent.mkdir(parents=True, exist_ok=True)
    handle = tempfile.NamedTemporaryFile(
        mode="w", newline="", encoding="utf-8", dir=path.parent,
        prefix=f".{path.name}.", suffix=".tmp", delete=False,
    )
    temp_path = Path(handle.name)
    try:
        with handle:
            writer = csv.DictWriter(handle, fieldnames=fieldnames, lineterminator="\n")
            writer.writeheader()
            writer.writerows(rows)
        os.replace(temp_path, path)
    finally:
        if temp_path.exists():
            temp_path.unlink()


def csv_number(value: float, significant_digits: int = 15) -> str:
    """Serialize finite numeric output with significant-digit precision.

    Non-finite values become blank CSV fields. The default 15 significant
    digits is shared by the estimation products and avoids fixed-decimal
    rounding of values with different scales.
    """
    number = float(value)
    return format(number, f".{significant_digits}g") if np.isfinite(number) else ""
