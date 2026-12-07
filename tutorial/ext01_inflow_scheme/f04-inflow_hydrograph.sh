#!/bin/sh
set -eu

: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# Plot the Q series actually prepared as the Tutorial's inflow input, without
# resampling or smoothing. One panel is created for each row of inflow_points.csv.

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
PYTHON_CMD="python3"                          # Use the activated standard Python environment.
DATASET_DIR="$SCRIPT_DIR/inflow/vientiane_ubon" # Standard CSV inflow dataset.
POINTS="$DATASET_DIR/inflow_points.csv"       # Defines point order and labels.
INPUT="$DATASET_DIR/inflow.csv"               # SEQ CSV written by s04.
OUTPUT="$SCRIPT_DIR/figure/f04-inflow_hydrograph.png" # Tutorial Figure 4.
DISPLAY_START="2001-01-01T00:00"            # Keep the learner Figure focused on the target year.
DISPLAY_END="2002-01-01T00:00"              # Exclusive end of display period.
# ----------------------------------------------------------------------
# User settings end here. Figure generation follows.
# ----------------------------------------------------------------------

cmf_check_init "Plot Tutorial inflow hydrographs"
cmf_check_step 1 1 "Plot hourly CTRL-derived inflow series"
"$PYTHON_CMD" "$SCRIPT_DIR/script/f04-inflow_hydrograph.py" \
    --csv "$INPUT" --points "$POINTS" --output "$OUTPUT" \
    --start "$DISPLAY_START" --end "$DISPLAY_END"
cmf_check_success
