#!/bin/sh
# Run the annual Mekong reservoir-operation experiment using the Phase 3
# parameter table. Choose the operation scheme and period below; use resume
# only with the same parameter file and experiment settings.
# Run from the repository root: sh tutorial/ext03-reservoir_operation/s06-reservoir_simulation.sh
set -eu

# CaMa-Flood general setting (check CMF root, import common shell functions)
PYTHON_CMD=${PYTHON_CMD:-python3}
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
# Simulation period and operation scheme.
FIRST_YEAR=${FIRST_YEAR:-2000}  # First simulation year; begins without a Restart.
LAST_YEAR=${LAST_YEAR:-2010}  # Inclusive final simulation year.
SCHEME=${SCHEME:-yamazaki_funato}  # yamazaki_funato or hanazaki_2022.
YEAR_BY_YEAR=${YEAR_BY_YEAR:-.TRUE.}  # Activate each reservoir at its construction year.

# Execution and reservoir-specific diagnostics.
OMP_NUM_THREADS=${OMP_NUM_THREADS:-4}  # OpenMP threads; this workflow is non-MPI.
WRITE_RESERVOIR_CSV=${WRITE_RESERVOIR_CSV:-.TRUE.}  # Write reservoir-specific time series as CSV.
WRITE_RESERVOIR_NETCDF=${WRITE_RESERVOIR_NETCDF:-.TRUE.}  # Write reservoir-specific time series as NetCDF.
CSV_LAYOUT=${CSV_LAYOUT:-COMBINED}  # COMBINED or SEPARATE reservoir CSV layout.

# Run management.
RUN_MODE=${RUN_MODE:-fresh}  # fresh protects prior results; resume continues a matching run.
RUN_ROOT=${RUN_ROOT:-"$CMF_V50_ROOT/tutorial/ext03-reservoir_operation/out/reservoir_operation"}  # Tutorial-owned outputs and logs.
# ----------------------------------------------------------------------
# User settings end here. Model paths, Namelist generation, and execution follow.
# ----------------------------------------------------------------------

TUTORIAL_DIR="$CMF_V50_ROOT/tutorial/ext03-reservoir_operation"
MAPDIR="$CMF_V50_ROOT/map/mekong_15min"
PARAM_FILE="$TUTORIAL_DIR/out/reservoir_parameters/dam_params.csv"
INPMAT_TAG=repo-mek_1deg
INPMAT="$MAPDIR/inpmat_${INPMAT_TAG}.nc"
DIMINFO="$MAPDIR/diminfo_${INPMAT_TAG}.nml"
RUNOFF_DIR="$CMF_V50_ROOT/inp/repo-mek_1deg"
EXEC_CMF="$CMF_V50_ROOT/src_main/MAIN_cmf"
HELPER="$TUTORIAL_DIR/script/check_naturalized_simulation.py"
OUTPUT_ROOT="$RUN_ROOT/output"
RESTART_ROOT="$RUN_ROOT/restart"
WORK_ROOT="$RUN_ROOT/runs"

cmf_check_init "Mekong reservoir-operation simulation"

case "$SCHEME" in
    yamazaki_funato) LDAMH22=.FALSE. ;;
    hanazaki_2022) LDAMH22=.TRUE. ;;
    *)
        printf '[ERROR] SCHEME must be yamazaki_funato or hanazaki_2022.\n' >&2
        exit 2
        ;;
esac
case "$YEAR_BY_YEAR" in
    .TRUE.|.FALSE.) ;;
    *) printf '[ERROR] YEAR_BY_YEAR must be .TRUE. or .FALSE.\n' >&2; exit 2 ;;
esac
case "$RUN_MODE" in
    fresh|resume) ;;
    *) printf '[ERROR] RUN_MODE must be fresh or resume.\n' >&2; exit 2 ;;
esac
case "$FIRST_YEAR:$LAST_YEAR" in
    *[!0-9:]*|:*|*:)
        printf '[ERROR] Year settings must be integers.\n' >&2
        exit 2
        ;;
esac
if [ "$FIRST_YEAR" -gt "$LAST_YEAR" ]; then
    printf '[ERROR] FIRST_YEAR must be <= LAST_YEAR.\n' >&2
    exit 2
fi
for REQUIRED in "$EXEC_CMF" "$PARAM_FILE" "$INPMAT" "$DIMINFO" "$HELPER"; do
    [ -f "$REQUIRED" ] || { printf '[ERROR] Required file is missing: %s\n' "$REQUIRED" >&2; exit 1; }
done
if command -v sha256sum >/dev/null 2>&1; then
    PARAM_SHA256=$(sha256sum "$PARAM_FILE" | awk '{print $1}')
elif command -v shasum >/dev/null 2>&1; then
    PARAM_SHA256=$(shasum -a 256 "$PARAM_FILE" | awk '{print $1}')
