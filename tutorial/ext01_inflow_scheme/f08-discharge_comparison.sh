#!/bin/sh
set -eu

: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# Compare the 2001 daily-mean discharge from CTRL, MASK, INFLOW-CSV, and
# INFLOW-NC at two receiving cells and the connected downstream Stung Treng
# cell. This is an exploratory experiment comparison, not observational
# validation. Daily mean timestamps are plotted at their represented dates.

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
PYTHON_CMD="python3"
OUTPUT_ROOT="$SCRIPT_DIR/out"
STATIONS="$SCRIPT_DIR/metadata/04_comparison_stations.csv"
OUTPUT_CSV="$SCRIPT_DIR/metadata/04_experiment_discharge_2001.csv"
OUTPUT_SUMMARY="$SCRIPT_DIR/metadata/04_experiment_comparison_summary.json"
OUTPUT_FIGURE="$SCRIPT_DIR/figure/f08-discharge_comparison.png"

cmf_check_init "Plot Upstream Inflow experiment comparison"
cmf_check_step 1 1 "Compare daily 2001 discharge and save Figure 8"
"$PYTHON_CMD" "$SCRIPT_DIR/script/f08-discharge_comparison.py" \
    --output-root "$OUTPUT_ROOT" --stations "$STATIONS" \
    --output-csv "$OUTPUT_CSV" --output-summary "$OUTPUT_SUMMARY" \
    --output-figure "$OUTPUT_FIGURE"
cmf_check_success
