#!/usr/bin/env python3
"""Draw the ext02 basin and MPI region-map comparison.

Inputs: Tutorial-local basin/MPI products and the read-only Mekong river map.
Outputs: four aligned panel PNGs; the Shell wrapper assembles the final Figure.
Workflow:
    1. Plot original and MPI-aggregated basin IDs with display-color indices.
    2. Draw both MPI region assignments and the main-channel network.
    3. Classify bifurcation paths with the maintained MPI diagnostic and check
       dropped paths against the per-count CSVs.
Region-cell counts describe partition balance, not measured runtime load.
"""
from __future__ import annotations

import argparse
import csv
from collections import Counter
from pathlib import Path
import sys

import matplotlib.pyplot as plt
import numpy as np
from matplotlib.collections import LineCollection
from matplotlib.colors import BoundaryNorm, ListedColormap
from matplotlib.lines import Line2D
from matplotlib.patches import Patch
from netCDF4 import Dataset

ROOT = Path(__file__).resolve().parents[3]
RIVER_SCRIPTS = ROOT / "visualization" / "river_map" / "script"
MAP_TOOLS = ROOT / "map" / "tools" / "code"
for location in (RIVER_SCRIPTS, MAP_TOOLS):
    sys.path.insert(0, str(location))

from analysis_mpi_dropped_bifurcation import classify_paths  # noqa: E402
from mod_bifprm_csv import read_bifprm_csv  # noqa: E402
from river_map_common import (  # noqa: E402
    draw_raster,
    read_geometry,
    read_map_raster,
    resolve_map_variables,
)
from river_network_common import read_river_network  # noqa: E402
from river_network_layout import (  # noqa: E402
    create_network_axes,
    save_network_panel,
)


REGION_COLORS = ("#c7dced", "#f4d7b5", "#cde5c7", "#d8d2e8")
NETWORK_COLOR = "#29485e"
RETAINED_COLOR = "#26734d"
DROPPED_COLOR = "#d62728"
INVALID_COLOR = "#858585"


def read_raster(path: Path, variable: str, geometry,
                units: str = "1") -> np.ndarray:
    _, _, data = read_map_raster(path, variable, units, geometry)
    return data.filled(-9999).astype(np.int32)


def read_outlets(path: Path, geometry):
    nx, ny = geometry[:2]
    with Dataset(path) as source:
        names = resolve_map_variables(source, path.name, ("outlon", "outlat"))
        outlon = np.ma.asarray(source.variables[names["outlon"]][:], dtype=np.float64).filled(np.nan)
        outlat = np.ma.asarray(source.variables[names["outlat"]][:], dtype=np.float64).filled(np.nan)
        if outlon.shape != (ny, nx) or outlat.shape != (ny, nx):
            raise ValueError(f"{path}: outlet coordinates do not match the {nx}x{ny} map")
        if (getattr(source.variables[names["outlon"]], "units", "") != "degrees_east" or
                getattr(source.variables[names["outlat"]], "units", "") != "degrees_north"):
            raise ValueError(f"{path}: expected geographic outlet-coordinate units")
    return outlon, outlat


def read_nextxy(path: Path):
    with Dataset(path) as source:
        names = resolve_map_variables(source, path.name, ("nextx", "nexty"))
        return np.stack([
            np.ma.asarray(source.variables[names[name]][:]).filled(-9999).astype(np.int32)
            for name in ("nextx", "nexty")
        ])


def basin_palette(values: np.ndarray, white_mix: float):
    valid = (values >= 1) & (values <= 10)
    categories = np.unique(values[valid])
    if not len(categories):
        raise ValueError("Basin display-color raster has no indices in 1..10")
    colors = plt.get_cmap("tab10")(np.arange(10))
    colors[:, :3] = (1 - white_mix) * colors[:, :3] + white_mix
    cmap = ListedColormap(colors, name="pastel_basin_display_indices")
    cmap.set_bad("white")
    return cmap, BoundaryNorm(np.arange(0.5, 10.6, 1), cmap.N), categories, valid


