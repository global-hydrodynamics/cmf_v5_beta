# CaMa-Flood Visualization Gallery

Browse CaMa-Flood figures explicitly selected for Gallery publication.
Project-local figures are tracked and documented in their project READMEs;
the combined p01-f01 through p01-f06 figures below are the current
Gallery selections.

The maintainer reports that all current scripts under `visualization/` were
operationally exercised in a clean local development environment for β02,
including workflows that use Tutorial-generated model outputs. This does not
mean every input or intermediate is tracked or that every figure can be
regenerated from a fresh clone without first running its documented upstream
workflow. It is operational evidence, not independent scientific validation.

## Interactive exploration

[Map Explorer v3](map_explorer/README.md) adds a persistent map/settings layout,
seven visible catalog-referenced Gallery presets (legacy IDs remain callable),
Square/Landscape/Portrait and center navigation, eight River palettes, grouped
overlay controls and native catmxy catchment-selection
outlines (also in PNG). It is a standalone local browser for
read-only CaMa-Flood coarse/high-resolution rasters, unit catchments, outlet-based
networks, bifurcations and native cell inspection. Backgrounds, networks and
additional overlays can be combined independently. The Unit Catchment Inspector
shows native outlet/area/IDs, layered fldhgt and cached full-regional upstream
counts, with raw diagnostics retained in an expandable section. Explicit Grid /
Catchment selection is background independent; a separate collapsed section
reports High-res pixel values. Visualization/Inspector are separate top-level
modes with persistent controls and collapsible Connectivity. Ordinary automatic
limits use full-reference P5/P95 (pixel-weighted inherited catchment values),
including Gallery/legacy Auto; Log uses positive P5 or 0.01 for nonpositive P5; selected grids use pale lavender dashed outlines. Optional correctly reprojected OSM,
independent palette intervals, assignment-only terrain statistics and an explicit
Apply Aspect Ratio action are documented in the Explorer guide. Local PNG retains
scientific layers/selection and explicitly excludes online tiles.
Run `./visualization/map_explorer/run.sh map/mekong_15min` from the repository
root; PNG/settings export and custom map directories are supported. This tool
is independent of the Figure workflows below.

## Gallery

### p01 — River Map

All River Map network figures use the complete `nextxy` source, retaining every
valid stored connection. Blue → Navy uses the Gallery quartet
`#5E88BE`, `#4F80BF`, `#285A9B`, `#103A70`; it is the default for p01-f03a/f04b.

#### p01-f01 — Raster River Map

![p01-f01 Raster River Map](gallery/p01-f01-raster-river-map.png)

