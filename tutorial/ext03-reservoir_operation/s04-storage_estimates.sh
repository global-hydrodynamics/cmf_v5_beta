#!/bin/sh
# Estimate reservoir storage using the distributed GRSAD and ReGeom NetCDF
# datasets. Run after s03; the estimator writes an intermediate CSV for s05.
# Run from the repository root: sh tutorial/ext03-reservoir_operation/s04-storage_estimates.sh
set -eu

# CaMa-Flood general setting (check CMF root, import CMF common shell functions)
PYTHON_CMD="python3"
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
INPUT_DIR="out/reservoir_parameters"  # Shared parameter-estimation products.
AREA_PERCENTILE=75  # GRSAD enhanced-area percentile used for normal storage [%].
REPEAT_VALUE_LIMIT=12  # Ignore repeated curve areas above this occurrence count.
# ----------------------------------------------------------------------
# User settings end here. Program paths and processing steps follow.
# ----------------------------------------------------------------------
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
CODE_DIR="$CMF_V50_ROOT/map/tools/code"
ALLOCATION="$CMF_V50_ROOT/map/mekong_15min/GRanD_river.csv"
GRSAD_NETCDF="$CMF_V50_ROOT/map/data/reservoir/GRSAD.nc"
REGEOM_NETCDF="$CMF_V50_ROOT/map/data/reservoir/ReGeom.nc"
cmf_check_init "Estimate Mekong reservoir storage parameters"
cmf_check_step 1 1 "Use standard GRSAD and ReGeom NetCDF datasets"
"$PYTHON_CMD" "$CODE_DIR/reservoir_storage.py" \
    --allocation "$ALLOCATION" \
    --grsad-netcdf "$GRSAD_NETCDF" --regeom-netcdf "$REGEOM_NETCDF" \
    --output "$SCRIPT_DIR/$INPUT_DIR/storage_estimates.csv" \
    --area-percentile "$AREA_PERCENTILE" --repeat-value-limit "$REPEAT_VALUE_LIMIT"
cmf_check_success
