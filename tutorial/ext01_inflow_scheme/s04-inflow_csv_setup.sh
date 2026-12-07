#!/bin/sh
set -eu

: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# Sample the hourly CTRL outflw at the Phase 1 inflow cells and write the
# standard fixed-interval CSV dataset. Model values are unchanged; their
# interval-end CF labels are converted to interval-start dataset labels.

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
PYTHON_CMD="$CMF_V50_ROOT/.venv/bin/python"                         # Python with NumPy and netCDF4.
CTRL_DIR="$SCRIPT_DIR/out/CTRL"              # s03 CTRL NetCDF outputs.
POINTS="$SCRIPT_DIR/inflow/vientiane_ubon/inflow_points.csv" # Phase 1 point IDs and cells.
DATASET_DIR="$SCRIPT_DIR/inflow/vientiane_ubon" # Shared location for points and Q data.
START="2001-01-01T00:00"                     # First represented interval start.
END="2002-01-01T00:00"                       # Exclusive end of the represented period.
INTERVAL_HOURS=1                              # Fixed mean-discharge interval.
PARTITION="SEQ"                              # SEQ, YEAR, MON, or DAY.
# ----------------------------------------------------------------------
# User settings end here. Data extraction follows.
# ----------------------------------------------------------------------

CODE_DIR="$CMF_V50_ROOT/inflow/tools"
cmf_check_init "Prepare CTRL-derived inflow CSV"
cmf_check_step 1 1 "Extract outflw and write the inflow dataset"
"$PYTHON_CMD" "$CODE_DIR/extract_inflow_csv.py" \
    --source-dir "$CTRL_DIR" --source-pattern 'o_outflw{year}.nc' \
    --points "$POINTS" --output-dir "$DATASET_DIR" \
    --start "$START" --end "$END" --interval-hours "$INTERVAL_HOURS" \
    --partition "$PARTITION"
cmf_check_success
