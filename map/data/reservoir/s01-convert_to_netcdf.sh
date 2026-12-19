#!/bin/sh
set -eu

# CaMa-Flood general setting (check CMF root, import CMF common shell functions)
PYTHON_CMD="python3"
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
GRSAD_ARCHIVE="$CMF_V50_ROOT/map/data/reservoir/GRSAD.tar.gz"  # Source time-series archive.
REGEOM_ARCHIVE="$CMF_V50_ROOT/map/data/reservoir/ReGeom.tar.gz"  # Source curves and metadata archive.
OUTPUT_DIR="$CMF_V50_ROOT/map/data/reservoir"  # Generated local NetCDF datasets.
# ----------------------------------------------------------------------
# User settings end here. Shared converter paths and processing steps follow.
# ----------------------------------------------------------------------
CODE_DIR="$CMF_V50_ROOT/map/tools/code"

cmf_check_init "Convert reservoir source datasets to NetCDF"

cmf_check_step 1 2 "Convert archived GRSAD monthly series"
"$PYTHON_CMD" "$CODE_DIR/convert_grsad_to_netcdf.py" \
    "$GRSAD_ARCHIVE" "$OUTPUT_DIR/GRSAD.nc"

cmf_check_step 2 2 "Convert archived ReGeom curves and metadata"
"$PYTHON_CMD" "$CODE_DIR/convert_regeom_to_netcdf.py" \
    "$REGEOM_ARCHIVE" "$OUTPUT_DIR/ReGeom.nc"

cmf_check_success
