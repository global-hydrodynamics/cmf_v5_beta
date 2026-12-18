#!/bin/sh
set -eu

# CaMa-Flood general setting (check CMF root, import CMF common shell functions)
PYTHON_CMD="python3"
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
MAP_DIR=".."
ALLOCATION="$MAP_DIR/GRanD_river.csv"
OUTPUT_DIR="$MAP_DIR/reservoir_parameters"
PARAMETER_OUTPUT="$MAP_DIR/dam_params.csv"  # Explicit map-root destination for model input.
MIN_UPSTREAM_AREA_KM2=0  # Exclude allocations below this CaMa upstream area.
# ----------------------------------------------------------------------
# User settings end here. Program paths and processing steps follow.
# ----------------------------------------------------------------------
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
CODE_DIR="$CMF_V50_ROOT/map/tools/code"
cmf_check_init "Build reservoir parameter table"
cmf_check_step 1 1 "Apply legacy estimates and same-cell storage selection"
"$PYTHON_CMD" "$CODE_DIR/reservoir_parameters.py" \
    --allocation "$SCRIPT_DIR/$ALLOCATION" \
    --flow-estimates "$SCRIPT_DIR/$OUTPUT_DIR/return_period_discharge.csv" \
    --storage-estimates "$SCRIPT_DIR/$OUTPUT_DIR/storage_estimates.csv" \
    --output "$SCRIPT_DIR/$PARAMETER_OUTPUT" \
    --selection-report "$SCRIPT_DIR/$OUTPUT_DIR/selection_report.csv" \
    --minimum-upstream-area-km2 "$MIN_UPSTREAM_AREA_KM2"
cmf_check_success
