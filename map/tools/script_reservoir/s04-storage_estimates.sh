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
GRSAD_DIR="$CMF_V50_ROOT/map/data/reservoir/GRSAD/GRSAD_timeseries"
REGEOM_DIR="$CMF_V50_ROOT/map/data/reservoir/ReGeom/Area_Strg_Dp"
OUTPUT_DIR="$MAP_DIR/reservoir_parameters"
AREA_PERCENTILE=75     # GRSAD enhanced-area percentile used for normal storage.
REPEAT_VALUE_LIMIT=12  # Remove area values occurring more than this many times.
# ----------------------------------------------------------------------
# User settings end here. Program paths and processing steps follow.
# ----------------------------------------------------------------------
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
CODE_DIR="$CMF_V50_ROOT/map/tools/code"
cmf_check_init "Estimate reservoir storage parameters"
cmf_check_step 1 1 "Use GRSAD surface area and ReGeom storage curves"
"$PYTHON_CMD" "$CODE_DIR/reservoir_storage.py" \
    --allocation "$SCRIPT_DIR/$ALLOCATION" \
    --grsad-dir "$GRSAD_DIR" --regeom-dir "$REGEOM_DIR" \
    --output "$SCRIPT_DIR/$OUTPUT_DIR/storage_estimates.csv" \
    --area-percentile "$AREA_PERCENTILE" --repeat-value-limit "$REPEAT_VALUE_LIMIT"
cmf_check_success