else
    printf '[ERROR] A SHA-256 utility (sha256sum or shasum) is required to validate Restart parameters.\n' >&2
    exit 1
fi

CONFIG="$RUN_ROOT/run_config.txt"
EXPECTED="map=$MAPDIR
parameters=$PARAM_FILE
scheme=$SCHEME
first_year=$FIRST_YEAR
last_year=$LAST_YEAR
omp_threads=$OMP_NUM_THREADS
year_by_year_activation=$YEAR_BY_YEAR
parameter_sha256=$PARAM_SHA256
reservoir_csv=$WRITE_RESERVOIR_CSV
reservoir_netcdf=$WRITE_RESERVOIR_NETCDF
csv_layout=$CSV_LAYOUT
"
if [ "$RUN_MODE" = fresh ]; then
    if [ -e "$RUN_ROOT" ] && [ -n "$(find "$RUN_ROOT" -mindepth 1 -maxdepth 1 -print -quit)" ]; then
        printf '[ERROR] Fresh mode will not overwrite existing results: %s\n' "$RUN_ROOT" >&2
        exit 1
    fi
    mkdir -p "$OUTPUT_ROOT" "$RESTART_ROOT" "$WORK_ROOT"
    printf '%s' "$EXPECTED" > "$CONFIG"
else
    [ -f "$CONFIG" ] || { printf '[ERROR] Resume requires %s\n' "$CONFIG" >&2; exit 1; }
    printf '%s' "$EXPECTED" | cmp -s - "$CONFIG" || { printf '[ERROR] Resume settings differ from the saved configuration.\n' >&2; exit 1; }
fi

TOTAL=$((LAST_YEAR-FIRST_YEAR+1))
YEAR=$FIRST_YEAR
STEP=0
while [ "$YEAR" -le "$LAST_YEAR" ]; do
    NEXT_YEAR=$((YEAR+1))
    YEAR_DIR="$WORK_ROOT/$YEAR"
    OUT_DIR="$OUTPUT_ROOT/$YEAR"
    RESTART_FILE="$RESTART_ROOT/restart$(printf '%04d010100' "$NEXT_YEAR").nc"
    MARKER="$YEAR_DIR/year.complete"
    if [ "$RUN_MODE" = resume ] && [ -f "$MARKER" ]; then
        "$PYTHON_CMD" "$HELPER" validate-year "$OUT_DIR/o_outflw_${YEAR}.nc" "$RESTART_FILE" "$YEAR" 80 120
        printf 'Year %s already complete; validated and skipped.\n' "$YEAR"
        YEAR=$NEXT_YEAR
        continue
    fi
    if [ -n "$(find "$YEAR_DIR" "$OUT_DIR" -maxdepth 0 -print -quit 2>/dev/null)" ]; then
        if [ -e "$YEAR_DIR" ] || [ -e "$OUT_DIR" ] || [ -e "$RESTART_FILE" ]; then
            printf '[ERROR] Partial products exist for year %s; choose a new RUN_ROOT.\n' "$YEAR" >&2
            exit 1
        fi
    fi
    mkdir -p "$YEAR_DIR" "$OUT_DIR"
    if [ "$YEAR" -eq "$FIRST_YEAR" ]; then
        LRESTART=.FALSE.
        CRESTSTO=NONE
    else
        LRESTART=.TRUE.
        CRESTSTO="$RESTART_ROOT/restart$(printf '%04d010100' "$YEAR").nc"
        if [ ! -f "$CRESTSTO" ]; then
            printf '[ERROR] Previous annual Restart is missing: %s\n' "$CRESTSTO" >&2
            exit 1
        fi
    fi
    RUNOFF_FILE="$RUNOFF_DIR/runoff${YEAR}.nc"
    if [ ! -f "$RUNOFF_FILE" ]; then
        printf '[ERROR] Missing runoff file: %s\n' "$RUNOFF_FILE" >&2
        exit 1
    fi
    cat > "$YEAR_DIR/input_cmf.nam" <<EOF
