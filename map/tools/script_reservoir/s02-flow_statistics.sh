#!/bin/sh
set -eu

# CaMa-Flood general setting (check CMF root, import CMF common shell functions)
PYTHON_CMD="python3"
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
MAP_DIR=".."                         # Run from the map-local script_reservoir directory.
ALLOCATION="$MAP_DIR/GRanD_river.csv"  # Map allocation table with one-based IX/IY.
ANNUAL_DIR="$MAP_DIR/natsim"          # Directory containing o_outflwYYYY.nc.
OUTPUT_DIR="$MAP_DIR/reservoir_parameters"
START_YEAR=1981
END_YEAR=2010
NX=80
NY=120
OUTPUT_PREFIX="o_outflw"
PEAK_ORDER_DAYS=56  # Legacy strict local-peak neighborhood order [days].
# ----------------------------------------------------------------------
# User settings end here. Program paths and processing steps follow.
# ----------------------------------------------------------------------
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
CODE_DIR="$CMF_V50_ROOT/map/tools/code"
mkdir -p "$OUTPUT_DIR"

cmf_check_init "Calculate reservoir-site discharge statistics"
cmf_check_step 1 1 "Read annual NetCDF outflw at allocated reservoir cells"
"$PYTHON_CMD" "$CODE_DIR/reservoir_flow_stats.py" \
    --allocation "$SCRIPT_DIR/$ALLOCATION" --annual-dir "$SCRIPT_DIR/$ANNUAL_DIR" \
    --output "$SCRIPT_DIR/$OUTPUT_DIR/discharge_statistics.nc" \
    --start-year "$START_YEAR" --end-year "$END_YEAR" --nx "$NX" --ny "$NY" \
    --prefix "$OUTPUT_PREFIX" --peak-order-days "$PEAK_ORDER_DAYS"
cmf_check_success
