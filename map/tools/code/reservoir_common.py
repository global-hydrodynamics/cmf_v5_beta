"""Shared input and CSV handling for reservoir-parameter preprocessing tools."""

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
    """Map allocation plus stable GRanD attributes used by the estimator."""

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
    """Read river allocations; IX/IY are one-based and area is km2."""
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
    """Return a valid positive input drainage area, or NaN when unavailable."""
    try:
        number = float(value)
    except (TypeError, ValueError):
        return float("nan")
    return number if np.isfinite(number) and number > 0.0 else float("nan")


def write_csv_atomic(path: Path, fieldnames: tuple[str, ...], rows: list[dict]) -> None:
    """Write a header-first CSV and replace the destination only after close."""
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
    """Serialize a finite scientific value without arbitrary decimal rounding."""
    number = float(value)
    return format(number, f".{significant_digits}g") if np.isfinite(number) else ""