def draw_id_boundaries(ax, ids: np.ndarray, geometry):
    """Outline adjacent ID changes while fills retain precomputed display colors."""
    nx, ny, resolution, west, east, south, north = geometry
    valid = ids > 0
    segments = []
    rows, cols = np.where(valid[:, :-1] & valid[:, 1:] & (ids[:, :-1] != ids[:, 1:]))
    for row, col in zip(rows, cols):
        x = west + (col + 1) * resolution
        segments.append(((x, north - row * resolution), (x, north - (row + 1) * resolution)))
    rows, cols = np.where(valid[:-1, :] & valid[1:, :] & (ids[:-1, :] != ids[1:, :]))
    for row, col in zip(rows, cols):
        y = north - (row + 1) * resolution
        segments.append(((west + col * resolution, y), (west + (col + 1) * resolution, y)))
    if segments:
        ax.add_collection(LineCollection(
            segments, colors="#263238", linewidths=0.28, alpha=0.55, zorder=3,
        ))


def path_segments(paths, outlon, outlat):
    ny, nx = outlon.shape
    valid_indices = np.array([
        1 <= p["ix"] <= nx and 1 <= p["jx"] <= nx and
        1 <= p["iy"] <= ny and 1 <= p["jy"] <= ny for p in paths
    ])
    valid_coordinates = np.zeros(len(paths), dtype=bool)
    segments = np.full((len(paths), 2, 2), np.nan, dtype=np.float64)
    for index in np.flatnonzero(valid_indices):
        path = paths[index]
        sr, sc = path["iy"] - 1, path["ix"] - 1
        dr, dc = path["jy"] - 1, path["jx"] - 1
        start = (outlon[sr, sc], outlat[sr, sc])
        end = (outlon[dr, dc], outlat[dr, dc])
        values = np.array((*start, *end), dtype=np.float64)
        if (not np.all(np.isfinite(values)) or np.any(values == -9999) or
                np.any(values[:3:2] < -180) or np.any(values[:3:2] > 360) or
                np.any(values[1::2] < -90) or np.any(values[1::2] > 90)):
            continue
        # The CSV start position is a coarse cell location; the destination
        # location is the stored outlet and is the same check used by p01-f03b.
        if not np.allclose(end, (path["end_lon"], path["end_lat"]), rtol=0, atol=0.0006):
            raise ValueError(f"Bifurcation CSV path {path['pth_id']} destination disagrees with lonlat.nc outlet")
        segments[index] = (start, end)
        valid_coordinates[index] = True
    return segments, valid_coordinates


def dropped_keys(path: Path):
    with path.open(newline="") as stream:
        rows = list(csv.DictReader(stream))
    return Counter(tuple(int(row[name]) for name in ("ix", "iy", "jx", "jy")) for row in rows), len(rows)


def add_lines(ax, segments, mask, color, width, linestyle, zorder):
    selected = segments[mask]
    if len(selected):
        ax.add_collection(LineCollection(
            selected, colors=color, linewidths=width, linestyles=linestyle,
            alpha=0.9, zorder=zorder,
        ))


def draw_basin_panel(args, panel_id, title, ids, color_ids, geometry, white_mix):
    cmap, norm, categories, valid_color = basin_palette(color_ids, white_mix)
    valid = (ids > 0) & valid_color
    args.output = args.figure_dir / f"{panel_id}-mpi_region_map-{('original' if panel_id == 'f01a' else 'aggregated')}_basins.png"
    fig, ax, cax = create_network_axes(
        geometry, args, f"{panel_id}  {title}", show_colorbar=False,
        reserve_colorbar=False,
    )
    draw_raster(ax, np.ma.masked_where(~valid, color_ids), geometry, cmap, norm)
    draw_id_boundaries(ax, np.where(valid, ids, -9999), geometry)
    handles = [Patch(facecolor=cmap(category - 1), edgecolor="#555555", linewidth=0.25,
                      label=str(category)) for category in categories]
    legend = ax.legend(
        handles=handles, title="Fill: display index (not basin ID)",
        loc="lower left", ncols=min(5, len(handles)), fontsize=5.6,
        title_fontsize=5.8, framealpha=0.92, borderpad=0.35,
        handlelength=1.0, handleheight=0.7, columnspacing=0.65,
    )
    legend.set_zorder(10)
    ax.text(
        0.99, 0.98, "Dark outlines: basin-ID boundaries",
        transform=ax.transAxes, ha="right", va="top", fontsize=5.8,
        bbox={"facecolor": "white", "edgecolor": "none", "alpha": 0.88, "pad": 2},
        zorder=10,
    )
    save_network_panel(fig, ax, cax, args, embed_map_layout=True)
    plt.close(fig)
    basin_count = len(np.unique(ids[ids > 0]))
    print(f"{panel_id}: {basin_count} IDs; fill indices {categories.tolist()}")


