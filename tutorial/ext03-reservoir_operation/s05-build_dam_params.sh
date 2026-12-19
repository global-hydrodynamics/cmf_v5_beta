#!/bin/sh
# Combine discharge and storage estimates with the allocated dam table, then
# apply the established same-cell reservoir selection for the model input.
# Run from the repository root: sh tutorial/ext03-reservoir_operation/s05-build_dam_params.sh
set -eu

# CaMa-Flood general setting (check CMF root, import CMF common shell functions)
PYTHON_CMD="python3"
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
INPUT_DIR="out/reservoir_parameters"  # Inputs and outputs for the estimation workflow.
MIN_UPSTREAM_AREA_KM2=0  # Minimum CaMa upstream area [km2]; zero keeps all eligible records.
# ----------------------------------------------------------------------
# User settings end here. Program paths and processing steps follow.
# ----------------------------------------------------------------------
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
CODE_DIR="$CMF_V50_ROOT/map/tools/code"
ALLOCATION="$CMF_V50_ROOT/map/mekong_15min/GRanD_river.csv"
cmf_check_init "Build Mekong reservoir parameter table"
cmf_check_step 1 1 "Apply legacy estimates and same-cell storage selection"
"$PYTHON_CMD" "$CODE_DIR/reservoir_parameters.py" \
    --allocation "$ALLOCATION" \
    --flow-estimates "$SCRIPT_DIR/$INPUT_DIR/return_period_discharge.csv" \
    --storage-estimates "$SCRIPT_DIR/$INPUT_DIR/storage_estimates.csv" \
    --output "$SCRIPT_DIR/$INPUT_DIR/dam_params.csv" \
    --selection-report "$SCRIPT_DIR/$INPUT_DIR/selection_report.csv" \
    --minimum-upstream-area-km2 "$MIN_UPSTREAM_AREA_KM2"
cmf_check_success
