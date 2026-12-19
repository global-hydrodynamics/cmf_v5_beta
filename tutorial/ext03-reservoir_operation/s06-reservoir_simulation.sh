#!/bin/sh
# Run the annual Mekong reservoir-operation experiment using the Phase 3
# parameter table. Each year reads the preceding annual NetCDF Restart.
# Run from the repository root: sh tutorial/ext03-reservoir_operation/s06-reservoir_simulation.sh
set -eu

# CaMa-Flood general settings.
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
# Map, runoff, and parameter data.
TUTORIAL_DIR="$CMF_V50_ROOT/tutorial/ext03-reservoir_operation"
MAPDIR="$CMF_V50_ROOT/map/mekong_15min"       # Standard Mekong 15-minute map.
INPMAT_TAG="repo-mek_1deg"                    # Matching runoff-grid mapping pair.
RUNOFF_DIR="$CMF_V50_ROOT/inp/repo-mek_1deg"  # Annual NetCDF runoff files, runoffYYYY.nc.
PARAM_FILE="$TUTORIAL_DIR/out/reservoir_parameters/dam_params.csv"  # Result of s05.

# Simulation and reservoir operation.
FIRST_YEAR=2000              # First simulated year; starts without a Restart.
LAST_YEAR=2010                 # Inclusive final simulation year.
SCHEME="yamazaki_funato"      # yamazaki_funato or hanazaki_2022.
YEAR_BY_YEAR=.TRUE.            # Activate reservoirs from their construction year.

# Execution and reservoir-specific diagnostics.
OMP_NUM_THREADS=4              # OpenMP threads for this non-MPI experiment.
WRITE_RESERVOIR_CSV=.TRUE.     # Write reservoir-specific CSV time series.
WRITE_RESERVOIR_NETCDF=.TRUE.  # Write reservoir-specific NetCDF time series.
CSV_LAYOUT="COMBINED"          # COMBINED or SEPARATE reservoir CSV layout.
RUN_ROOT=${RUN_ROOT:-"$CMF_V50_ROOT/tutorial/ext03-reservoir_operation/out/reservoir_operation"}  # Choose a new directory for each run.
# ----------------------------------------------------------------------
# User settings end here. Paths and the annual execution loop follow.
# ----------------------------------------------------------------------

INPMAT="$MAPDIR/inpmat_${INPMAT_TAG}.nc"
DIMINFO="$MAPDIR/diminfo_${INPMAT_TAG}.nml"
EXEC_CMF="$CMF_V50_ROOT/src_main/MAIN_cmf"
OUTPUT_ROOT="$RUN_ROOT/output"
RESTART_ROOT="$RUN_ROOT/restart"
WORK_ROOT="$RUN_ROOT/runs"
YEAR_COUNT=$((LAST_YEAR - FIRST_YEAR + 1))

cmf_check_init "Mekong reservoir-operation simulation"

case "$SCHEME" in
    yamazaki_funato) LDAMH22=.FALSE. ;;
    hanazaki_2022) LDAMH22=.TRUE. ;;
    *) printf '[ERROR] SCHEME must be yamazaki_funato or hanazaki_2022.\n' >&2; exit 2 ;;
esac
if [ "$FIRST_YEAR" -gt "$LAST_YEAR" ]; then
    printf '[ERROR] FIRST_YEAR must be <= LAST_YEAR.\n' >&2
    exit 2
fi
if [ -e "$RUN_ROOT" ]; then
    printf '[ERROR] Run directory already exists; choose a new RUN_ROOT to preserve prior results: %s\n' "$RUN_ROOT" >&2
    exit 1
fi

mkdir -p "$OUTPUT_ROOT" "$RESTART_ROOT" "$WORK_ROOT"
YEAR=$FIRST_YEAR
STEP=0
while [ "$YEAR" -le "$LAST_YEAR" ]; do
    NEXT_YEAR=$((YEAR + 1))
    YEAR_DIR="$WORK_ROOT/$YEAR"
    OUT_DIR="$OUTPUT_ROOT/$YEAR"
    if [ "$YEAR" -eq "$FIRST_YEAR" ]; then
        LRESTART=.FALSE.
        CRESTSTO=NONE
    else
        LRESTART=.TRUE.
        CRESTSTO="$RESTART_ROOT/restart$(printf '%04d010100' "$YEAR").nc"
    fi

    mkdir -p "$YEAR_DIR" "$OUT_DIR"
    # Unspecified model parameters use the defaults initialized by CaMa-Flood.
    cat > "$YEAR_DIR/input_cmf.nam" <<EOF
