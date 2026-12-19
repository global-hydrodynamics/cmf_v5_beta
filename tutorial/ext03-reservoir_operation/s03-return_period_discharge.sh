#!/bin/sh
# Estimate Q100 from annual maxima in the NetCDF statistics produced by s02.
# Run from the repository root: sh tutorial/ext03-reservoir_operation/s03-return_period_discharge.sh
set -eu

# CaMa-Flood general setting (check CMF root, import CMF common shell functions)
PYTHON_CMD="python3"
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
INPUT_DIR="out/reservoir_parameters"  # Statistics from s02 and CSV output from this step.
# ----------------------------------------------------------------------
# User settings end here. Program paths and processing steps follow.
# ----------------------------------------------------------------------
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
CODE_DIR="$CMF_V50_ROOT/map/tools/code"
cmf_check_init "Estimate Mekong reservoir return-period discharge"
cmf_check_step 1 1 "Fit the legacy Gumbel L-moment method to annual maxima"
"$PYTHON_CMD" "$CODE_DIR/reservoir_return_flow.py" \
    --statistics "$SCRIPT_DIR/$INPUT_DIR/discharge_statistics.nc" \
    --output "$SCRIPT_DIR/$INPUT_DIR/return_period_discharge.csv"
cmf_check_success