&NRUNVER
LADPSTP=.TRUE.                 ! Use adaptive substeps under the configured base timestep.
LPTHOUT=.TRUE.                 ! Route flow through the standard bifurcation network.
LDAMOUT=.TRUE.                 ! Enable reservoir operation and reservoir-specific outputs.
LRESTART=$LRESTART             ! Initialize the first year; continue later years from the prior Restart.
/
&NDIMTIME
CDIMINFO="$DIMINFO"           ! Map and runoff-grid dimensions for the input matrix.
DT=3600                         ! Base model timestep [s].
IFRQ_INP=24                     ! Update daily runoff forcing every 24 hours.
/
&NPARAM
PMANRIV=0.03D0                 ! River Manning roughness [s m-1/3].
PMANFLD=0.10D0                 ! Floodplain Manning roughness [s m-1/3].
PDSTMTH=10000.D0                ! Downstream distance at the river mouth [m].
PCADP=0.7D0                    ! CFL coefficient for adaptive timestep control [-].
/
&NSIMTIME
SYEAR=$YEAR                    ! Calendar year for this annual segment.
SMON=1                         ! Start on January 1.
SDAY=1                         ! Simulation start day.
SHOUR=0                        ! Simulation start hour [0-23].
EYEAR=$NEXT_YEAR               ! End at the next January 1 (exclusive).
EMON=1                         ! Simulation end month (end time is exclusive).
EDAY=1                         ! Simulation end day (end time is exclusive).
EHOUR=0                        ! Simulation end hour (end time is exclusive).
/
&NMAP
LMAPCDF=.FALSE.                 ! Read the standard individual NetCDF map files.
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
CVNREST="restart"             ! Restart filename prefix.
LRESTCDF=.TRUE.                ! Use NetCDF Restart files.
IFRQ_RST=0                     ! Write Restart only at the end of this segment.
/
&NFORCE
LINPCDF=.TRUE.                 ! Read annual NetCDF runoff files.
CROFFREQ="YEAR"                ! One input file per calendar year.
LINTERP=.TRUE.                 ! Map runoff with the prepared input matrix.
LITRPCDF=.TRUE.                ! Read the input matrix from NetCDF.
CINPMAT="$INPMAT"             ! Matrix paired with this map and forcing grid.
DROFUNIT=86400000               ! Convert source runoff from mm/day to mm/s.
CROFDIR="$RUNOFF_DIR"         ! Directory containing runoffYYYY.nc.
CROFPRE="runoff"               ! Annual runoff filename prefix.
CROFSUF=".nc"                  ! Annual runoff filename suffix.
CVNROF="runoff"                ! Runoff variable name in each NetCDF file.
CVNTIME="time"                 ! CF time-coordinate variable name.
/
&NDAMOUT
CDAMFILE="$PARAM_FILE"        ! Header-first reservoir parameter table from s05.
LDAMCSV=$WRITE_RESERVOIR_CSV   ! Enable or disable reservoir-specific CSV diagnostics.
LDAMCDF=$WRITE_RESERVOIR_NETCDF ! Enable or disable reservoir-specific NetCDF diagnostics.
CDAMOUTDIR="$OUT_DIR/"        ! Store diagnostics alongside this year's gridded output.
CDAMCSV_LAYOUT="$CSV_LAYOUT"  ! COMBINED or SEPARATE CSV arrangement.
LDAMH22=$LDAMH22               ! Select Hanazaki 2022 when TRUE; otherwise Yamazaki–Funato.
LDAMYBY=$YEAR_BY_YEAR          ! Activate reservoirs at their construction years when TRUE.
LiVnorm=.FALSE.                ! Do not initialize cold-start reservoirs to normal volume.
/
&NOUTPUT
CMF_BASE="$CMF_V50_ROOT"     ! Repository root used to resolve shared model resources.
COUTVAR_TABLE=""              ! Use CMF_BASE/variable_table/output_variables.csv.
COUTDIR="$OUT_DIR/"           ! Annual gridded output directory.
CVARSOUT="outflw,rivdph,damsto,daminf" ! Discharge, depth, operation storage, and operation inflow.
COUTTAG="_${YEAR}"            ! Identify the annual segment in output filenames.
LOUTVEC=.FALSE.                ! Write gridded output, not vector output.
LOUTCDF=.TRUE.                 ! Write NetCDF output.
IFRQ_OUT=24                    ! Save daily output [hours].
/
EOF
    cp "$YEAR_DIR/input_cmf.nam" "$YEAR_DIR/input_cmf_${YEAR}.nam"
    STEP=$((STEP+1))
    cmf_check_step "$STEP" "$TOTAL" "Run $SCHEME reservoir simulation for $YEAR"
    if (cd "$YEAR_DIR" && OMP_NUM_THREADS="$OMP_NUM_THREADS" "$EXEC_CMF" < input_cmf.nam > "console_${YEAR}.log" 2>&1); then :
    else printf '[ERROR] Model failed in year %s; inspect %s/console_%s.log\n' "$YEAR" "$YEAR_DIR" "$YEAR" >&2; exit 1; fi
    "$PYTHON_CMD" "$HELPER" validate-year "$OUT_DIR/o_outflw_${YEAR}.nc" "$RESTART_FILE" "$YEAR" 80 120
    printf 'complete\n' > "$MARKER"
    YEAR=$NEXT_YEAR
done

cmf_check_success
printf 'Reservoir experiment (%s) complete: %s–%s\n' "$SCHEME" "$FIRST_YEAR" "$LAST_YEAR"
printf 'Outputs: %s; Restarts: %s; run logs and namelists: %s\n' "$OUTPUT_ROOT" "$RESTART_ROOT" "$WORK_ROOT"
