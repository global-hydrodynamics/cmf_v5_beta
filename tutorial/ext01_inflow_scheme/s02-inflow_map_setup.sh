#!/bin/sh
set -eu

# This step prepares a scenario-specific routing Map for the external-inflow
# points in inflow_points.csv. It cuts the points' upstream calculation cells
# from the main-channel nextxy network while retaining each point cell for the
# later inflow boundary. INFLOW_BASINS keeps only the basin groups containing
# the points; ALL_BASINS also keeps other groups. Both modes cut the selected
# upstream areas. The tool writes modified nextx/nexty and diagnostic upst_mask
# together in one NetCDF file under this Tutorial; it never edits the shared
# Base Map. Later runs can select this overlay as nextxy and use the remaining
# map products from the same Base Map. This preprocessing does not make a new
# bifurcation parameter file.

# CaMa-Flood general setting (check CMF root, import CMF common shell functions)
PYTHON_CMD="python3"
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
TUTORIAL_DIR="$CMF_V50_ROOT/tutorial/ext01_inflow_scheme"
MAPDIR="$CMF_V50_ROOT/map/mekong_15min"
CODE_DIR="$CMF_V50_ROOT/map/tools/code"
INFLOW_POINTS="$TUTORIAL_DIR/inflow/vientiane_ubon/inflow_points.csv"
MAP_OUTDIR="$TUTORIAL_DIR/map/vientiane_ubon"
BASIN_FILE="bifbsn.nc"
MASK_MODE="INFLOW_BASINS"
# ----------------------------------------------------------------------
# User settings end here. Map preprocessing follows.
# ----------------------------------------------------------------------

cmf_check_init "Create the Vientiane/Ubon inflow Map overlay"

mkdir -p "$MAP_OUTDIR"
cmf_check_step 1 1 "Cut selected upstream areas from a copy of the Mekong Base Map"
"$PYTHON_CMD" "$CODE_DIR/param_inflow_set_map.py" \
    "$INFLOW_POINTS" "$MAP_OUTDIR/nextxy_inflow.nc" \
    --map-dir "$MAPDIR" --mode "$MASK_MODE" --basin-file "$BASIN_FILE"

cmf_check_success
