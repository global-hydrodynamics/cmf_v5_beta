#!/bin/sh
set -eu

: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# Convert the standard inflow CSV dataset into its optional self-contained
# NetCDF equivalent. Point metadata are embedded; the CSV inputs are preserved.

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
PYTHON_CMD="$CMF_V50_ROOT/.venv/bin/python"                         # Python with NumPy and netCDF4.
POINTS="$SCRIPT_DIR/inflow/vientiane_ubon/inflow_points.csv" # Point metadata shared with CSV.
DATASET_DIR="$SCRIPT_DIR/inflow/vientiane_ubon" # CSV input and NetCDF output directory.
START="2001-01-01T00:00"                     # First represented interval start.
END="2002-01-01T00:00"                       # Exclusive end of the represented period.
INTERVAL_HOURS=1                              # Fixed mean-discharge interval.
INPUT_PARTITION="SEQ"                        # Partition used by the input CSV files.
OUTPUT_PARTITION="SEQ"                       # SEQ, YEAR, MON, or DAY.
# ----------------------------------------------------------------------
# User settings end here. NetCDF conversion follows.
# ----------------------------------------------------------------------

CODE_DIR="$CMF_V50_ROOT/inflow/tools"
cmf_check_init "Convert inflow CSV to NetCDF"
cmf_check_step 1 1 "Validate and convert fixed-interval inflow data"
"$PYTHON_CMD" "$CODE_DIR/convert_inflow_csv_to_netcdf.py" \
    --points "$POINTS" --input-dir "$DATASET_DIR" --output-dir "$DATASET_DIR" \
    --start "$START" --end "$END" --interval-hours "$INTERVAL_HOURS" \
    --input-partition "$INPUT_PARTITION" --output-partition "$OUTPUT_PARTITION"
cmf_check_success
