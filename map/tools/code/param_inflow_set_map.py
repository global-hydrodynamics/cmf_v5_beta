# SPDX-License-Identifier: Apache-2.0
"""Create a scenario-local nextxy and upstream-inflow mask NetCDF product."""
from __future__ import annotations

import argparse
import csv
import json
import os
from pathlib import Path

import numpy as np
from netCDF4 import Dataset

try:
    from .analysis_upbasin import upstream_mask
    from .mod_map_io import Grid, parser
except ImportError:  # Direct execution from map/tool Shell workflows.
    from analysis_upbasin import upstream_mask
    from mod_map_io import Grid, parser


def read_points(path: Path, grid: Grid, nextxy: np.ndarray) -> list[dict]:
    """Read positive point IDs and one-based map indices from the point CSV."""
    required = {"id", "ix", "iy"}
    with path.open(newline="", encoding="utf-8-sig") as stream:
        reader = csv.DictReader(stream)
        missing = required.difference(reader.fieldnames or ())
        if missing:
            raise ValueError(f"{path}: missing required column(s): {', '.join(sorted(missing))}")
        points = []
        ids = set()
        cells = set()
        for line_number, row in enumerate(reader, start=2):
            try:
                point_id, ix, iy = int(row["id"]), int(row["ix"]), int(row["iy"])
            except (TypeError, ValueError) as error:
                raise ValueError(f"{path}:{line_number}: id, ix, and iy must be integers") from error
            if point_id <= 0 or point_id in ids:
                raise ValueError(f"{path}:{line_number}: point id must be unique and positive: {point_id}")
            if not (1 <= ix <= grid.nx and 1 <= iy <= grid.ny):
                raise ValueError(f"{path}:{line_number}: point {point_id} index ({ix}, {iy}) is outside the map")
            cell = (iy - 1, ix - 1)
            if cell in cells:
                raise ValueError(f"{path}:{line_number}: multiple inflow points use map cell ({ix}, {iy})")
            if np.all(nextxy[:, cell[0], cell[1]] == -9999):
                raise ValueError(f"{path}:{line_number}: point {point_id} uses an invalid/ocean cell ({ix}, {iy})")
            ids.add(point_id)
            cells.add(cell)
            points.append({
                "id": point_id,
                "name": (row.get("name") or "").strip(),
                "ix": ix,
                "iy": iy,
                "lat": (row.get("lat") or "").strip(),
                "lon": (row.get("lon") or "").strip(),
                "uparea": (row.get("uparea") or "").strip(),
            })
    if not points:
        raise ValueError(f"{path}: no inflow points were supplied")
    return points


