#!/bin/sh
# Prepare Tutorial-local MPI region maps for the standard Mekong nextxy network.
# Run from any directory after setting CMF_V50_ROOT and installing the map-tool
# Python dependencies (or set PYTHON_CMD to the prepared Python interpreter).
# The script reads the shared Mekong map without modifying it and writes
# mpireg-2.nc, mpireg-4.nc, aggregated basin maps, and per-count dropped-path
# reports under map_work/ for the MPI map comparison Figure.
set -eu

: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
# Each MPI run must use the same number of ranks as its selected region map.
MPI_COUNTS="2 4"

# Basin merging: standard uses a 6% combined-basin threshold; small_basins
# uses 3%. Both retain the shared tool's 0.1% small-basin exception.
BASIN_MERGE_MODE="standard"

# Set this to the Python environment containing the maintained map-tool dependencies.
PYTHON_CMD=${PYTHON_CMD:-python3}
# ----------------------------------------------------------------------
# User settings end here. Paths and processing steps follow.
# ----------------------------------------------------------------------

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
BASE_MAP="$CMF_V50_ROOT/map/mekong_15min"
MAP_WORK="$SCRIPT_DIR/map_work"
CODE_DIR="$CMF_V50_ROOT/map/tools/code"

set -- $MPI_COUNTS
REGION_COUNT_TOTAL=$#
[ "$REGION_COUNT_TOTAL" -gt 0 ] || { printf 'MPI_COUNTS must not be empty.\n' >&2; exit 2; }
TOTAL_STEPS=$((2 + 2 * REGION_COUNT_TOTAL))
STEP=1

cmf_check_init "Prepare 2- and 4-region ext02 Mekong MPI maps"

cmf_check_step "$STEP" "$TOTAL_STEPS" "Copy standard Mekong map inputs into Tutorial-owned work area"
mkdir -p "$MAP_WORK"
# Keep generated products local so the shared base map remains read-only.
# params.nml defines grid geometry; basin.nc and bifprm.csv describe basin IDs
# and bifurcation links; nextxy.nc supplies the standard river connectivity.
cp "$BASE_MAP/params.nml" "$BASE_MAP/basin.nc" \
    "$BASE_MAP/bifprm.csv" "$BASE_MAP/nextxy.nc" "$MAP_WORK/"
STEP=$((STEP + 1))

# Aggregation merges connected basins before partitioning, making regions
# respect the existing basin-based MPI assignment tool's input contract.
cmf_check_step "$STEP" "$TOTAL_STEPS" "Aggregate basins once using $BASIN_MERGE_MODE mode"
"$PYTHON_CMD" "$CODE_DIR/param_mpi_set_basin.py" \
    --mode "$BASIN_MERGE_MODE" --map-dir "$MAP_WORK"
STEP=$((STEP + 1))

# Compare partition counts from the same aggregated basin product. A dropped
# pathway can affect routing across MPI regions, so retain a separate report
# for each map rather than treating one count as representative of the other.
# mpireg-N.nc is selected by the N-rank run; its region IDs must match N.
for REGION_COUNT in $MPI_COUNTS; do
    cmf_check_step "$STEP" "$TOTAL_STEPS" "Assign aggregated basins to $REGION_COUNT MPI regions"
    "$PYTHON_CMD" "$CODE_DIR/param_mpi_set_region.py" \
        "$REGION_COUNT" --map-dir "$MAP_WORK"
    STEP=$((STEP + 1))

    cmf_check_step "$STEP" "$TOTAL_STEPS" "Diagnose dropped bifurcation pathways for $REGION_COUNT regions"
    "$PYTHON_CMD" "$CODE_DIR/analysis_mpi_dropped_bifurcation.py" \
        "$MAP_WORK/mpireg-$REGION_COUNT.nc" --map-dir "$MAP_WORK" \
        --csv "$MAP_WORK/dropped_bifurcation_paths-$REGION_COUNT.csv"
    STEP=$((STEP + 1))
done

# Keep bifbsn_mpi.nc and bifcol_mpi.nc: Figure 01 compares the aggregation
# result with the original basin map. Remove only the obsolete unqualified
# diagnostic left by the earlier single-count workflow.
rm -f "$MAP_WORK/dropped_bifurcation_paths.csv"

cmf_check_success
for REGION_COUNT in $MPI_COUNTS; do
    printf 'Tutorial MPI map: %s/mpireg-%s.nc\n' "$MAP_WORK" "$REGION_COUNT"
    printf 'Aggregated basins: %s/bifbsn_mpi.nc\n' "$MAP_WORK"
    printf 'Aggregated basin colors: %s/bifcol_mpi.nc\n' "$MAP_WORK"
    printf 'Dropped-pathway report: %s/dropped_bifurcation_paths-%s.csv\n' \
        "$MAP_WORK" "$REGION_COUNT"
done

# Optional Python CLI flags:
# param_mpi_set_basin.py: --check-map, --map-format binary
# param_mpi_set_region.py / analysis_mpi_dropped_bifurcation.py: --map-format binary