&NRUNVER
LADPSTP=.TRUE.                 ! Enable adaptive model timesteps.
LPTHOUT=.TRUE.                 ! Activate bifurcation routing.
LDAMOUT=.TRUE.                 ! Enable reservoir operation and its diagnostics.
LRESTART=$LRESTART             ! Start without Restart in year one; continue in later years.
/
&NDIMTIME
CDIMINFO="$DIMINFO"           ! Model and runoff-grid dimensions for the mapping pair.
DT=3600                         ! Base model timestep [s].
IFRQ_INP=24                     ! Update daily runoff every 24 hours.
/
&NPARAM
/
&NSIMTIME
SYEAR=$YEAR                    ! Start of this annual segment.
SMON=1                         ! Start on January 1.
SDAY=1                         ! Start on day 1.
SHOUR=0                        ! Start at 00:00.
EYEAR=$NEXT_YEAR               ! End at the following January 1 (exclusive).
EMON=1                         ! End month (end time is exclusive).
EDAY=1                         ! End day (end time is exclusive).
EHOUR=0                        ! End hour (end time is exclusive).
/
&NMAP
CNEXTXY="$MAPDIR/nextxy.nc"   ! River-network downstream connectivity.
CGRAREA="$MAPDIR/ctmare.nc"   ! Unit-catchment area [m2].
CELEVTN="$MAPDIR/elevtn.nc"   ! River-bank elevation [m].
CNXTDST="$MAPDIR/nxtdst.nc"   ! Distance to downstream outlet [m].
CRIVLEN="$MAPDIR/rivlen.nc"   ! River-channel length [m].
CFLDHGT="$MAPDIR/fldhgt.nc"   ! Floodplain elevation profile [m].
CRIVWTH="$MAPDIR/rivwth_merit.nc" ! MERIT-based river width [m].
CRIVHGT="$MAPDIR/rivhgt.nc"   ! River-channel depth [m].
CRIVMAN="$MAPDIR/rivman.nc"   ! River Manning roughness [s m-1/3].
CPTHOUT="$MAPDIR/bifprm.nc"   ! Bifurcation-routing parameters.
/
&NRESTART
CRESTSTO="$CRESTSTO"         ! Previous annual Restart; NONE for the first year.
CRESTDIR="$RESTART_ROOT/"    ! Directory for annual NetCDF Restart files.
LRESTCDF=.TRUE.                ! Use NetCDF Restart files.
IFRQ_RST=0                     ! Write Restart at the end of each annual segment.
/
&NFORCE
LINPCDF=.TRUE.                 ! Read runoff forcing from NetCDF.
CROFFREQ="YEAR"                ! Use one runoff file per calendar year.
LINTERP=.TRUE.                 ! Map runoff with the prepared input matrix.
LITRPCDF=.TRUE.                ! Read the input matrix from NetCDF.
CINPMAT="$INPMAT"             ! Mapping weights paired with this map and runoff grid.
DROFUNIT=86400000               ! Convert runoff from mm/day to m/s.
CROFDIR="$RUNOFF_DIR"         ! Directory containing runoffYYYY.nc.
CROFPRE="runoff"               ! Annual runoff filename prefix.
CROFSUF=".nc"                  ! Annual runoff filename suffix.
/
&NDAMOUT
CDAMFILE="$PARAM_FILE"        ! Header-first reservoir parameter table from s05.
LDAMCSV=$WRITE_RESERVOIR_CSV   ! Enable reservoir-specific CSV diagnostics.
LDAMCDF=$WRITE_RESERVOIR_NETCDF ! Enable reservoir-specific NetCDF diagnostics.
CDAMOUTDIR="$OUT_DIR/"        ! Store diagnostics alongside this year's gridded output.
CDAMCSV_LAYOUT="$CSV_LAYOUT"  ! COMBINED or SEPARATE CSV arrangement.
LDAMH22=$LDAMH22               ! Select Hanazaki 2022 when TRUE.
LDAMYBY=$YEAR_BY_YEAR          ! Activate reservoirs from construction year when TRUE.
LiVnorm=.FALSE.                ! Do not initialize cold-start reservoirs to normal volume.
/
&NOUTPUT
COUTDIR="$OUT_DIR/"           ! Annual gridded output directory.
CVARSOUT="outflw,rivdph,damsto,daminf" ! Discharge, depth, operation storage, and inflow.
COUTTAG="_${YEAR}"            ! Include the simulation year in output filenames.
LOUTCDF=.TRUE.                 ! Write NetCDF output.
IFRQ_OUT=24                    ! Save daily gridded output [hours].
/
EOF
    cp "$YEAR_DIR/input_cmf.nam" "$YEAR_DIR/input_cmf_${YEAR}.nam"
    STEP=$((STEP + 1))

    cmf_check_step "$STEP" "$YEAR_COUNT" "Run $SCHEME reservoir simulation for $YEAR"
    (
        cd "$YEAR_DIR"
        OMP_NUM_THREADS="$OMP_NUM_THREADS" "$EXEC_CMF" < input_cmf.nam > "console_${YEAR}.log" 2>&1
    )
    YEAR=$NEXT_YEAR
done

cmf_check_success
printf 'Reservoir experiment (%s) complete: %s–%s\n' "$SCHEME" "$FIRST_YEAR" "$LAST_YEAR"
printf 'Outputs: %s; Restarts: %s; Namelists and logs: %s\n' \
    "$OUTPUT_ROOT" "$RESTART_ROOT" "$WORK_ROOT"
