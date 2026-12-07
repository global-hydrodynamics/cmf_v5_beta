#!/bin/sh
set -eu

# CaMa-Flood general setting (check CMF root, import CMF common shell functions)
PYTHON_CMD="python3"
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
MAPDIR="$CMF_V50_ROOT/map/mekong_15min"
CODE_DIR="$CMF_V50_ROOT/map/tools/code"
# ----------------------------------------------------------------------
# User settings end here. Point inspection steps follow.
# ----------------------------------------------------------------------

cmf_check_init "Inspect Mekong inflow-point map cells"

cmf_check_step 1 2 "Inspect Vientiane at 17.92N, 102.62E"
"$PYTHON_CMD" "$CODE_DIR/analysis_river_point_info.py" \
    latlon 17.92 102.62 --map-dir "$MAPDIR"

cmf_check_step 2 2 "Inspect Ubon Ratchathani at 15.22N, 104.86E"
"$PYTHON_CMD" "$CODE_DIR/analysis_river_point_info.py" \
    latlon 15.22 104.86 --map-dir "$MAPDIR"

cmf_check_success
printf 'Review the reported cells and drainage areas in inflow/vientiane_ubon/inflow_points.csv.\n'
