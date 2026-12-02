"""Composable scientific scene shared by Bokeh and Matplotlib export."""

from __future__ import annotations

from typing import NamedTuple
from collections import OrderedDict

from dataclasses import dataclass, field, replace
from pathlib import Path

import numpy as np

from hires import assignment, catchment_edges, discover_tiles
from map_layers import DisplayLayer, colorize, layer_colors, make_layer, raster_subset
from map_products import Products, area_style, split_segments
from background_style import PALE_TERRAIN, apply_opacity, highres_layer, neutral_floodplain_color
from river_network import intersects, automatic_detail
from map_reader import SCHEMA

ENDPOINT_MAX_CELLS = 60
TERMINAL_MARKER_SIZE = 7
MOUTH_MARKER_SIZE = 6
MOUTH_COLOR = "#6489AE"


OVERLAY_DEFAULTS = dict(
    channel=False,
    overland=False,
    outlets=False,
    headwater=False,
    coarse_grid=False,
    catchment_boundaries=False,
    channel_pixels=False,
    channel_pixels_opacity=1.0,
    channel_color="#b2182b",
    overland_color="#999999",
    catchment_boundary_color="#4A4A4A",
    outlet_size=4,
    bif_width=1.5,
    bif_classes=True,
)


class Overlay(NamedTuple):
    segments: np.ndarray
    color: str
    width: object
    label: str
    dash: str = "solid"


DASH_PIXELS = {"solid": (), "dashed": (6, 3), "dotted": (1, 3)}


@dataclass
class Frame:
    images: list = field(default_factory=list)
    main: dict = field(default_factory=lambda: dict(x0=[], y0=[], x1=[], y1=[], width=[], color=[]))
    paths: dict = field(default_factory=lambda: dict(xs=[], ys=[], width=[], color=[]))
    overlays: list = field(default_factory=list)
    points: np.ndarray = field(default_factory=lambda: np.empty((0, 2)))
    arrows: dict = field(default_factory=lambda: dict(x=[], y=[], angle=[], color=[], size=[]))
    point_size: int = 4
    terminal_points: np.ndarray = field(default_factory=lambda: np.empty((0, 2)))
    terminal_location: str = ""
    mouth_points: np.ndarray = field(default_factory=lambda: np.empty((0, 2)))
    layer: object = None
    legend: list = field(default_factory=list)
    diagnostics: list = field(default_factory=list)
    swatches: list = field(default_factory=list)
    network_detail_note: str = ""
    sampling: dict = field(default_factory=dict)
    background_count: int = 1
    background_opacity: float = 1.0  # Shared raster/colorbar presentation, independent of overlays.


def visible_segments(segments, extent):
    return intersects(segments[:, 0, 0], segments[:, 0, 1], segments[:, 1, 0], segments[:, 1, 1], extent)