Four raster panels show Mekong upstream drainage area, basin IDs, basin
display colors, and subbasin display colors. See the
[figure script](river_map/f01-raster_river_map.sh)
and the [project explanation](river_map/README.md#p01-f01--raster-river-map).

#### p01-f02 — Line River Map

![p01-f02 Line River Map](gallery/p01-f02-line-river-map.png)

Three panels compare ways to display CaMa-Flood's local and Flexible
Downstream river connections. See the [figure script](river_map/f02-line_river_map.sh)
and the [project explanation](river_map/README.md#p01-f02--line-river-map).

#### p01-f03 — Vector River Map

![p01-f03 Vector River Map](gallery/p01-f03-vector-river-map.png)

Two panels show outlet-to-outlet main-channel links, with the second panel
adding mapped channel and overland bifurcations and catchment-centroid guides.
See the [figure script](river_map/f03-vector_river_map.sh) and the
[project explanation](river_map/README.md#p01-f03--vector-river-map).

#### p01-f04 — River Map Catchment

![p01-f04 River Map Catchment](gallery/p01-f04-river-map-catchment.png)

Two panels combine 1-minute Mekong unit-catchment pixels with the stored
outlet-based main-channel network. **Panel a draws Channel bifurcations only;
panel b draws Channel + Overland bifurcations**, and additionally marks source-defined
main-channel and small-stream pixels. Overland paths are subdued green, with
uniform-width lines and arrows; their stored first-layer bifprm width is zero. Observation stations are omitted. See the
[figure script](river_map/f04-rivmap_catchment.sh) and the
[project explanation](river_map/README.md#p01-f04--river-map-catchment).

#### p01-f05 — High-resolution Background

![p01-f05 High-resolution Background](gallery/p01-f05-high-resolution-background.png)

Six panels compare elevation, a derived eight-neighbor elevation-difference
field, and floodplain height (`flddif`) beneath the same outlet-based
river network. The first row uses grayscale terrain backgrounds and
upstream-area-colored channels; the second uses the `pale_terrain` palette
and black channels. See the [figure script](river_map/f05-hires_background.sh)
and the [project explanation](river_map/README.md#p01-f05--high-resolution-background).


#### p01-f06 — OSM Background

![p01-f06 OSM Background](gallery/p01-f06-OSM_background.png)

OSM and CaMa-Flood vector rivers combine a basin-wide overview (f06a) with a
local map of reported flood-impact places (f06b). Event-specific settings,
localities and candidate observation areas are read from JSON/CSV files. This
Figure supports geographic context and evaluation-area planning; markers are
not observed inundation extents. See the [figure script](river_map/f06-OSM_background.sh)
and [project documentation](river_map/README.md#p01-f06--osm-background).

### p02 — Output Analysis

#### p02-f01 — Discharge Raster

![p02-f01 Discharge Raster](gallery/p02-f01-discharge-raster.png)

The two-panel Figure combines a 2001-09-01 Mekong river-discharge raster with
2000–2001 daily discharge hydrographs for Stung Treng and Prek Kdam. The
Tonle Sap series shows modeled flow reversal as negative `outflw`. Its options
are `discharge_raster-map` (a) and `discharge_raster-hydrograph` (b); see the
[figure script](output_analysis/f01-discharge_raster.sh) and the
[project explanation](output_analysis/README.md#p02-f01--discharge-raster).

#### p02-f02 — Discharge Vector

![p02-f02 Discharge Vector](gallery/p02-f02-discharge-vector.png)

Panels (a) and (b) compare two views of complex signed flow on 2001-09-01.
Both sum signed `pthflw` across all pathway layers and include channel and
overland-only bifurcations. Dashed links have positive width in layer 1;
dotted links have no layer-1 width. Panel `discharge-vector_default` colors
the signed `outflw` and `pthflw` sum without direction markers or sign
reversal. Panel `discharge-vector_direction-aware` uses arrows to show net
path flow direction, including reversals, and colors bifurcations by the
magnitude of their layer sum. Both use `diverge_asymmetry` over 103–108°E,
9–14°N. This pair demonstrates how visualization choices can make reversals
and branching flows easier to interpret.
See the [Figure script](output_analysis/f02-discharge_vector.sh) and the
[project explanation](output_analysis/README.md#p02-f02--discharge-vector).

#### p02-f03 — Flooded Area

![p02-f03 Flooded Area](gallery/p02-f03-flooded-area.png)

Four panels compare raw flooded area (`fldare`), its flooded fraction
(`fldfrc`), temporary flooded fraction with permanent water excluded, and
permanent-water fraction (`prmwat / ctmare`). The three fraction panels share
a 0–1 scale. See the
[Figure script](output_analysis/f03-flooded_area.sh) and the
[project explanation](output_analysis/README.md#p02-f03--flooded-area).

#### p02-f04 — Flood Depth

![p02-f04 Flood Depth](gallery/p02-f04-flood-depth.png)

Two panels compare the 2001-09-01 `flddph` snapshot on the native 15-minute
grid and after 1-minute tributary downscaling. The downscaled panel overlays
positive flood depth on a dark-gray `flddif` background. Both panels share a
0–20 m YlGnBu scale over 102–108°E, 9–15°N. See the
[Figure script](output_analysis/f04-flood_depth.sh) and the
[project explanation](output_analysis/README.md#p02-f04--flood-depth).
