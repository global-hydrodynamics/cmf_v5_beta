#!/usr/bin/env python3
"""Convert archived ReGeom curves and source metadata to NetCDF-4.

Inputs: ReGeom.tar.gz containing the source curves and two dataset-wide tables.
Calculation: preserve IDs, per-curve row order and missing values; no curve
regularization or scientific parameter estimation is performed.
Output: ReGeom.nc with padded reservoir × curve_point curves and static metadata.
"""

from __future__ import annotations

import argparse
import csv
import io
import tarfile
import tempfile
from pathlib import Path

import netCDF4
import numpy as np


TABLE_NAME = "ReGeom/ReGeomData_WOW_V1.csv"
CURVE_PREFIX = "ReGeom/Area_Strg_Dp/"
TEXT_FIELDS = {"RES_NAME", "DAM_NAME", "COUNTRY", "shape", "Remark"}
METADATA = {
    "GRAND_ID": ("i4", "GRanD reservoir identifier", "1"),
    "RES_NAME": (str, "Reservoir name according to GRanD", ""),
    "DAM_NAME": (str, "Dam name according to GRanD", ""),
    "COUNTRY": (str, "Country name", ""),
    "shape": (str, "Approximated reservoir geometry class", ""),
    "DAM_H_m": ("f8", "Dam height according to the source table", "m"),
    "Mean_L_km": ("f8", "Estimated reservoir length", "km"),
    "Mean_W_km": ("f8", "Estimated reservoir width", "km"),
    "V_error": ("f8", "Total-storage error", "%"),
    "Ar_error": ("f8", "Surface-area error", "%"),
    "coeff_v": ("f8", "Storage adjustment coefficient", "1"),
    "coeff_a": ("f8", "Surface-area adjustment coefficient", "1"),
    "V_est_mcm": ("f8", "Estimated total storage", "million m3"),
    "A_est_skm": ("f8", "Estimated surface area", "km2"),
    "V_diff_mcm": ("f8", "Storage difference from GRanD", "million m3"),
    "A_diff_skm": ("f8", "Surface-area difference from GRanD", "km2"),
    "Longitude": ("f8", "Longitude according to GRanD", "degrees_east"),
    "Latitude": ("f8", "Latitude according to GRanD", "degrees_north"),
    "V_GRanD_mcm": ("f8", "GRanD reservoir storage", "million m3"),
    "A_GRanD_skm": ("f8", "GRanD reservoir surface area", "km2"),
    "Remark": (str, "Source table remark", ""),
}
CURVE_METADATA = {
    "curve_name": ("Dam/Reservoir Name", str, ""),
    "curve_mean_depth_m": ("Mean Depth (m)", "f8", "m"),
    "curve_dam_height_m": ("Dam Height (m)", "f8", "m"),
}


def read_table(archive: tarfile.TarFile) -> tuple[list[str], dict[int, dict[str, str]]]:
    member = archive.getmember(TABLE_NAME)
    stream = archive.extractfile(member)
    if stream is None:
        raise ValueError(f"cannot read archive member {TABLE_NAME}")
    with io.TextIOWrapper(stream, encoding="utf-8-sig", newline="") as text:
        reader = csv.DictReader(text)
        columns = reader.fieldnames or []
        if columns != list(METADATA):
            raise ValueError(f"unexpected ReGeom metadata columns: {columns!r}")
        rows = {int(row["GRAND_ID"]): row for row in reader}
    return columns, rows


def read_curve(archive: tarfile.TarFile, member: tarfile.TarInfo):
    stream = archive.extractfile(member)
    if stream is None:
        raise ValueError(f"cannot read archive member {member.name}")
    with io.TextIOWrapper(stream, encoding="utf-8-sig", newline="") as text:
        lines = text.read().splitlines()
    if len(lines) < 8:
        raise ValueError(f"ReGeom curve has fewer than seven metadata lines and a header: {member.name}")
    metadata = {}
    for line in lines[:7]:
        if "=" not in line:
            raise ValueError(f"malformed ReGeom header in {member.name}: {line!r}")
        key, value = line.split("=", 1)
        metadata[key.strip()] = value.strip()
    if int(metadata["GRanD ID"]) != int(Path(member.name).stem):
        raise ValueError(f"header ID does not match filename: {member.name}")
    data = []
    for row in csv.reader(lines[8:]):
        if not row or not any(value.strip() for value in row):
            continue
        if len(row) < 3:
            raise ValueError(f"short curve row in {member.name}: {row!r}")
        values = []
        for value in row[:3]:
            value = value.strip()
            values.append(np.nan if not value or value.lower() == "nan" else float(value))
        data.append(values)
    if not data:
        raise ValueError(f"empty ReGeom curve: {member.name}")
    return metadata, np.asarray(data, dtype=np.float64)


