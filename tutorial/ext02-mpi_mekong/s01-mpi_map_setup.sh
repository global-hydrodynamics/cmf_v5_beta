#!/bin/sh
# Prepare the Tutorial-owned two-region Mekong MPI map and report partitioned
# bifurcation pathways. Shared map data are read-only; generated products stay
# under map_work/ so the standard Mekong map is not modified.
set -eu

: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
PYTHON_CMD=${PYTHON_CMD:-python3}
BASE_MAP="$CMF_V50_ROOT/map/mekong_15min"
MAP_WORK="$SCRIPT_DIR/map_work"
CODE_DIR="$CMF_V50_ROOT/map/tools/code"
REGION_COUNT=2
BASIN_MERGE_MODE="standard"

cmf_check_init "Prepare ext02 two-region Mekong MPI map"

mkdir -p "$MAP_WORK"
cp "$BASE_MAP/params.nml" "$BASE_MAP/basin.nc" \
    "$BASE_MAP/bifprm.csv" "$BASE_MAP/nextxy.nc" "$MAP_WORK/"

cmf_check_step 1 3 "Aggregate Tutorial-owned Mekong basins"
"$PYTHON_CMD" "$CODE_DIR/param_mpi_set_basin.py" \
    --mode "$BASIN_MERGE_MODE" --map-dir "$MAP_WORK"

cmf_check_step 2 3 "Assign basins to $REGION_COUNT MPI regions"
"$PYTHON_CMD" "$CODE_DIR/param_mpi_set_region.py" \
    "$REGION_COUNT" --map-dir "$MAP_WORK"

cmf_check_step 3 3 "Report bifurcation pathways dropped by the 2-region partition"
"$PYTHON_CMD" "$CODE_DIR/analysis_mpi_dropped_bifurcation.py" \
    "$MAP_WORK/mpireg-$REGION_COUNT.nc" --map-dir "$MAP_WORK" \
    --csv "$MAP_WORK/dropped_bifurcation_paths.csv"

rm -f "$MAP_WORK/bifbsn_mpi.nc"
cmf_check_success
printf 'Tutorial MPI map: %s/mpireg-%s.nc\n' "$MAP_WORK" "$REGION_COUNT"
printf 'Dropped-pathway report: %s/dropped_bifurcation_paths.csv\n' "$MAP_WORK"
