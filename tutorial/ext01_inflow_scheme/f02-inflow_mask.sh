#!/bin/sh
set -eu

# This Figure lets you inspect the native-grid result of the upstream-inflow
# Map preprocessing before using the scenario overlay in a simulation. It shows
# which cells remain active, which upstream cells or other basin groups were
# excluded, and where each inflow cell lies. It reads the existing
# nextxy_inflow.nc and inflow_points.csv; it does not rerun Map preprocessing.
# The output is a single map at the Base Map's native 15-minute resolution.

# CaMa-Flood general setting (check CMF root, import CMF common shell functions)
PYTHON_CMD="python3"
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
TUTORIAL_DIR="$CMF_V50_ROOT/tutorial/ext01_inflow_scheme"
MAPDIR="$CMF_V50_ROOT/map/mekong_15min"
INFLOWTAG="vientiane_ubon"
INFLOW_MAP="$TUTORIAL_DIR/map/$INFLOWTAG/nextxy_inflow.nc"
INFLOW_POINTS="$TUTORIAL_DIR/inflow/$INFLOWTAG/inflow_points.csv"
WEST=90
EAST=110
SOUTH=5
NORTH=35
FIG_WIDTH=0
FIG_HEIGHT=8
DPI=200
FIGURE_DIR="$TUTORIAL_DIR/figure"
OUTPUT="$FIGURE_DIR/f02-inflow_mask.png"
# ----------------------------------------------------------------------
# User settings end here. Figure generation follows.
# ----------------------------------------------------------------------

cmf_check_init "Visualize the upstream-inflow Map mask"
mkdir -p "$FIGURE_DIR"
cmf_check_step 1 1 "Draw the native-grid mask and inflow points"
PYTHONPATH="$CMF_V50_ROOT/visualization/river_map/script${PYTHONPATH:+:$PYTHONPATH}" \
    "$PYTHON_CMD" "$TUTORIAL_DIR/script/f02-inflow_mask.py" \
    --input "$INFLOW_MAP" --points "$INFLOW_POINTS" \
    --params "$MAPDIR/params.nml" \
    --west "$WEST" --east "$EAST" --south "$SOUTH" --north "$NORTH" \
    --figure-width "$FIG_WIDTH" --figure-height "$FIG_HEIGHT" \
    --dpi "$DPI" --output "$OUTPUT"

cmf_check_success
