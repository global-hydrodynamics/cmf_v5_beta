#!/bin/sh
set -eu

# CaMa-Flood general setting (check CMF root, import CMF common shell functions)
PYTHON_CMD="python3"
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
OUTPUT_DIR="../reservoir_parameters"  # Output directory created by s02.
# ----------------------------------------------------------------------
# User settings end here. Program paths and processing steps follow.
# ----------------------------------------------------------------------
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
CODE_DIR="$CMF_V50_ROOT/map/tools/code"
cmf_check_init "Estimate reservoir return-period discharge"
cmf_check_step 1 1 "Fit the legacy Gumbel L-moment method to annual maxima"
"$PYTHON_CMD" "$CODE_DIR/reservoir_return_flow.py" \
    --statistics "$SCRIPT_DIR/$OUTPUT_DIR/discharge_statistics.nc" \
    --output "$SCRIPT_DIR/$OUTPUT_DIR/return_period_discharge.csv"
cmf_check_success