def build_overlay(nextxy: np.ndarray, groups: np.ndarray | None, points: list[dict], mode: str):
    """Return modified downstream indices and final diagnostic mask arrays."""
    if mode not in {"INFLOW_BASINS", "ALL_BASINS"}:
        raise ValueError(f"unsupported mode: {mode}")
    if mode == "INFLOW_BASINS" and groups is None:
        raise ValueError("INFLOW_BASINS requires a basin-group array")
    if nextxy.ndim != 3 or nextxy.shape[0] != 2:
        raise ValueError(f"nextxy must have shape (2, rows, columns), found {nextxy.shape}")
    ny, nx = nextxy.shape[1:]
    invalid_x = nextxy[0] == -9999
    invalid_y = nextxy[1] == -9999
    if np.any(invalid_x != invalid_y):
        raise ValueError("Base Map nextx/nexty invalid-cell sentinels do not match")
    invalid = invalid_x
    valid = ~invalid
    if np.any((nextxy[0][valid] == 0) | (nextxy[1][valid] == 0)):
        raise ValueError("Base Map has a zero downstream index on a valid cell")
    if np.any((nextxy[0][valid] > 0) != (nextxy[1][valid] > 0)):
        raise ValueError("Base Map has an incomplete positive downstream index pair")
    if groups is not None and groups.shape != (ny, nx):
        raise ValueError(f"basin array shape {groups.shape} differs from nextxy shape {(ny, nx)}")

    point_cells = {}
    point_groups = set()
    labels_by_id = {}
    for point in points:
        point_id, ix, iy = int(point["id"]), int(point["ix"]), int(point["iy"])
        if point_id <= 0 or point_id in labels_by_id:
            raise ValueError(f"point id must be unique and positive: {point_id}")
        if not (1 <= ix <= nx and 1 <= iy <= ny):
            raise ValueError(f"point {point_id} index ({ix}, {iy}) is outside the map")
        cell = (iy - 1, ix - 1)
        if cell in point_cells.values():
            raise ValueError(f"multiple inflow points use map cell ({ix}, {iy})")
        if invalid[cell]:
            raise ValueError(f"point {point_id} uses an invalid/ocean cell ({ix}, {iy})")
        if mode == "INFLOW_BASINS":
            group_id = int(groups[cell])
            if group_id == -9999:
                raise ValueError(f"point {point_id} has no basin-group value at ({ix}, {iy})")
            point_groups.add(group_id)
        point_cells[point_id] = cell
        labels_by_id[point_id] = upstream_mask(nextxy, ix, iy)
        if labels_by_id[point_id] is None:
            raise ValueError(f"point {point_id} uses an invalid/ocean cell ({ix}, {iy})")

    ids = list(point_cells)
    for point_id in ids:
        nested = [
            other_id for other_id, (row, col) in point_cells.items()
            if other_id != point_id and labels_by_id[point_id][row, col] == 1
        ]
        if nested:
            raise ValueError(
                f"point {point_id} upstream network contains downstream/nested point(s) {nested}"
            )

    mask = np.zeros((ny, nx), dtype=np.int32)
    if mode == "INFLOW_BASINS":
        mask[valid] = -3
        mask[np.isin(groups, list(point_groups)) & valid] = 0
    mask[invalid] = -9999
    for point_id, labels in labels_by_id.items():
        upstream = (labels == 1) & valid
        mask[upstream] = -2
        row, col = point_cells[point_id]
        mask[row, col] = point_id

    modified = np.asarray(nextxy, dtype=np.int32).copy()
    excluded = (mask == -2) | (mask == -3)
    modified[:, excluded] = -9999
    modified[:, invalid] = -9999

    active_rows, active_cols = np.nonzero(mask >= 0)
    for row, col in zip(active_rows, active_cols):
        x, y = (int(value) for value in modified[:, row, col])
        if x > 0:
            if not (1 <= x <= nx and 1 <= y <= ny):
                raise ValueError(f"active cell ({col + 1}, {row + 1}) has out-of-range nextxy ({x}, {y})")
            if mask[y - 1, x - 1] < 0:
                raise ValueError(
                    f"active cell ({col + 1}, {row + 1}) routes to excluded cell ({x}, {y})"
                )
    return modified, mask, sorted(point_groups)


