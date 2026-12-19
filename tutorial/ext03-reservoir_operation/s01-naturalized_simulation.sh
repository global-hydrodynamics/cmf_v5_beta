#!/bin/sh
# Run the naturalized Mekong simulation as annual segments linked by NetCDF
# Restarts. 1979–1980 initialize the model; s02 uses 1981–2010 for statistics.
# Run from the repository root: sh tutorial/ext03-reservoir_operation/s01-naturalized_simulation.sh
set -eu

# CaMa-Flood general settings.
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
# Map and runoff data.
MAPDIR="$CMF_V50_ROOT/map/mekong_15min"       # Standard Mekong 15-minute map.
INPMAT_TAG="repo-mek_1deg"                    # Matching runoff-grid mapping pair.
RUNOFF_DIR="$CMF_V50_ROOT/inp/repo-mek_1deg"  # Annual NetCDF runoff files, runoffYYYY.nc.

# Simulation period and execution.
FIRST_YEAR=1979             # First simulated year; starts without a Restart.
SPINUP_END_YEAR=1980        # Spin-up years are excluded from s02 statistics.
LAST_YEAR=2010               # Inclusive final year.
OMP_NUM_THREADS=4            # Threads for this non-MPI experiment.

# Output ownership. Select a new path for each run to preserve prior results.
RUN_ROOT=${RUN_ROOT:-"$CMF_V50_ROOT/tutorial/ext03-reservoir_operation/out/naturalized"}  # Set a new path for each run.
# ----------------------------------------------------------------------
# User settings end here. The annual loop writes per-year Namelists and logs.
# ----------------------------------------------------------------------

DIMINFO="$MAPDIR/diminfo_${INPMAT_TAG}.nml"
INPMAT="$MAPDIR/inpmat_${INPMAT_TAG}.nc"
EXEC_CMF="$CMF_V50_ROOT/src_main/MAIN_cmf"
WORK_DIR="$RUN_ROOT/runs"
RESTART_DIR="$RUN_ROOT/restart"
SPINUP_DIR="$RUN_ROOT/spinup"
ESTIMATION_DIR="$RUN_ROOT/estimation"
ESTIMATION_START_YEAR=$((SPINUP_END_YEAR + 1))
YEAR_COUNT=$((LAST_YEAR - FIRST_YEAR + 1))

cmf_check_init "Naturalized Mekong runoff simulation"

if [ "$FIRST_YEAR" -gt "$SPINUP_END_YEAR" ] || [ "$SPINUP_END_YEAR" -ge "$LAST_YEAR" ]; then
    printf '[ERROR] Require FIRST_YEAR <= SPINUP_END_YEAR < LAST_YEAR.\n' >&2
    exit 2
fi
if [ -e "$RUN_ROOT" ]; then
    printf '[ERROR] Run directory already exists; choose a new RUN_ROOT to preserve prior results: %s\n' "$RUN_ROOT" >&2
    exit 1
fi

mkdir -p "$WORK_DIR" "$RESTART_DIR" "$SPINUP_DIR" "$ESTIMATION_DIR"

YEAR=$FIRST_YEAR
STEP=0
while [ "$YEAR" -le "$LAST_YEAR" ]; do
    NEXT_YEAR=$((YEAR + 1))
    YEAR_DIR="$WORK_DIR/$YEAR"
    if [ "$YEAR" -le "$SPINUP_END_YEAR" ]; then
        OUTPUT_DIR="$SPINUP_DIR"
    else
        OUTPUT_DIR="$ESTIMATION_DIR"
    fi

    if [ "$YEAR" -eq "$FIRST_YEAR" ]; then
        LRESTART=.FALSE.
        CRESTSTO=NONE
    else
        LRESTART=.TRUE.
        CRESTSTO="$RESTART_DIR/restart$(printf '%04d010100' "$YEAR").nc"
    fi

    mkdir -p "$YEAR_DIR"
    STEP=$((STEP + 1))

    cmf_check_step "$STEP" "$YEAR_COUNT" "Run naturalized simulation for $YEAR"
    # Unspecified model parameters use the defaults initialized by CaMa-Flood.
    cat > "$YEAR_DIR/input_cmf.nam" <<EOF