class Scene:
    def __init__(self, reader):
        self.reader = reader
        self.products = Products(reader)
        self.messages = list(self.products.messages)
        self.tiles = discover_tiles(reader.path, self.messages)
        self._outline_cache = OrderedDict()
        self._guide_cache = OrderedDict()
        self._headwater_masks = {}

    def build(self, extent, name, coarse_layer, network, options, max_side=1200):
        frame = Frame(background_opacity=options.get("background_opacity", 1.0))
        frame.diagnostics.extend(self.messages)
        background = options.get("background", "coarse")
        overlays = {**OVERLAY_DEFAULTS, **options.get("overlays", {})}
        selected_tile = options.get("tile")
        tile = self.tiles.get(selected_tile)
        if background == "coarse":
            if options.get("background_method") == "subbasin_context" and name == "subcol":
                self._subbasin_context(frame, coarse_layer, extent, max_side)
            else:
                image, edges = raster_subset(coarse_layer, self.reader.geometry, extent, max_side)
                frame.images.append((colorize(coarse_layer, image), edges))
                frame.layer = coarse_layer
        elif background != "none":
            if tile is None:
                raise ValueError("Select an available high-resolution source")
            backgrounds, channels = [], []
            common_style = options.get("highres_style")
            for visible_tile in self.visible_tiles(selected_tile, extent):
                before = len(frame.images)
                self._background(
                    frame, visible_tile, background, name, coarse_layer, extent, overlays,
                    options.get("terrain_palette", "gray"), max_side, common_style,
                    options.get("auto_limits_policy", "percentile"),
                    options.get("screen", (max_side,max_side)),
                )
                produced = frame.images[before:]
                backgrounds += produced[:1]
                channels += produced[1:]
                if common_style is None or common_style.get("limits") is None:
                    if frame.layer is not None:
                        common_style = {**(common_style or {}), "limits":[frame.layer.low,frame.layer.high]}
            frame.images = backgrounds + channels
            frame.background_count = len(backgrounds)
        for i in range(min(frame.background_count,len(frame.images))):
            rgba, edges = frame.images[i]
            frame.images[i] = (apply_opacity(rgba, frame.background_opacity), edges)
        native_active = bool(frame.sampling) and len(frame.sampling) == len(self.visible_tiles(selected_tile, extent)) and all(p.native and "catmxy" in self.tiles[k].cog for k,p in frame.sampling.items())
        if overlays["catchment_boundaries"] and options.get("automatic_selection") and not native_active:
            frame.diagnostics.append("Unit Catchment Boundaries disabled in Grid mode; zoom to compatible native COG detail")
        elif overlays["catchment_boundaries"]:
            for boundary_tile in self.visible_tiles(selected_tile,extent):
                self._catchment_boundaries(frame, boundary_tile, extent, max_side, overlays["catchment_boundary_color"])
        if network is not None:
            self._terminal_markers(frame, network, extent)
            curved = options.get("network_geometry") == "gallery_arcs"
            visible = network.visible(self.reader.geometry.extent if curved else extent)
            if curved:
                # Include curves whose bulge enters the viewport even when the
                # straight connector does not. Use conservative Bezier hulls;
                # axes clip graphics, while classification uses the full network.
                cx, cy = self._curve_controls(network, visible, extent)
                x0, y0, x1, y1 = (getattr(network, key)[visible] for key in ("x0", "y0", "x1", "y1"))
                visible = visible[
                    (np.minimum(np.minimum(x0, x1), cx) <= extent[1])
                    & (np.maximum(np.maximum(x0, x1), cx) >= extent[0])
                    & (np.minimum(np.minimum(y0, y1), cy) <= extent[3])
                    & (np.maximum(np.maximum(y0, y1), cy) >= extent[2])
                ]
            if options.get("network_detail", "all") == "auto":
                visible, frame.network_detail_note = automatic_detail(
                    network, visible, options.get("network_budget", 5000)
                )
                frame.diagnostics.append(frame.network_detail_note)
                if "omitted headwater" in frame.network_detail_note:
                    frame.legend.append(frame.network_detail_note)
            else:
                frame.network_detail_note = f"All links: {len(np.unique(network.link_index[visible])):,} visible."
            widths, colors, legend, frame.swatches = area_style(
                network, self.reader, visible, **options.get("network_style", {})
            )
            order = np.argsort(widths, kind="stable")
            ids = visible[order]
            widths = widths[order]
            colors = colors[order]
            frame.main = dict(
                x0=network.x0[ids],
                y0=network.y0[ids],
                x1=network.x1[ids],
                y1=network.y1[ids],
                width=widths,
                color=colors,
            )
            control = None
            if curved:
                control = self._gallery_paths(frame, network, ids, extent)
                frame.legend.append("Gallery connect-type: local straight / flexible curved; stored endpoints retained")
            frame.legend += legend
            arrow_size = options.get("arrow_size", 7 if options.get("arrows") else 0)
            if arrow_size:
                if len(ids) <= 600:
                    dx = network.x1[ids] - network.x0[ids]
                    dy = network.y1[ids] - network.y0[ids]
                    cosine = max(0.05, np.cos(np.deg2rad((extent[2] + extent[3]) / 2)))
                    frame.arrows = dict(
                        x=network.x0[ids] + 0.68 * dx,
                        y=network.y0[ids] + 0.68 * dy,
                        angle=np.arctan2(dy, dx * cosine) - np.pi / 2,
                        color=colors,
                        size=np.full(len(ids), arrow_size),
                    )
                    if control is not None:
                        cx, cy = control
                        t = 0.68
                        frame.arrows["x"] = (
                            (1 - t) ** 2 * network.x0[ids] + 2 * (1 - t) * t * cx + t * t * network.x1[ids]
                        )
                        frame.arrows["y"] = (
                            (1 - t) ** 2 * network.y0[ids] + 2 * (1 - t) * t * cy + t * t * network.y1[ids]
                        )
                        tx = 2 * (1 - t) * (cx - network.x0[ids]) + 2 * t * (network.x1[ids] - cx)
                        ty = 2 * (1 - t) * (cy - network.y0[ids]) + 2 * t * (network.y1[ids] - cy)
                        frame.arrows["angle"] = np.arctan2(ty, tx * cosine) - np.pi / 2
                else:
                    frame.diagnostics.append("Direction heads omitted above 600 visible links; zoom in")
        if background == "none":
            frame.legend.append("No background")
        if overlays["coarse_grid"]:
            self._grid(frame, extent)
        if overlays["channel"] or overlays["overland"]:
            self._bifurcations(frame, extent, overlays)
        if overlays["outlets"] or overlays["headwater"]:
            try:
                a, b = self.products.outlets
                g = self.reader.geometry
                frame.point_size = overlays["outlet_size"]
                if overlays["outlets"] and frame.point_size > 0:
                    valid = (
                        np.isfinite(a)
                        & np.isfinite(b)
                        & (a >= extent[0])
                        & (a <= extent[1])
                        & (b >= extent[2])
                        & (b <= extent[3])
                    )
                    points = np.unique(np.column_stack([a[valid], b[valid]]), axis=0)
                    if len(points) <= 20000:
                        frame.points = points
                        frame.legend.append("Stored outlets: hollow circles")
                    else:
                        frame.diagnostics.append("Outlet markers omitted above 20,000 visible nodes")
                if overlays["headwater"]:
                    self._headwater_guides(frame, network, selected_tile, extent,
                                          options.get("screen", (max_side, max_side)), max_side)
            except (ValueError, OSError, KeyError) as exc:
                frame.diagnostics.append(f"Outlet/guide overlay unavailable: {exc}")
        return frame

    def _terminal_markers(self, frame, network, extent):
        """Zoomed paired-code endpoints; neither code invents a downstream link."""
        g = self.reader.geometry
        spans = ((extent[1]-extent[0])/g.resolution, (extent[3]-extent[2])/g.resolution)
        if max(spans) > ENDPOINT_MAX_CELLS + 1e-8:
            frame.diagnostics.append(f'Endpoint markers hidden above {ENDPOINT_MAX_CELLS} model-grid cells per axis; zoom in')
            return
        paired = (network.nextx == network.nexty) & np.isin(network.nextx, [-10, -9])
        rows, cols = np.where(paired)
        codes = network.nextx[rows, cols]
        if getattr(network, 'representation', 'grid_center') == 'outlet_vector':
            lon, lat = self.products.outlets
            x, y = lon[rows, cols], lat[rows, cols]
            frame.terminal_location = 'stored outlets'
        else:
            x, y = g.lon[cols], g.lat[rows]
            frame.terminal_location = 'computational grid centers'
        valid = np.isfinite(x) & np.isfinite(y)
        if (~valid).any():
            frame.diagnostics.append(f'{int((~valid).sum())} endpoints have no valid {frame.terminal_location}')
        visible = valid & (x >= extent[0]) & (x <= extent[1]) & (y >= extent[2]) & (y <= extent[3])
        terminal = visible & (codes == -10)
        mouths = visible & (codes == -9)
        frame.terminal_points = np.column_stack((x[terminal], y[terminal]))
        frame.mouth_points = np.column_stack((x[mouths], y[mouths]))
        if terminal.any():
            frame.legend.append(f'Stored -10 terminals (-10,-10): small red diamonds at {frame.terminal_location}')
        if mouths.any():
            frame.legend.append(f'Stored -9 mouths (-9,-9): muted blue circles at {frame.terminal_location}')

    def _headwater_guides(self, frame, network, selected, extent, screen, max_side):
        """Native-window centroid to stored outlet: a guide, never a new river link.

        Global scans are avoided. Centroids follow only the displayed native window
        and can change with viewport clipping; full-catchment centroids are not claimed.
        """
        if network is None or 'uparea' not in self.reader.sources:
            frame.diagnostics.append('Headwater guides need a main network and uparea')
            return
        tiles = self.visible_tiles(selected, extent)
        windows = []
        for tile in tiles:
            if 'catmxy' not in tile.files:
                continue
            if 'catmxy' in tile.cog:
                plan = tile.display_plan('catmxy', extent, screen)
                if plan is None or not plan.native:
                    frame.diagnostics.append('Headwater guides: zoom to native detail; no global assignment scan')
                    return
                r0, r1, c0, c1 = plan.native_window
                rows, cols = np.arange(r0, r1), np.arange(c0, c1)
            else:
                subset = tile.subset(extent, max_side)
                if subset is None or not subset[3]:
                    frame.diagnostics.append('Headwater guides: zoom to native detail; no sampled centroids')
                    return
                rows, cols = subset[:2]
            windows.append((tile, rows, cols))
        if not windows:
            frame.diagnostics.append('Headwater guides need native catmxy in the visible tile')
            return
        key = (network.product, tuple(extent), tuple((t.key, t.source_identity) for t, _, _ in windows))
        if key not in self._guide_cache:
            g = self.reader.geometry
            if network.product not in self._headwater_masks:
                incoming = np.bincount(network.dest_rows * g.nx + network.dest_cols, minlength=g.nx*g.ny)
                river = self.reader.read('uparea').astype(float).filled(np.nan) > 0
                self._headwater_masks[network.product] = river.ravel() & (incoming == 0)
            heads = self._headwater_masks[network.product]
            labels, longitude, latitude = [], [], []
            for index, (tile, rows, cols) in enumerate(windows):
                if len(rows)*len(cols) > 2_000_000:
                    frame.diagnostics.append('Headwater guide window exceeds native budget; zoom in')
                    return
                x, y = tile.sample('catmxy', rows, cols)
                valid, _, _ = assignment(x, y, g)
                xx = tile.geometry.west + (cols+.5)*tile.geometry.resolution
                yy = tile.geometry.north - (rows+.5)*tile.geometry.resolution
                # As with raster composition, later tiles win any geographic overlap.
                for later, _, _ in windows[index+1:]:
                    h = later.geometry
                    valid &= ~((xx[None,:] >= h.west) & (xx[None,:] < h.east)
                               & (yy[:,None] > h.south) & (yy[:,None] <= h.north))
                rr, cc = np.where(valid)
                ids = (y[valid].astype('i8')-1)*g.nx + x[valid].astype('i8')-1
                keep = heads[ids]
                labels.append(ids[keep]); longitude.append(xx[cc[keep]]); latitude.append(yy[rr[keep]])
            ids, inverse, counts = np.unique(np.concatenate(labels), return_inverse=True, return_counts=True)
            lon, lat = np.concatenate(longitude), np.concatenate(latitude)
            lat = np.bincount(inverse, weights=lat, minlength=len(ids))/counts
            if g.periodic:
                # Circular mean prevents a seam-straddling centroid moving to Greenwich.
                angle = np.deg2rad(lon)
                lon = np.rad2deg(np.arctan2(np.bincount(inverse, weights=np.sin(angle), minlength=len(ids)),
                                           np.bincount(inverse, weights=np.cos(angle), minlength=len(ids))))
                lon = g.west + (lon-g.west) % 360
            else:
                lon = np.bincount(inverse, weights=lon, minlength=len(ids))/counts
            outlon, outlat = self.products.outlets
            destx, desty = outlon.ravel()[ids], outlat.ravel()[ids]
            valid = np.isfinite(destx) & np.isfinite(desty)
            x0, y0, x1, y1, _ = split_segments(g, lon[valid], lat[valid], destx[valid], desty[valid], ids[valid])
            segments = np.stack((np.column_stack((x0, y0)), np.column_stack((x1, y1))), axis=1)
            self._guide_cache[key] = segments[visible_segments(segments, extent)]
            while len(self._guide_cache) > 8:
                self._guide_cache.popitem(last=False)
        self._guide_cache.move_to_end(key)
        segments = self._guide_cache[key]
        frame.overlays.insert(0, Overlay(segments, '#888888', .65,
            'Headwater guides: visible-window native pixel centroid to stored outlet (not channel geometry)'))

    def visible_tiles(self, selected, extent):
        tile = self.tiles.get(selected)
        if tile is None:
            return []
        # Same declared resolution family only; draw lexical order, later tile wins overlaps.
        family = str(Path(selected).parent)
        return [t for key,t in sorted(self.tiles.items())
                if str(Path(key).parent) == family and abs(t.geometry.resolution-tile.geometry.resolution) < 1e-12
                and t.geometry.west < extent[1] and t.geometry.east > extent[0]
                and t.geometry.south < extent[3] and t.geometry.north > extent[2]]

    def tile_at(self, lon, lat, selected, extent):
        return next((t for t in reversed(self.visible_tiles(selected,extent)) if t.geometry.cell(lon,lat)), None)

    @staticmethod
    def _curve_controls(network, ids, extent):
        x0, y0, x1, y1 = (getattr(network, key)[ids] for key in ("x0", "y0", "x1", "y1"))
        cosine = max(0.05, np.cos(np.deg2rad((extent[2] + extent[3]) / 2)))
        bend = 0.22 * network.flexible[network.link_index[ids]]
        return (x0 + x1) / 2 + bend * (y1 - y0) / cosine, (y0 + y1) / 2 - bend * (x1 - x0) * cosine

    def _gallery_paths(self, frame, network, ids, extent):
        x0, y0, x1, y1 = (getattr(network, key)[ids] for key in ("x0", "y0", "x1", "y1"))
        cx, cy = self._curve_controls(network, ids, extent)
        bend = network.flexible[network.link_index[ids]]
        # Quadratic Arc3 connector in physical display coordinates, not a new river path.
        for i in range(len(ids)):
            t = np.linspace(0, 1, 17) if bend[i] else np.array([0.0, 1.0])
            frame.paths["xs"].append((1 - t) ** 2 * x0[i] + 2 * (1 - t) * t * cx[i] + t * t * x1[i])
            frame.paths["ys"].append((1 - t) ** 2 * y0[i] + 2 * (1 - t) * t * cy[i] + t * t * y1[i])
        frame.paths["width"] = frame.main["width"]
        frame.paths["color"] = frame.main["color"]
        return cx, cy

    def _subbasin_context(self, frame, layer, extent, max_side):
        classes = self.reader.read("bsncol").astype(float).filled(np.nan)
        valid = np.isfinite(classes) & (classes >= 1) & (classes <= 10)
        subcol = self.reader.read("subcol").astype(float).filled(np.nan)
        assigned = valid & np.isfinite(subcol) & (subcol >= 1) & (subcol <= 10)
        display = replace(layer, image=np.where(assigned, layer.image, np.nan))
        image, edges = raster_subset(display, self.reader.geometry, extent, max_side)
        rgba = colorize(display, image)
        coverage, _ = raster_subset(replace(layer, image=valid.astype(float)), self.reader.geometry, extent, max_side)
        rgba[~np.isfinite(image)] = np.uint32(0xFFFFFFFF)
        rgba[(coverage > 0) & ~np.isfinite(image)] = np.asarray([179, 179, 179, 255], dtype="u1").view("<u4")[0]
        frame.images.append((rgba, edges))
        frame.layer = display
        g = self.reader.geometry
        r, c = np.where(valid[:, :-1] & valid[:, 1:] & (classes[:, :-1] != classes[:, 1:]))
        x, y = g.west + (c + 1) * g.resolution, g.north - r * g.resolution
        vertical = np.stack((np.c_[x, y], np.c_[x, y - g.resolution]), axis=1)
        r, c = np.where(valid[:-1] & valid[1:] & (classes[:-1] != classes[1:]))
        x, y = g.west + c * g.resolution, g.north - (r + 1) * g.resolution
        horizontal = np.stack((np.c_[x, y], np.c_[x + g.resolution, y]), axis=1)
        segments = np.concatenate((vertical, horizontal))
        frame.overlays.append(
            Overlay(
                segments[visible_segments(segments, extent)],
                "#000000",
                0.35,
                "bsncol display-class edges (not unique basin identities)",
            )
        )
        frame.legend.append("Subcol pastel inside valid bsncol coverage; unassigned gray, missing coverage white")

    def _background(
        self,
        frame,
        tile,
        mode,
        name,
        coarse_layer,
        extent,
        overlays,
        terrain_palette,
        max_side,
        style=None,
        reference_policy="percentile",
        screen=None,
    ):
        field = "catmxy" if mode == "catchment" else "elevtn" if mode == "difference" else mode
        plan = tile.display_plan(field, extent, screen or (max_side,max_side))
        field_cog = plan is not None
        if plan is None and tile.cog:
            # Missing optional field: sample its fallback on the same bounded display
            # window, while any available COG masks still use their own overviews.
            plan = tile.display_plan(next(iter(tile.cog)), extent, screen or (max_side,max_side))
        if plan is not None:
            r0,r1,c0,c1 = plan.native_window
            rows = r0 + ((np.arange(plan.shape[0])+.5)*(r1-r0)/plan.shape[0]).astype(int)
            cols = c0 + ((np.arange(plan.shape[1])+.5)*(c1-c0)/plan.shape[1]).astype(int)
            subset = rows,cols,plan.edges,plan.native
            if field_cog:
                frame.sampling[tile.key] = plan
            else:
                frame.diagnostics.append(f"{tile.key}: explicit field fallback; Grid selection")
            frame.diagnostics.append(f"{tile.key}: COG overview ×{plan.factor}; raster {plan.shape[1]}×{plan.shape[0]}; "
                                     + ("native pixels without decimation" if plan.native else "display decimated; Grid selection"))
            if mode == "difference" and not plan.native:
                frame.diagnostics.append("Native 8-neighbor elevation difference requires native detail; zoom in. No overview-derived difference substituted.")
                return
        else:
            subset = tile.subset(extent, max_side)
            frame.diagnostics.append(f"{tile.key}: explicit NetCDF/Binary fallback; native COG interaction unavailable")
        def read(field_name):
            if plan is not None and field_name in tile.cog:
                return tile.display(field_name, plan)
            return tile.sample(field_name, rows, cols)

        if subset is None:
            frame.diagnostics.append("View lies outside selected high-resolution tile")
            return
        rows, cols, edges, native = subset
        x = y = valid = land = None
        if mode == "catchment" and "catmxy" not in tile.files:
            raise ValueError(f"{tile.key}: no catmxy assignment product")
        if "catmxy" in tile.files and (mode == "catchment" or overlays["channel_pixels"]):
            x, y = read("catmxy")
            valid, land, invalid = assignment(x, y, self.reader.geometry)
            if np.any(invalid):
                frame.diagnostics.append(f"{int(invalid.sum())} displayed assignment pairs invalid; excluded")
        if mode == "catchment":
            image = np.full(valid.shape, np.nan)
            rr, cc = np.where(valid)
            if SCHEMA[name].categorical:
                source = coarse_layer.image
            else:
                # Retain native finite values for custom Linear; Log clipping is
                # a separate display operation, never a source-data edit.
                source = self.reader.read(name).astype(float).filled(np.nan) * SCHEMA[name].factor
            image[rr, cc] = source[y[rr, cc] - 1, x[rr, cc] - 1]
            if SCHEMA[name].categorical:
                layer = DisplayLayer(
                    image,
                    coarse_layer.palette,
                    coarse_layer.low,
                    coarse_layer.high,
                    False,
                    coarse_layer.categories,
                    coarse_layer.label + " inherited by assigned unit catchment",
                )
            else:
                layer = highres_layer(
                    image, self.reader, tile, mode, name, coarse_layer, style, terrain_palette, reference_policy
                )
            image = layer.image
            rgba = colorize(layer, image)
            rgba[~np.isfinite(image)] = np.uint32(0xFFFFFFFF)
            rgba[land] = np.array([217, 217, 217, 255], dtype="u1").view("<u4")[0]
            frame.legend.append(
                "Inherited-field reference: manual limits" if (style or {}).get("limits") is not None
                else "Inherited-field automatic reference: approximate P5/P95 from fixed sparse native samples"
                if tile.sparse_statistics else "Inherited-field automatic reference: pixel-weighted full-tile assigned P5/P95"
            )
            frame.legend.append("Unassigned land catmxy=-999: gray; other missing: white")
            frame.legend.append(
                f"{name}: coarse-cell attribute inherited across catchment, not a local pixel measurement"
            )
        else:
            if mode not in ("elevtn", "difference", "flddif"):
                raise ValueError("Unknown high-resolution background")
            image = read(mode) if mode != "difference" else tile.sample(mode,rows,cols)
            raw_image = image
            layer = highres_layer(
                image, self.reader, tile, mode, name, coarse_layer, style, terrain_palette, reference_policy
            )
            image = layer.image
            rgba = colorize(layer, image)
            rgba[~np.isfinite(image)] = np.uint32(0xFFFFFFFF)
            if mode == "flddif":
                elevation = read("elevtn")
                fill = ~np.isfinite(raw_image) & np.isfinite(elevation)
                rgba[fill] = neutral_floodplain_color(style, terrain_palette)
                frame.legend.append("Missing flddif + valid elevation: neutral fill; both missing: blank")
            if (style or {}).get("limits") is not None:
                reference = "manual limits"
            else:
                reference = ("Approximate P5/P95 from fixed sparse native samples" if tile.sparse_statistics
                             else "Full-tile assigned-pixel P5/P95") + (
                    "; Log lower=P5 if positive, otherwise 0.01" if layer.logarithmic else ""
                )
            frame.legend.append(
                f"{tile.key} {reference}: {layer.low:.4g}/{layer.high:.4g} m; "
                + (style or {}).get("scale", "gallery")
                + " display normalization"
            )
        if layer.logarithmic:
            frame.diagnostics.append(
                f"Log display saturates positive values below {layer.low:g}; nonpositive values are masked except legacy Gallery; native values unchanged"
            )
        frame.layer = layer
        frame.images.append((rgba, edges))
        if overlays["channel_pixels"]:
            if "visual" in tile.files:
                visual = read("visual")
                channel = np.zeros(rgba.shape, dtype="<u4")
                mask = valid if valid is not None else np.ones(rgba.shape, dtype=bool)
                for code, color in [(10, [131, 198, 237, 255]), (7, [199, 166, 221, 255])]:
                    channel[mask & (visual == code)] = np.asarray(color, dtype="u1").view("<u4")[0]
                # A separate image keeps channel opacity independent of raster alpha.
                frame.images.append((apply_opacity(channel, overlays["channel_pixels_opacity"]), edges))
                frame.legend.append("FLOW pixels: blue=main channel (10), lavender=small stream (7)")
                if not native:
                    frame.diagnostics.append(
                        "Channel Pixels are sampled at this zoom; thin channels may be omitted. Zoom in for native pixels."
                    )
                if valid is None:
                    frame.diagnostics.append("Visual codes shown without catmxy; no assignment inferred")
            else:
                frame.diagnostics.append("Selected tile has no signed Int8 visual product")

    def _catchment_boundaries(self, frame, tile, extent, max_side, color="#4A4A4A"):
        """Assignment-pair overlay independent of the chosen background/variable."""
        if tile is None or "catmxy" not in tile.files:
            frame.diagnostics.append("Unit Catchment Boundaries need catmxy in the selected tile")
            return
        if tile.cog and (tile.key not in frame.sampling or not frame.sampling[tile.key].native or "catmxy" not in tile.cog):
            frame.diagnostics.append("Unit Catchment Boundaries disabled in Grid/overview mode; zoom to native COG detail")
            return
        if tile.cog:
            plan = frame.sampling[tile.key]
            r0,r1,c0,c1 = plan.native_window
            subset = np.arange(r0,r1),np.arange(c0,c1),plan.edges,True
        else:
            subset = tile.subset(extent, max_side)
        if subset is None:
            frame.diagnostics.append("Unit Catchment Boundaries: outside selected tile")
            return
        rows, cols, edges, native = subset
        if not native:
            frame.diagnostics.append("Catchment outlines omitted in sampled view; zoom in to native detail")
            return
        key = (tile.key,tile.source_identity,tuple(edges))
        if key in self._outline_cache:
            segments = self._outline_cache[key]
            self._outline_cache.move_to_end(key)
        else:
            x, y = tile.sample("catmxy", rows, cols)
            valid, _, _ = assignment(x, y, self.reader.geometry)
            edge_count = np.count_nonzero(valid[:,:-1] & valid[:,1:] & ((x[:,:-1]!=x[:,1:]) | (y[:,:-1]!=y[:,1:])))
            edge_count += np.count_nonzero(valid[:-1] & valid[1:] & ((x[:-1]!=x[1:]) | (y[:-1]!=y[1:])))
            segments = catchment_edges(x, y, valid, edges) if edge_count <= 100000 else None
            self._outline_cache[key] = segments
            while len(self._outline_cache) > 8:
                self._outline_cache.popitem(last=False)
        if segments is not None:
            frame.overlays.insert(0, Overlay(segments, color, 0.65, "Native unit-catchment assignment boundaries"))
        else:
            frame.diagnostics.append("Catchment outlines omitted above 100,000 native edges; zoom in")

    def _grid(self, frame, extent):
        """Render every native computational edge or none; never decimate lines."""
        g = self.reader.geometry

        def index(value):
            # Coordinate arithmetic at minute spacing can straddle an integer by
            # roundoff. Snap only negligible grid-index error, not partial cells.
            nearest = round(value)
            return float(nearest) if abs(value - nearest) <= 1e-8 else value

        columns = max(0., min(extent[1], g.east) - max(extent[0], g.west)) / g.resolution
        rows = max(0., min(extent[3], g.north) - max(extent[2], g.south)) / g.resolution
        if not columns or not rows:
            return
        # Count cell-width spans, so panning alone cannot toggle visibility.
        # Tolerate sub-pixel rounding of minute spacing in serialized metadata.
        if columns >= 30 - 1e-5 or rows >= 30 - 1e-5:
            frame.diagnostics.append(
                f"Coarse Grid hidden: span {columns:g} columns × {rows:g} rows; "
                "30 or more cells on either axis. Zoom in for all native grid lines."
            )
            return
        c0 = max(0, int(np.ceil(index((extent[0] - g.west) / g.resolution))))
        c1 = min(g.nx, int(np.floor(index((extent[1] - g.west) / g.resolution))))
        r0 = max(0, int(np.ceil(index((g.north - extent[3]) / g.resolution))))
        r1 = min(g.ny, int(np.floor(index((g.north - extent[2]) / g.resolution))))
        xs = g.west + np.arange(c0, c1 + 1) * g.resolution
        ys = g.north - np.arange(r0, r1 + 1) * g.resolution
        if not len(xs) and not len(ys):
            return  # Deep zoom entirely inside one computational cell.
        segments = np.asarray(
            [[[x, extent[2]], [x, extent[3]]] for x in xs]
            + [[[extent[0], y], [extent[1], y]] for y in ys], dtype=float
        )
        frame.overlays.insert(0, Overlay(segments, "#b0b0b0", 0.4, "Coarse-grid boundaries"))

    def _bifurcations(self, frame, extent, options):
        try:
            data = self.products.bifurcations
            for channel, label, color in [
                (True, "Channel bifurcations", options["channel_color"]),
                (False, "Overland bifurcations", options["overland_color"]),
            ]:
                if not options["channel" if channel else "overland"]:
                    continue
                mask = data["channel"] == channel
                original = np.flatnonzero(mask)
                s = data["segments"][mask]
                x0, y0, x1, y1, ids = split_segments(
                    self.reader.geometry, s[:, 0, 0], s[:, 0, 1], s[:, 1, 0], s[:, 1, 1], original
                )
                visible = intersects(x0, y0, x1, y1, extent)
                s = np.stack(
                    [np.column_stack([x0[visible], y0[visible]]), np.column_stack([x1[visible], y1[visible]])], axis=1
                )
                widths = np.full(visible.sum(), float(options["bif_width"]))
                if channel and options["bif_classes"] and mask.any():
                    cuts = np.quantile(np.log10(data["first_width"][mask]), (0.25, 0.5, 0.75))
                    classes = np.digitize(np.log10(data["first_width"][ids[visible]]), cuts)
                    widths *= 1 + classes / 2
                order = np.argsort(widths, kind="stable")
                frame.overlays.append(
                    Overlay(
                        s[order],
                        color,
                        widths[order],
                        label + f" ({int(mask.sum())} unique total)",
                        "dashed" if channel else "dotted",
                    )
                )
            frame.diagnostics.append("Bifurcations: " + str(data["stats"]))
        except (ValueError, OSError, KeyError) as exc:
            frame.diagnostics.append(f"Bifurcations unavailable: {exc}")

    def inspect(self, lon, lat, tile_key, cog_only=False):
        tile = self.tiles.get(tile_key)
        if tile is None:
            return {}, None
        cell = tile.geometry.cell(lon, lat)
        if cell is None:
            return {
                "high-resolution source": tile.key,
                "high-resolution storage": tile.storage,
                "assignment status": "outside selected tile",
            }, None
        row, col = cell
        result = {
            "high-resolution source": tile.key,
            "high-resolution storage": tile.storage,
            "native hires ix (1-based)": col + 1,
            "native hires iy (1-based)": row + 1,
        }
        assigned = None
        if "catmxy" in tile.files:
            x, y = tile.sample("catmxy", np.array([row]), np.array([col]))[:, 0, 0]
            valid, land, invalid = assignment(np.asarray(x), np.asarray(y), self.reader.geometry)
            result.update(
                {
                    "assigned coarse ix (1-based)": int(x),
                    "assigned coarse iy (1-based)": int(y),
                    "assignment status": (
                        "assigned"
                        if valid
                        else "unassigned land" if land else "invalid pair" if invalid else "other background"
                    ),
                }
            )
            if valid:
                assigned = int(y) - 1, int(x) - 1
                g = self.reader.geometry
                result.update(
                    {"assigned " + k: v for k, v in self.reader.inspect(g.lon[int(x) - 1], g.lat[int(y) - 1]).items()}
                )
        for name in ("elevtn", "flddif", "visual", "catmz100", "uparea", "rivwth"):
            if name in tile.files and (not cog_only or name in tile.cog):
                value = tile.sample(name, np.array([row]), np.array([col]))[0, 0]
                result[
                    f"native hires {name}"
                    + (" [stored code]" if name in ("visual", "catmz100") else " [km²]" if name == "uparea" else " [m]")
                ] = (float(value) if np.isfinite(value) else None)
        if "elevtn" in tile.files and (not cog_only or "elevtn" in tile.cog):
            value = tile.sample("difference", np.array([row]), np.array([col]))[0, 0]
            result["derived max 8-neighbor elevation difference [m], NOT slope"] = (
                float(value) if np.isfinite(value) else None
            )
        return result, assigned


