#!/usr/bin/env bash
# Summarize the four completed ext02 parallel runs into one comparison CSV.
# Run after s02–s05. This step reads only each run's run_time.log; it does not
# rerun simulations. The CSV is the input contract for f06.
set -eu

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
PYTHON_CMD="${PYTHON_CMD:-python3}"  # Select the Tutorial Python environment.
TUTORIAL_DIR="$(cd "$(dirname "$0")" && pwd -P)"
OUTPUT_CSV="$TUTORIAL_DIR/out/analysis/computation_time.csv"
# ----------------------------------------------------------------------
# User settings end here. Paths and processing steps follow.
# ----------------------------------------------------------------------

printf '\n[STEP 1/1] Read experiment timing logs and calculate OMP1-relative speedups.\n'
"$PYTHON_CMD" "$TUTORIAL_DIR/script/s06-computation_time.py" \
    --tutorial-dir "$TUTORIAL_DIR" \
    --output "$OUTPUT_CSV"
printf '\n[SUCCESS] Wrote %s\n' "$OUTPUT_CSV"