&NRUNVER
LADPSTP = .TRUE.                ! Enable adaptive model timesteps.
LPTHOUT = .TRUE.                ! Activate bifurcation routing.
LDAMOUT = .FALSE.               ! Keep reservoir operation disabled for naturalized flow.
LRESTART = $LRESTART            ! Start without Restart in year one; continue in later years.
/
&NDIMTIME
CDIMINFO = "$DIMINFO"          ! Model and runoff-grid dimensions for the mapping pair.
DT = 3600                       ! Base model timestep [s].
IFRQ_INP = 24                   ! Daily runoff update interval [hours].
/
&NPARAM
/
&NSIMTIME
SYEAR = $YEAR                   ! Start of this annual segment.
SMON = 1                        ! Start on January 1.
SDAY = 1                        ! Start on day 1.
SHOUR = 0                       ! Start at 00:00.
EYEAR = $NEXT_YEAR              ! End at the following January 1 (exclusive).
EMON = 1                        ! End month (end time is exclusive).
EDAY = 1                        ! End day (end time is exclusive).
EHOUR = 0                       ! End hour (end time is exclusive).
/
&NMAP
CNEXTXY = "$MAPDIR/nextxy.nc"  ! River-network downstream connectivity.
CGRAREA = "$MAPDIR/ctmare.nc"  ! Unit-catchment area [m2].
CELEVTN = "$MAPDIR/elevtn.nc"  ! River-bank elevation [m].
CNXTDST = "$MAPDIR/nxtdst.nc"  ! Distance to downstream outlet [m].
CRIVLEN = "$MAPDIR/rivlen.nc"  ! River-channel length [m].
CFLDHGT = "$MAPDIR/fldhgt.nc"  ! Floodplain elevation profile [m].
CRIVWTH = "$MAPDIR/rivwth_merit.nc" ! MERIT-based river width [m].
CRIVHGT = "$MAPDIR/rivhgt.nc"  ! River-channel depth [m].
CRIVMAN = "$MAPDIR/rivman.nc"  ! River Manning roughness [s m-1/3].
CPTHOUT = "$MAPDIR/bifprm.nc"  ! Bifurcation-routing parameters.
/
&NRESTART
CRESTSTO = "$CRESTSTO"         ! Previous annual Restart; NONE for the first year.
CRESTDIR = "$RESTART_DIR/"     ! Directory for annual NetCDF Restart files.
LRESTCDF = .TRUE.               ! Use NetCDF Restart files.
IFRQ_RST = 0                    ! Write Restart at the end of each annual segment.
/
&NFORCE
LINPCDF = .TRUE.                ! Read runoff forcing from NetCDF.
CROFFREQ = "YEAR"               ! Use one runoff file per calendar year.
LINTERP = .TRUE.                ! Map runoff with the prepared input matrix.
LITRPCDF = .TRUE.               ! Read the input matrix from NetCDF.
CINPMAT = "$INPMAT"             ! Mapping weights paired with this map and runoff grid.
DROFUNIT = 86400000             ! Convert runoff from mm/day to m/s.
CROFDIR = "$RUNOFF_DIR"        ! Directory containing runoffYYYY.nc.
CROFPRE = "runoff"              ! Annual runoff filename prefix.
CROFSUF = ".nc"                 ! Annual runoff filename suffix.
/
&NOUTPUT
COUTDIR = "$OUTPUT_DIR/"        ! Store this year's daily gridded output here.
CVARSOUT = "outflw"             ! Naturalized discharge used by later steps.
COUTTAG = "$YEAR"               ! Include the simulation year in the output filename.
LOUTCDF = .TRUE.                 ! Write NetCDF output.
IFRQ_OUT = 24                    ! Daily output required by s02 [hours].
/
EOF
    cp "$YEAR_DIR/input_cmf.nam" "$YEAR_DIR/input_cmf_${YEAR}.nam"
    (
        cd "$YEAR_DIR"
        OMP_NUM_THREADS="$OMP_NUM_THREADS" "$EXEC_CMF" < input_cmf.nam > "console_${YEAR}.log" 2>&1
    )

    YEAR=$NEXT_YEAR
done

cmf_check_success
printf 'Naturalized Mekong simulation complete: %s–%s (statistics start in %s).\n' \
    "$FIRST_YEAR" "$LAST_YEAR" "$ESTIMATION_START_YEAR"
printf 'Spin-up output: %s; estimation output: %s\n' "$SPINUP_DIR" "$ESTIMATION_DIR"
printf 'Restarts: %s; Namelists and logs: %s\n' "$RESTART_DIR" "$WORK_DIR"