def export_scene(
    reader,
    frame,
    extent,
    path,
    selected_point=None,
    selected_segments=None,
    selected_boundary=None,
    selected_coarse_outline=None,
    pins=None,
    line_width_scale=1.0,
    font_size_scale=1.0,
):
    from matplotlib.figure import Figure
    from matplotlib.backends.backend_agg import FigureCanvasAgg
    from matplotlib.collections import LineCollection
    from matplotlib.cm import ScalarMappable
    from matplotlib.lines import Line2D

    g = reader.geometry
    w, e, s, n = extent
    ratio = (e - w) * max(0.05, np.cos(np.deg2rad((s + n) / 2))) / (n - s)
    figure = Figure(
        figsize=(float(np.clip(8 * ratio, 6, 15)) * font_size_scale, 9 * font_size_scale),
        layout="constrained",
    )
    FigureCanvasAgg(figure)
    ax = figure.add_subplot()
    ax.set_facecolor("#f5f7fa")
    for rgba, edges in frame.images:
        image = np.ascontiguousarray(rgba).view("u1").reshape((*rgba.shape, 4))
        ax.imshow(image, extent=edges, origin="upper", interpolation="nearest")
    if frame.layer is not None:
        cmap, norm = layer_colors(frame.layer)
        bar = figure.colorbar(ScalarMappable(norm=norm, cmap=cmap), ax=ax, shrink=0.8, alpha=frame.background_opacity)
        bar.ax.set_facecolor(ax.get_facecolor())
        bar.set_label(frame.layer.label)
        if len(frame.layer.categories):
            ticks = np.unique(
                np.linspace(0, len(frame.layer.categories) - 1, min(16, len(frame.layer.categories))).astype(int)
            )
            bar.set_ticks(ticks, labels=[str(int(frame.layer.categories[i])) for i in ticks])
    m = frame.main
    segments = np.stack([np.column_stack([m["x0"], m["y0"]]), np.column_stack([m["x1"], m["y1"]])], axis=1)
    if frame.paths["xs"]:
        segments = [np.column_stack([x, y]) for x, y in zip(frame.paths["xs"], frame.paths["ys"])]
    ax.add_collection(LineCollection(segments, colors=m["color"], linewidths=np.asarray(m["width"]) * 0.75, zorder=3))
    from matplotlib import rc_context

    for overlay in frame.overlays:
        # Absolute browser-pixel patterns, converted to points at export160dpi.
        dash = DASH_PIXELS[overlay.dash]
        linestyle = (0, tuple(v * 72 / 160 for v in dash)) if dash else "solid"
        with rc_context({"lines.scale_dashes": False}):
            ax.add_collection(
                LineCollection(
                    overlay.segments,
                    colors=overlay.color,
                    linewidths=np.asarray(overlay.width) * 0.75,
                    linestyles=linestyle,
                    capstyle="round" if overlay.dash == "dotted" else "butt",
                    zorder=4,
                )
            )
    if len(frame.terminal_points):
        ax.scatter(*frame.terminal_points.T, marker='D', s=(TERMINAL_MARKER_SIZE*72/160)**2,
                   facecolors='#D73027', edgecolors='white', linewidths=.4, zorder=6)
    if len(frame.mouth_points):
        ax.scatter(*frame.mouth_points.T, marker='o', s=(MOUTH_MARKER_SIZE*72/160)**2,
                   facecolors=MOUTH_COLOR, edgecolors='white', linewidths=.35, alpha=.7, zorder=6)
    if len(frame.points):
        ax.scatter(
            *frame.points.T,
            s=(frame.point_size * 72 / 160) ** 2,
            facecolors="white",
            edgecolors="#555555",
            linewidths=0.4,
            zorder=6,
        )
    if len(frame.arrows["x"]):
        # Same directed point/angle as browser. Matplotlib marker rotation uses
        # display angles, so arrows are explicit rotated triangles.
        for x, y, angle, color, size in zip(
            frame.arrows["x"], frame.arrows["y"], frame.arrows["angle"], frame.arrows["color"], frame.arrows["size"]
        ):
            # scatter area is points²; convert browser-pixel diameter at export160dpi.
            ax.scatter(
                [x], [y], marker=(3, 0, np.degrees(angle)), s=(size * 72 / 160) ** 2, linewidths=0, c=[color], zorder=5
            )
    if selected_point is not None:
        ax.plot(*selected_point, "o", mfc="none", mec="#FFD400", ms=9, mew=2, zorder=8)
    if selected_segments is not None and len(selected_segments):
        ax.add_collection(LineCollection(selected_segments, colors="#FFD400", linewidths=2.2, zorder=8))
        cosine = max(0.05, np.cos(np.deg2rad((s + n) / 2)))
        for start, end in selected_segments:
            angle = np.arctan2(end[1] - start[1], (end[0] - start[0]) * cosine) - np.pi / 2
            ax.scatter(
                [end[0]],
                [end[1]],
                marker=(3, 0, np.degrees(angle)),
                s=(15 * 72 / 160) ** 2,
                linewidths=0,
                c=["#FFD400"],
                zorder=8.2,
            )
    if selected_coarse_outline is not None:
        with rc_context({"lines.scale_dashes": False}):
            ax.add_collection(
                LineCollection(
                    selected_coarse_outline,
                    colors="#D8C8F0",
                    linewidths=3 * 72 / 160,
                    alpha=1,
                    linestyles=(0, (6 * 72 / 160, 3 * 72 / 160)),
                    zorder=9,
                )
            )
    if selected_boundary is not None:
        # Same native exposed edges as the dedicated browser selection glyph.
        # Matplotlib clips at axes limits; the viewport never delineates it.
        from matplotlib import rc_context

        with rc_context({"lines.scale_dashes": False}):
            ax.add_collection(
                LineCollection(
                    selected_boundary.segments,
                    colors="#FF7F00",
                    linewidths=3 * 72 / 160,
                    linestyles="solid",
                    zorder=10,
                )
            )
    if pins is not None:
        from matplotlib import font_manager
        pin_font = None
        for family in ("Noto Sans CJK JP", "Yu Gothic", "Meiryo", "Hiragino Sans", "DejaVu Sans"):
            try:
                pin_font = font_manager.FontProperties(fname=font_manager.findfont(family, fallback_to_default=False))
                break
            except ValueError:
                continue
        # Pins mark original clicks, independent of stored outlets / river cells.
        for x, y, label, color, size in zip(pins["x"], pins["y"], pins["label"], pins["color"], pins["size"]):
            ax.scatter([x], [y], s=(size * 72 / 160)**2, c=[color], edgecolors="white", zorder=12)
            ax.annotate(label, (x, y), xytext=(5, 4), textcoords="offset points", color="#3B1464",
                        weight="bold", fontproperties=pin_font, annotation_clip=True, zorder=13,
                        bbox=dict(facecolor="white", alpha=.85, edgecolor="none", pad=1))
    ax.set(
        xlim=(w, e),
        ylim=(s, n),
        xlabel="Longitude [°]",
        ylabel="Latitude [°]",
        title=f"CaMa-Flood · {reader.path.name}",
    )
    ax.set_aspect(1 / max(0.05, np.cos(np.deg2rad((s + n) / 2))))
    handles = [Line2D([], [], color=color, lw=width, label=label) for label, color, width in frame.swatches]
    handles += [Line2D([], [], color=o.color, lw=1, linestyle=o.dash, label=o.label) for o in frame.overlays]
    if len(frame.terminal_points):
        handles.append(Line2D([], [], marker='D', mfc='#D73027', mec='white', ls='none',
                              label='Stored -10 terminals (-10,-10)'))
    if len(frame.mouth_points):
        handles.append(Line2D([], [], marker='o', mfc=MOUTH_COLOR, mec='white', alpha=.7, ls='none',
                              label='Stored -9 mouths (-9,-9)'))
    if len(frame.points):
        handles.append(Line2D([], [], marker="o", mfc="white", mec="#555555", ls="none", label="Stored outlets"))
    if selected_coarse_outline is not None:
        handles.append(
            Line2D(
                [],
                [],
                color="#D8C8F0",
                lw=3 * 72 / 160,
                alpha=1,
                ls="--",
                label="Selected computational coarse grid cell",
            )
        )
    if selected_boundary is not None:
        handles.append(
            Line2D(
                [],
                [],
                color="#FF7F00",
                lw=3 * 72 / 160,
                ls="-",
                label=f"Selected stored unit catchment ({selected_boundary.pixel_count:,} visible-window pixels)",
            )
        )
    if handles:
        ax.legend(handles=handles, loc="lower left", fontsize=6)
    figure.supxlabel("\n".join(frame.legend), fontsize=7)
    from rendering_style import scale_matplotlib_figure

    scale_matplotlib_figure(figure, line_width_scale, font_size_scale, font_size_scale)
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    figure.savefig(path, dpi=160)
    return path