def write_overlay(path: Path, nextxy: np.ndarray, mask: np.ndarray, grid: Grid,
                  map_dir: Path, mode: str, basin_file: str, points: list[dict]) -> None:
    """Write one compressed NetCDF-4 product, replacing only this output."""
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + ".tmp")
    try:
        with Dataset(temporary, "w", format="NETCDF4") as dataset:
            dataset.createDimension("lat", grid.ny)
            dataset.createDimension("lon", grid.nx)
            longitude = dataset.createVariable("lon", "f8", ("lon",))
            latitude = dataset.createVariable("lat", "f8", ("lat",))
            longitude[:] = float(grid.west) + (np.arange(grid.nx) + 0.5) * float(grid.size)
            latitude[:] = float(grid.north) - (np.arange(grid.ny) + 0.5) * float(grid.size)
            longitude.standard_name = "longitude"
            longitude.units = "degrees_east"
            longitude.axis = "X"
            latitude.standard_name = "latitude"
            latitude.units = "degrees_north"
            latitude.axis = "Y"
            for name, values, meaning in (
                ("nextx", nextxy[0], "Downstream x index; positive indices are one-based; negative endpoint codes are inherited from the Base Map."),
                ("nexty", nextxy[1], "Downstream y index; positive indices are one-based; negative endpoint codes are inherited from the Base Map."),
            ):
                variable = dataset.createVariable(
                    name, "i4", ("lat", "lon"), zlib=True, complevel=3,
                    shuffle=True, fill_value=np.int32(-9999),
                )
                variable[:] = values
                variable.long_name = meaning
                variable.units = "1-based grid index"
                variable.missing_value = np.int32(-9999)
                variable.special_values = "-9 and -10 endpoint/boundary values are preserved"
            diagnostic = dataset.createVariable(
                "upst_mask", "i4", ("lat", "lon"), zlib=True, complevel=3,
                shuffle=True, fill_value=np.int32(-9999),
            )
            diagnostic[:] = mask
            diagnostic.long_name = "Upstream inflow map-preprocessing mask"
            diagnostic.units = "1"
            diagnostic.missing_value = np.int32(-9999)
            diagnostic.flag_values = np.asarray([-3, -2, 0], dtype=np.int32)
            diagnostic.flag_meanings = "excluded_other_basin excluded_upstream ordinary_active_cell"
            diagnostic.positive_value_meaning = "Positive values identify inflow point IDs."
            dataset.Conventions = "CF-1.8"
            dataset.title = "CaMa-Flood upstream inflow scenario Map overlay"
            dataset.base_map = map_dir.name
            dataset.mask_mode = mode
            dataset.basin_file = basin_file if mode == "INFLOW_BASINS" else "not used (ALL_BASINS)"
            dataset.inflow_points = json.dumps(points, ensure_ascii=False, separators=(",", ":"))
            dataset.bifprm = "Base Map bifprm is unchanged; no inflow-specific bifurcation product is generated."
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)


def main():
    cli = parser(__doc__)
    cli.add_argument("point_csv", type=Path, help="CSV with unique positive IDs and one-based ix/iy.")
    cli.add_argument("output", type=Path, help="Combined nextxy_inflow.nc output path.")
    cli.add_argument("--mode", choices=("INFLOW_BASINS", "ALL_BASINS"), default="INFLOW_BASINS")
    cli.add_argument("--basin-file", choices=("bifbsn.nc", "basin.nc"), default="bifbsn.nc")
    args = cli.parse_args()
    if args.map_format != "netcdf":
        cli.error("this tool writes a combined NetCDF overlay and reads the standard NetCDF Base Map")

    grid = Grid.read(args.map_dir)
    map_dir = args.map_dir.resolve()
    nextxy_path = map_dir / "nextxy.nc"
    nextxy = grid.raster(nextxy_path, "<i4", 2)
    points = read_points(args.point_csv, grid, nextxy)
    basin_file = args.basin_file
    groups = grid.raster(map_dir / basin_file, "<i4") if args.mode == "INFLOW_BASINS" else None
    modified, mask, selected_groups = build_overlay(nextxy, groups, points, args.mode)
    output = args.output_dir / args.output.name if args.output_dir else args.output
    write_overlay(output, modified, mask, grid, map_dir, args.mode, basin_file, points)

    print("Inputs:")
    print(f"  Base Map nextxy: {nextxy_path.resolve()}")
    if groups is not None:
        print(f"  Basin groups: {(map_dir / basin_file).resolve()}")
    print(f"  Inflow points: {args.point_csv.resolve()}")
    print(f"Parameters: mode={args.mode}; selected basin IDs={selected_groups}")
    print("Outputs:")
    print(f"  Combined overlay: {output.resolve()}")
    for value, label in ((-3, "other-basin excluded"), (-2, "upstream excluded"), (0, "ordinary active")):
        print(f"  upst_mask {label}: {int(np.count_nonzero(mask == value))} cells")
    print(f"  Inflow point cells: {len(points)}")


if __name__ == "__main__":
    main()
