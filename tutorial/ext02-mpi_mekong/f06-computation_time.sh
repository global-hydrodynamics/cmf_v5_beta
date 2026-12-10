#!/usr/bin/env bash
# Render the ext02 time comparison from s06's CSV output.
# This figure-only step does not read simulation logs or rerun analysis.
set -eu
export MPLBACKEND=Agg

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
PYTHON_CMD="${PYTHON_CMD:-python3}"  # Python environment with Matplotlib.
TUTORIAL_DIR="$(cd "$(dirname "$0")" && pwd -P)"
TIMING_CSV="$TUTORIAL_DIR/out/analysis/computation_time.csv"
FIGURE_DIR="$TUTORIAL_DIR/figure"
DPI=200
# ----------------------------------------------------------------------
# User settings end here. Paths and processing steps follow.
# ----------------------------------------------------------------------

printf '\n[STEP 1/1] Draw elapsed-time and speedup panels from the summary CSV.\n'
"$PYTHON_CMD" "$TUTORIAL_DIR/script/f06-computation_time.py" \
    --input "$TIMING_CSV" \
    --figure-dir "$FIGURE_DIR" \
    --dpi "$DPI"
printf '\n[SUCCESS] Created Figure 06 panels under %s\n' "$FIGURE_DIR"
