# Phase 1 — Inflow Mask Figure Work Report

Added `f02-inflow_mask.sh` and `script/f02-inflow_mask.py`. The Python renderer reuses the Gallery's `read_geometry`, `read_map_raster`, `draw_raster`, `create_network_axes`, and `save_network_panel`; only categorical mask display, point CSV reading/checking, point labels, and a categorical legend are Tutorial-specific. Raster display codes do not alter the input mask. The script verifies point IDs against the positive `upst_mask` cells and plots cell centers from the one-based Fortran indices.

The first rendering showed the legend overlapping the longitude label and the Ubon label near the east edge. The final rendering adds footer space without changing the map's physical plotting area and directs labels toward the map center. Figure 2 was regenerated from the existing Mekong scenario overlay and visually reviewed. `tutorial_design.md` now documents when to run the Figure and where it writes its output.

No preprocessing, external basemap, river network, high-resolution layers, Gallery publication, Fortran build, or simulation was performed. The Figure verifies the display of the representative overlay; it does not independently validate the upstream-mask algorithm or model behavior.
