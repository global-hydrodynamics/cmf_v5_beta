#!/bin/sh
# Calculate annual naturalized-flow statistics at the allocated Mekong
# reservoir cells. Run after s01 has produced the 1981–2010 daily discharge.
# Run from the repository root: sh tutorial/ext03-reservoir_operation/s02-flow_statistics.sh
set -eu

# CaMa-Flood general setting (check CMF root, import CMF common shell functions)
PYTHON_CMD="python3"
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
START_YEAR=1981       # First annual output retained for parameter estimation.
END_YEAR=2010         # Last annual output retained for parameter estimation.
NX=80                 # Mekong model-map width [cells].
NY=120                # Mekong model-map height [cells].
OUTPUT_PREFIX="o_outflw"  # Annual naturalized discharge filename prefix.
PEAK_ORDER_DAYS=56  # Legacy strict local-peak neighborhood order [days].
# ----------------------------------------------------------------------
# User settings end here. Program paths and processing steps follow.
# ----------------------------------------------------------------------
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
CODE_DIR="$CMF_V50_ROOT/map/tools/code"
ALLOCATION="$CMF_V50_ROOT/map/mekong_15min/GRanD_river.csv"
ANNUAL_DIR="$SCRIPT_DIR/out/naturalized/estimation"
OUT_DIR="$SCRIPT_DIR/out/reservoir_parameters"
mkdir -p "$OUT_DIR"

cmf_check_init "Calculate Mekong reservoir-site discharge statistics"
cmf_check_step 1 1 "Read the 1981–2010 annual NetCDF naturalized-flow series"
"$PYTHON_CMD" "$CODE_DIR/reservoir_flow_stats.py" \
    --allocation "$ALLOCATION" --annual-dir "$ANNUAL_DIR" \
    --output "$OUT_DIR/discharge_statistics.nc" \
    --start-year "$START_YEAR" --end-year "$END_YEAR" --nx "$NX" --ny "$NY" \
    --prefix "$OUTPUT_PREFIX" --peak-order-days "$PEAK_ORDER_DAYS"
cmf_check_success
