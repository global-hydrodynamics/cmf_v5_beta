#!/usr/bin/env python3
"""Plot the scenario-local upstream-inflow mask and its point cells."""

from __future__ import annotations

import argparse
import csv
import sys
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np
from matplotlib.colors import BoundaryNorm, ListedColormap
from matplotlib.lines import Line2D
from matplotlib.patches import Patch
from matplotlib import patheffects

REPOSITORY = Path(__file__).resolve().parents[3]
RIVER_MAP_SCRIPT = REPOSITORY / "visualization" / "river_map" / "script"
if str(RIVER_MAP_SCRIPT) not in sys.path:
    sys.path.insert(0, str(RIVER_MAP_SCRIPT))

from river_map_common import add_map_arguments, draw_raster, read_geometry, read_map_raster
from river_network_layout import create_network_axes, save_network_panel


MASK_COLORS = ("#FFFFFF", "#E5E5E5", "#EFBB91", "#A6CBE3", "#A6CBE3")
MASK_LABELS = (
    "Outside model domain",
    "Excluded other basins",
    "Excluded upstream area",
    "Active simulation domain",
)


def read_inflow_points(path: Path, values: np.ndarray, geometry) -> list[dict]:
    """Read point labels and verify each one-based cell matches its mask ID."""
    nx, ny = geometry[:2]
    points = []
    identifiers = set()
    cells = set()
    with path.open(newline="", encoding="utf-8-sig") as stream:
        reader = csv.DictReader(stream)
        fields = [field.strip() for field in (reader.fieldnames or [])]
        if len(fields) != len(set(fields)):
            raise ValueError(f"{path}: duplicate columns after trimming padding")
        reader.fieldnames = fields
        required = {"id", "ix", "iy"}
        missing = required.difference(fields)
        if missing:
            raise ValueError(f"{path}: missing required column(s): {', '.join(sorted(missing))}")
        for line_number, row in enumerate(reader, start=2):
            try:
                point_id, ix, iy = int(row["id"]), int(row["ix"]), int(row["iy"])
            except (TypeError, ValueError) as error:
                raise ValueError(f"{path}:{line_number}: id, ix, and iy must be integers") from error
            if point_id <= 0 or point_id in identifiers:
                raise ValueError(f"{path}:{line_number}: point ID must be unique and positive")
            if not (1 <= ix <= nx and 1 <= iy <= ny):
                raise ValueError(f"{path}:{line_number}: point {point_id} lies outside the Map")
            cell = (iy - 1, ix - 1)
            if cell in cells:
                raise ValueError(f"{path}:{line_number}: multiple points use cell ({ix}, {iy})")
            if values[cell] != point_id:
                raise ValueError(
                    f"{path}:{line_number}: point {point_id} at ({ix}, {iy}) does not match upst_mask"
                )
            points.append({"id": point_id, "ix": ix, "iy": iy,
                           "name": (row.get("name") or "").strip() or str(point_id)})
            identifiers.add(point_id)
            cells.add(cell)
    if not points:
        raise ValueError(f"{path}: no inflow points were supplied")
    return points


def make_display_categories(values: np.ndarray) -> np.ndarray:
    """Map raw diagnostic codes to display-only discrete category indices."""
    display = np.full(values.shape, -1, dtype=np.int8)
    categories = ((values == -9999, 0), (values == -3, 1),
                  (values == -2, 2), (values == 0, 3), (values > 0, 4))
    for condition, index in categories:
        display[condition] = index
    if np.any(display < 0):
        unexpected = np.unique(values[display < 0]).tolist()
        raise ValueError(f"upst_mask contains unsupported code(s): {unexpected}")
    return display


def main() -> None:
    """Read the registered overlay, draw categories and point labels, and save."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, required=True, help="Scenario nextxy_inflow.nc")
    parser.add_argument("--points", type=Path, required=True, help="Scenario inflow_points.csv")
    add_map_arguments(parser)
    args = parser.parse_args()

    geometry = read_geometry(args.params)
    _, _, raw = read_map_raster(args.input, "upst_mask", "1", geometry)
    values = raw.filled(-9999).astype(np.int32)
    points = read_inflow_points(args.points, values, geometry)
    mask_ids = set(np.unique(values[values > 0]).tolist())
    point_ids = {point["id"] for point in points}
    if mask_ids != point_ids:
        raise ValueError(f"positive upst_mask IDs {sorted(mask_ids)} do not match CSV IDs {sorted(point_ids)}")
    display = make_display_categories(values)

    cmap = ListedColormap(MASK_COLORS, name="upstream_inflow_mask")
    norm = BoundaryNorm(np.arange(-0.5, len(MASK_COLORS) + 0.5, 1.0), cmap.N)
    fig, ax, cax = create_network_axes(
        geometry, args, "Upstream Inflow Scheme: Simulation Domain",
        show_colorbar=False, reserve_colorbar=False,
    )
    draw_raster(ax, display, geometry, cmap, norm)

    _, _, resolution, west, east, _, north = geometry
    for point in points:
        longitude = west + (point["ix"] - 0.5) * resolution
        latitude = north - (point["iy"] - 0.5) * resolution
        label_offset = (-5, 5) if longitude > (west + east) / 2 else (5, 5)
        horizontal_alignment = "right" if label_offset[0] < 0 else "left"
        ax.scatter(longitude, latitude, s=46, marker="o", color="#B2182B",
                   edgecolor="white", linewidth=1.1, zorder=4)
        label = ax.annotate(
            point["name"], (longitude, latitude), xytext=label_offset,
            textcoords="offset points", ha=horizontal_alignment,
            fontsize=9, color="black", zorder=5,
        )
        label.set_path_effects([patheffects.withStroke(linewidth=2.5, foreground="white")])

    legend_handles = [
        Patch(facecolor=MASK_COLORS[3], edgecolor="#657786", label=MASK_LABELS[3]),
        Patch(facecolor=MASK_COLORS[2], edgecolor="#657786", label=MASK_LABELS[2]),
        Patch(facecolor=MASK_COLORS[1], edgecolor="#657786", label=MASK_LABELS[1]),
        Patch(facecolor=MASK_COLORS[0], edgecolor="#657786", label=MASK_LABELS[0]),
        Line2D([], [], marker="o", linestyle="none", markerfacecolor="#B2182B",
               markeredgecolor="white", markersize=7, label="Inflow point"),
    ]
    # Keep the map's physical size while adding a clear footer for the two-row legend.
    width_inches, height_inches = fig.get_size_inches()
    extra_footer = 0.48
    original_position = ax.get_position()
    axes_height_inches = original_position.height * height_inches
    fig.set_size_inches(width_inches, height_inches + extra_footer, forward=True)
    ax.set_position((original_position.x0,
                     (original_position.y0 * height_inches + extra_footer) /
                     (height_inches + extra_footer),
                     original_position.width,
                     axes_height_inches / (height_inches + extra_footer)))
    if args.figure_height > 0:
        args.figure_height += extra_footer
    fig.legend(handles=legend_handles, loc="lower center", bbox_to_anchor=(0.5, 0.0),
               ncol=3, frameon=False, fontsize=8.5, columnspacing=1.4, handletextpad=0.5)
    save_network_panel(fig, ax, cax, args)
    plt.close(fig)
    print(f"Wrote {args.output}; displayed {len(points)} inflow point(s) at cell centers")


if __name__ == "__main__":
    main()
