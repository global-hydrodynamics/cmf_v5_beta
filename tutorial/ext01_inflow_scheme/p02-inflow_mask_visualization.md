# p02 — Upstream Inflow Map Mask Visualization

## Workflow Summary

- **Inputs:** Phase 1 scenario `nextxy_inflow.nc`, its `inflow_points.csv`, Mekong `params.nml`, and the p01-f01 raster-map helpers.
- **Tasks:** Display the native-grid `upst_mask` categories and verify that inflow points match the active cells bearing their IDs.
- **Outputs:** `f02-inflow_mask.sh`, its Python renderer, and `figure/f02-inflow_mask.png`.

## Agent Workflow

1. Read repository, Tutorial, visualization, and Python guidance; check the confirmed inflow mask meanings and the generated overlay metadata.
2. Reuse the Gallery's geometry reader, registry-aware raster reader, nearest-neighbor raster drawing, and fixed-canvas layout/save helpers. Do not read high-resolution catchments, draw a river network, or add an external basemap.
3. Display `-9999` as outside model domain, `-3` as other-basin exclusion, `-2` as upstream exclusion, `0` as an ordinary active cell, and positive point IDs with the active-cell color. Apply only a display mapping; do not modify `upst_mask` values.
4. Read IDs, one-based `ix`/`iy`, and names from the scenario CSV. Place markers at the corresponding model-cell centers and verify each cell contains the matching positive ID in `upst_mask`.
5. Generate the single-panel Figure through the Tutorial Shell and visually inspect category colors, map orientation/extent, labels, legend, and layout. Correct only display issues.
6. Update this Tutorial's design and records. Do not modify preprocessing science, the Base Map, Gallery assets/catalog, Fortran, or simulation workflows.

## Reproducible command

From any directory, activate the repository Python environment and set the root:

```bash
export CMF_V50_ROOT="/path/to/cmf_v5_beta"
export PATH="$CMF_V50_ROOT/.venv/bin:$PATH"
bash "$CMF_V50_ROOT/tutorial/ext01_inflow_scheme/f02-inflow_mask.sh"
```

The Shell uses the existing `vientiane_ubon` example and writes `figure/f02-inflow_mask.png`.

## Task metadata

- **Task:** DT-0267
- **Branch:** `feature/package-builder`
- **Starting commit:** `a24313518c507b21d2a7f54110442998f6ad4c61`
- **Prior preprocessing:** DT-0265 / VR-0313
- **Prior readability and writer follow-up:** DT-0266 / VR-0314
- **Validation:** VR-0315
- **Level:** L1; visualization only, no scientific or model behavior change.