def draw_region_panel(args, panel_id, region_count, regions, geometry,
                      network_segments, paths, classes, route_segments,
                      route_coordinates_valid, diagnostic_counter, diagnostic_count):
    allowed = (regions == -9999) | ((regions >= 1) & (regions <= region_count))
    if not np.all(allowed):
        raise ValueError(f"mpireg-{region_count}.nc has IDs outside -9999 and 1..{region_count}")
    valid = (regions >= 1) & (regions <= region_count)
    total = int(np.count_nonzero(valid))
    counts = [int(np.count_nonzero(regions == region)) for region in range(1, region_count + 1)]
    if sum(counts) != total:
        raise ValueError("MPI region counts do not sum to the assigned-cell total")
    cmap = ListedColormap(REGION_COLORS[:region_count], name=f"mpi_regions_{region_count}")
    cmap.set_bad("white")
    norm = BoundaryNorm(np.arange(0.5, region_count + 1.5), cmap.N)
    args.output = args.figure_dir / f"{panel_id}-mpi_region_map-regions_n{region_count}.png"
    fig, ax, cax = create_network_axes(
        geometry, args, f"{panel_id}  MPI Regions (N={region_count})",
        show_colorbar=False, reserve_colorbar=False,
    )
    draw_raster(ax, np.ma.masked_where(~valid, regions), geometry, cmap, norm)
    add_lines(ax, network_segments, np.ones(len(network_segments), dtype=bool),
              NETWORK_COLOR, 0.34, "solid", 4)

    endpoint_keys = [tuple(int(path[name]) for name in ("ix", "iy", "jx", "jy")) for path in paths]
    classified_dropped = Counter(
        key for key, kind in zip(endpoint_keys, classes) if kind == 2
    )
    if classified_dropped != diagnostic_counter:
        raise ValueError(
            f"Dropped-path CSV disagrees with the maintained vector-membership diagnostic for N={region_count}"
        )
    dropped_mask = np.array([key in diagnostic_counter for key in endpoint_keys])
    retained_mask = (classes == 1) & ~dropped_mask & route_coordinates_valid
    dropped_mask &= route_coordinates_valid
    invalid_mask = (classes == 3) & route_coordinates_valid
    add_lines(ax, route_segments, retained_mask, RETAINED_COLOR, 0.58, "solid", 5)
    add_lines(ax, route_segments, invalid_mask, INVALID_COLOR, 0.58, "dotted", 5.2)
    add_lines(ax, route_segments, dropped_mask, DROPPED_COLOR, 1.15, "dashed", 6)

    handles = [
        Line2D([], [], color=NETWORK_COLOR, linewidth=1.0, label="Main channel"),
        Line2D([], [], color=RETAINED_COLOR, linewidth=1.1, label="Bifurcation retained"),
        Line2D([], [], color=DROPPED_COLOR, linewidth=1.5, linestyle="--", label="Dropped pathway"),
        Line2D([], [], color=INVALID_COLOR, linewidth=1.1, linestyle=":", label="Invalid/unassigned"),
    ]
    legend = ax.legend(
        handles=handles, loc="lower left", ncols=2, fontsize=5.4,
        framealpha=0.93, borderpad=0.35, labelspacing=0.3,
        columnspacing=0.7, handlelength=1.5,
    )
    legend.set_zorder(10)
    summary = [f"Assigned cells: {total:,}"]
    summary.extend(
        f"Region {index}: {count:,} ({count / total * 100:.1f}%)"
        for index, count in enumerate(counts, 1)
    )
    summary.append(f"Dropped bifurcations: {diagnostic_count} / {len(paths)}")
    summary.append(f"Invalid/unassigned: {int(np.count_nonzero(classes == 3))}")
    summary.append("Cell counts indicate partition balance, not runtime load.")
    ax.text(
        0.99, 0.98, "\n".join(summary), transform=ax.transAxes,
        ha="right", va="top", fontsize=5.6, linespacing=1.12,
        bbox={"facecolor": "white", "edgecolor": "#777777", "alpha": 0.92, "pad": 3},
        zorder=10,
    )
    save_network_panel(fig, ax, cax, args, embed_map_layout=True)
    plt.close(fig)
    print(f"f01{panel_id[-1]}: N={region_count}; cells={counts}; dropped={diagnostic_count}; invalid={int(np.count_nonzero(classes == 3))}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--map-dir", type=Path, required=True)
    parser.add_argument("--map-work", type=Path, required=True)
    parser.add_argument("--figure-dir", type=Path, required=True)
    parser.add_argument("--west", type=float, required=True)
    parser.add_argument("--east", type=float, required=True)
    parser.add_argument("--south", type=float, required=True)
    parser.add_argument("--north", type=float, required=True)
    parser.add_argument("--panel-height", type=float, default=5.4)
    parser.add_argument("--dpi", type=int, default=200)
    parser.add_argument("--white-mix", type=float, default=0.6)
    args = parser.parse_args()
    if not 0 <= args.white_mix < 1:
        parser.error("--white-mix must be in [0, 1)")

    geometry = read_geometry(args.map_work / "params.nml")
    extent = (args.west, args.east, args.south, args.north)
    if not np.allclose(extent, geometry[3:7], rtol=0, atol=1e-8):
        raise ValueError(f"Figure extent {extent} must match the full map extent {geometry[3:7]}")
    args.max_width = args.max_height = 0.0
    args.figure_width = 0.0
    args.figure_height = args.panel_height
    args.west, args.east, args.south, args.north = extent

    args.figure_dir.mkdir(parents=True, exist_ok=True)
    original = read_raster(args.map_work / "basin.nc", "basin", geometry)
    original_colors = read_raster(args.map_dir / "bsncol.nc", "bsncol", geometry)
    aggregated = read_raster(args.map_work / "bifbsn_mpi.nc", "bifbsn", geometry, "")
    aggregated_colors = read_raster(args.map_work / "bifcol_mpi.nc", "bifcol", geometry, "")
    draw_basin_panel(args, "f01a", "Original Basins", original,
                     original_colors, geometry, args.white_mix)
    draw_basin_panel(args, "f01b", "Aggregated Basins", aggregated,
                     aggregated_colors, geometry, args.white_mix)

    network = read_river_network(
        args.map_dir / "uparea.nc", args.map_work / "nextxy.nc", geometry,
    )
    outlon, outlat = read_outlets(args.map_dir / "lonlat.nc", geometry)
    source_lon = outlon[network.source_rows, network.source_cols]
    source_lat = outlat[network.source_rows, network.source_cols]
    destination_lon = outlon[network.dest_rows, network.dest_cols]
    destination_lat = outlat[network.dest_rows, network.dest_cols]
    main_valid = np.isfinite(np.column_stack((source_lon, source_lat, destination_lon, destination_lat))).all(axis=1)
    main_valid &= (source_lon != -9999) & (source_lat != -9999) & (destination_lon != -9999) & (destination_lat != -9999)
    if not np.all(main_valid):
        raise ValueError(f"{np.count_nonzero(~main_valid)} nextxy links lack valid outlet coordinates")
    main_segments = np.stack((
        np.column_stack((source_lon, source_lat)),
        np.column_stack((destination_lon, destination_lat)),
    ), axis=1)
    paths = read_bifprm_csv(args.map_work / "bifprm.csv")
    nextxy = read_nextxy(args.map_work / "nextxy.nc")
    for region_count in (2, 4):
        regions = read_raster(args.map_work / f"mpireg-{region_count}.nc", "mpireg", geometry, "")
        classes, _ = classify_paths(regions, nextxy, paths)
        route_geometry, route_coordinates_valid = path_segments(paths, outlon, outlat)
        dropped_counter, dropped_count = dropped_keys(
            args.map_work / f"dropped_bifurcation_paths-{region_count}.csv"
        )
        draw_region_panel(
            args, f"f01{'c' if region_count == 2 else 'd'}", region_count,
            regions, geometry, main_segments, paths, classes, route_geometry,
            route_coordinates_valid, dropped_counter, dropped_count,
        )


if __name__ == "__main__":
    main()