def compare_curve_header(metadata: dict[str, str], table_row: dict[str, str], member_name: str) -> None:
    if metadata["Approximated Geometry"] != table_row["shape"]:
        raise ValueError(f"geometry metadata differs between curve and table: {member_name}")
    for curve_key, table_key in (("Mean Length (km)", "Mean_L_km"), ("Mean Width (km)", "Mean_W_km")):
        if float(metadata[curve_key]) != float(table_row[table_key]):
            raise ValueError(f"{curve_key} differs between curve and metadata table: {member_name}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path, help="ReGeom source tar.gz")
    parser.add_argument("output", type=Path, help="Output NetCDF path")
    args = parser.parse_args()
    if not args.archive.is_file():
        parser.error(f"source archive not found: {args.archive}")

    with tarfile.open(args.archive, "r:gz") as archive:
        columns, table_rows = read_table(archive)
        members = [m for m in archive.getmembers()
                   if m.isfile() and m.name.startswith(CURVE_PREFIX) and m.name.endswith(".csv")]
        members.sort(key=lambda m: int(Path(m.name).stem))
        ids = [int(Path(m.name).stem) for m in members]
        if not members or len(ids) != len(set(ids)) or set(ids) != set(table_rows):
            raise ValueError("ReGeom curve IDs and dataset-wide metadata IDs must match one-to-one")
        max_points = 0
        for member in members:
            header, curve = read_curve(archive, member)
            compare_curve_header(header, table_rows[int(Path(member.name).stem)], member.name)
            max_points = max(max_points, curve.shape[0])

    args.output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(prefix=f".{args.output.name}.", suffix=".tmp", dir=args.output.parent, delete=False) as tmp:
        temporary = Path(tmp.name)
    try:
        with tarfile.open(args.archive, "r:gz") as archive, netCDF4.Dataset(temporary, "w", format="NETCDF4") as dataset:
            dataset.createDimension("reservoir", len(members))
            dataset.createDimension("curve_point", max_points)
            grand_id = dataset.createVariable("grand_id", "i4", ("reservoir",))
            grand_id.long_name = "GRanD reservoir identifier"
            grand_id.cf_role = "timeseries_id"

            for name, (dtype, long_name, units) in METADATA.items():
                if name == "GRAND_ID":
                    continue
                variable = dataset.createVariable(name, dtype, ("reservoir",))
                variable.long_name = long_name
                variable.source_column_name = name
                if units:
                    variable.units = units
            for name, (key, dtype, units) in CURVE_METADATA.items():
                variable = dataset.createVariable(name, dtype, ("reservoir",))
                variable.long_name = f"Per-curve source header: {key}"
                variable.source_header = key
                if units:
                    variable.units = units
            for name, units, long_name in (
                ("depth", "m", "Water depth in source reservoir geometry curve"),
                ("area", "km2", "Reservoir surface area in source geometry curve"),
                ("storage", "million m3", "Reservoir storage in source geometry curve"),
            ):
                variable = dataset.createVariable(
                    name, "f8", ("reservoir", "curve_point"), zlib=True, complevel=4,
                    shuffle=True, fill_value=np.float64(9.969209968386869e36),
                    chunksizes=(1, min(max_points, 512)),
                )
                variable.long_name = long_name
                variable.units = units
            npoints = dataset.createVariable("npoints", "i4", ("reservoir",))
            npoints.long_name = "Number of source data rows in the curve, including rows with missing values"
            npoints.units = "1"

            for index, member in enumerate(members):
                reservoir_id = int(Path(member.name).stem)
                curve_header, curve = read_curve(archive, member)
                row = table_rows[reservoir_id]
                grand_id[index] = reservoir_id
                for name, (dtype, _, _) in METADATA.items():
                    if name == "GRAND_ID":
                        continue
                    value = row[name]
                    dataset.variables[name][index] = value if dtype is str else float(value)
                for name, (header_name, dtype, _) in CURVE_METADATA.items():
                    value = curve_header[header_name]
                    dataset.variables[name][index] = value if dtype is str else float(value)
                npoints[index] = len(curve)
                for column, name in enumerate(("depth", "area", "storage")):
                    dataset.variables[name][index, :len(curve)] = curve[:, column]

            dataset.Conventions = "CF-1.10"
            dataset.title = "ReGeom global reservoir depth-area-storage curves and metadata"
            dataset.source = "ReGeomData_WOW_V1; source documentation and citation are in ReGeom/Readme.txt in the source archive."
            dataset.source_archive = args.archive.name
            dataset.history = "Converted from source curve CSVs and ReGeomData_WOW_V1.csv without curve sorting, deduplication, or regularization."
            dataset.license = "CC BY 4.0; attribution and source citation are in ReGeom/Readme.txt and the accompanying repackaging notice."
            dataset.curve_metadata_consistency = (
                "Curve-header GRanD IDs, geometry labels, mean lengths, and mean widths are checked against the dataset-wide table. "
                "curve_name, curve_mean_depth_m, and curve_dam_height_m preserve per-curve header information; "
                "curve dam height is distinct from the table's DAM_H_m field."
            )
            dataset.comment = (
                "Per-curve header metadata is retained where it is not redundant with the dataset-wide table. "
                "curve_mean_depth_m and curve_dam_height_m are separate from table fields; they are not substituted by DAM_H_m. "
                "Source NaN values within the first npoints rows represent source missing values; padded cells after npoints are FillValue."
            )
        temporary.chmod(0o644)
        temporary.replace(args.output)
    except Exception:
        temporary.unlink(missing_ok=True)
        raise
    print(f"Converted {len(members)} reservoirs; maximum curve length {max_points}; output {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
