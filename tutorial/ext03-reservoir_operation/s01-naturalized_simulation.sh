#!/bin/sh
# Run the 1979–2010 naturalized Mekong experiment as annual segments linked by
# NetCDF Restarts. Spin-up years initialize the model; only 1981–2010 are used
# for reservoir discharge statistics. Resume continues a matching interrupted run.
# Run from the repository root: sh tutorial/ext03-reservoir_operation/s01-naturalized_simulation.sh
set -eu

# CaMa-Flood general setting (check CMF root, import CMF common shell functions)
PYTHON_CMD=${PYTHON_CMD:-python3}
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
# Periods and restart policy.
RUN_MODE=${RUN_MODE:-fresh}  # fresh protects prior results; resume continues a matching run.
FIRST_YEAR=${FIRST_YEAR:-1979}  # First simulated year; begins without a Restart.
SPINUP_END_YEAR=${SPINUP_END_YEAR:-1980}  # Spin-up end year; these years are excluded from statistics.
ESTIMATION_START_YEAR=${ESTIMATION_START_YEAR:-1981}  # First year used by the flow-statistics step.
LAST_YEAR=${LAST_YEAR:-2010}  # Inclusive final year; may be shortened for a focused run.

# Inputs, execution, and Tutorial-owned outputs.
RUNOFF_DIR=${RUNOFF_DIR:-"$CMF_V50_ROOT/inp/repo-mek_1deg"}  # Annual NetCDF runoff paired with the Mekong input matrix.
OMP_NUM_THREADS=${OMP_NUM_THREADS:-4}  # OpenMP threads for this non-MPI experiment.
RUN_ROOT=${RUN_ROOT:-"$CMF_V50_ROOT/tutorial/ext03-reservoir_operation/out/naturalized"}  # Holds outputs, Restarts, Namelists, and logs.
# ----------------------------------------------------------------------
# User settings end here. Map paths and run-directory layout follow.
# ----------------------------------------------------------------------

TUTORIAL_DIR="${CMF_V50_ROOT}/tutorial/ext03-reservoir_operation"
MAPDIR="${CMF_V50_ROOT}/map/mekong_15min"
INPMAT_TAG="repo-mek_1deg"
DIMINFO="${MAPDIR}/diminfo_${INPMAT_TAG}.nml"
INPMAT="${MAPDIR}/inpmat_${INPMAT_TAG}.nc"
EXEC_CMF="${CMF_V50_ROOT}/src_main/MAIN_cmf"
HELPER="${TUTORIAL_DIR}/script/check_naturalized_simulation.py"
WORK_DIR="${RUN_ROOT}/runs"
RESTART_DIR="${RUN_ROOT}/restart"
SPINUP_DIR="${RUN_ROOT}/spinup"
ESTIMATION_DIR="${RUN_ROOT}/estimation"
MANIFEST="${RUN_ROOT}/run_config.txt"

cmf_check_init "Naturalized Mekong runoff simulation"

check_no_later_year_products() {
    INCOMPLETE_YEAR=$1
    LATER_YEAR=$((INCOMPLETE_YEAR + 1))
    while [ "$LATER_YEAR" -le "$LAST_YEAR" ]; do
        LATER_NEXT_YEAR=$((LATER_YEAR + 1))
        LATER_YEAR_DIR="$WORK_DIR/$LATER_YEAR"
        LATER_MARKER="$LATER_YEAR_DIR/year.complete"
        LATER_RESTART="$RESTART_DIR/restart$(printf '%04d010100' "$LATER_NEXT_YEAR").nc"
        if [ "$LATER_YEAR" -le "$SPINUP_END_YEAR" ]; then
            LATER_OUTPUT_DIR="$SPINUP_DIR"
        else
            LATER_OUTPUT_DIR="$ESTIMATION_DIR"
        fi
        LATER_OUTPUT="$LATER_OUTPUT_DIR/o_outflw${LATER_YEAR}.nc"
        if [ -e "$LATER_MARKER" ] || [ -e "$LATER_OUTPUT" ] || [ -e "$LATER_RESTART" ] || [ -e "$LATER_YEAR_DIR" ]; then
            printf '[ERROR] Later-year products exist for %s after incomplete year %s; refusing to guess how to repair the Restart history.\n' "$LATER_YEAR" "$INCOMPLETE_YEAR" >&2
            exit 1
        fi
        LATER_YEAR=$LATER_NEXT_YEAR
    done
}

case "$RUN_MODE" in
    fresh|resume) ;;
    *) printf '[ERROR] RUN_MODE must be fresh or resume (got %s).\n' "$RUN_MODE" >&2; exit 2 ;;
esac
case "$FIRST_YEAR:$SPINUP_END_YEAR:$ESTIMATION_START_YEAR:$LAST_YEAR" in
    *[!0-9:]*|:*|*:) printf '[ERROR] Year settings must be integers.\n' >&2; exit 2 ;;
esac
if [ "$FIRST_YEAR" -gt "$LAST_YEAR" ] || [ "$SPINUP_END_YEAR" -lt "$FIRST_YEAR" ] || \
   [ "$ESTIMATION_START_YEAR" -ne "$((SPINUP_END_YEAR + 1))" ]; then
    printf '[ERROR] Require FIRST_YEAR <= SPINUP_END_YEAR, ESTIMATION_START_YEAR = SPINUP_END_YEAR + 1, and LAST_YEAR >= FIRST_YEAR.\n' >&2
    exit 2
fi

for REQUIRED in "$EXEC_CMF" "$DIMINFO" "$INPMAT" "$HELPER"; do
    if [ ! -f "$REQUIRED" ]; then
        printf '[ERROR] Required file is missing: %s\n' "$REQUIRED" >&2
        exit 1
    fi
done
if [ ! -d "$RUNOFF_DIR" ]; then
    printf '[ERROR] repo-mek_1deg runoff directory is missing: %s\n' "$RUNOFF_DIR" >&2
    printf 'Set RUNOFF_DIR to an equivalent annual NetCDF dataset; this workflow does not download or regenerate it.\n' >&2
    exit 1
fi
"$PYTHON_CMD" "$HELPER" check-forcing "$RUNOFF_DIR" "$FIRST_YEAR" "$LAST_YEAR" 20 30
"$PYTHON_CMD" "$HELPER" check-mapping "$INPMAT" 80 120 20 30

EXEC_SIGNATURE=$(cksum "$EXEC_CMF")
EXPECTED_CONFIG=$(cat <<EOF
map=$MAPDIR
input_matrix=$INPMAT
runoff_dir=$RUNOFF_DIR
first_year=$FIRST_YEAR
spinup_end_year=$SPINUP_END_YEAR
estimation_start_year=$ESTIMATION_START_YEAR
omp_threads=$OMP_NUM_THREADS
runoff_contract=annual NetCDF runoffYYYY.nc, 20x30 float32, mm/day, daily CF time bounds, divide by 86400000
map_contract=NetCDF individual Mekong map, diminfo_repo-mek_1deg.nml, inpmat_repo-mek_1deg.nc
model_executable_cksum=$EXEC_SIGNATURE
EOF
)
if [ "$RUN_MODE" = fresh ]; then
    if [ -e "$RUN_ROOT" ] && [ -n "$(find "$RUN_ROOT" -mindepth 1 -maxdepth 1 -print -quit)" ]; then
        printf '[ERROR] Fresh mode will not overwrite existing results: %s\n' "$RUN_ROOT" >&2
        printf 'Use RUN_MODE=resume to continue a matching run, or select a new RUN_ROOT.\n' >&2
        exit 1
    fi
    mkdir -p "$WORK_DIR" "$RESTART_DIR" "$SPINUP_DIR" "$ESTIMATION_DIR"
    printf '%s\n' "$EXPECTED_CONFIG" > "$MANIFEST"
else
    if [ ! -f "$MANIFEST" ]; then
        printf '[ERROR] Cannot resume without the run configuration: %s\n' "$MANIFEST" >&2
        exit 1
    fi
    ACTUAL_CONFIG=$(cat "$MANIFEST")
    if [ "$ACTUAL_CONFIG" != "$EXPECTED_CONFIG" ]; then
        printf '[ERROR] Resume settings differ from the saved run configuration.\n' >&2
        printf 'Use the original map, runoff, period, OpenMP setting and executable, or choose a new RUN_ROOT.\n' >&2
        exit 1
    fi
fi

YEAR_COUNT=$((LAST_YEAR - FIRST_YEAR + 1))
TOTAL_STEPS=$((1 + YEAR_COUNT))
STEP_NUMBER=1
cmf_check_step "$STEP_NUMBER" "$TOTAL_STEPS" "Prepare tutorial-owned annual run directories"
mkdir -p "$WORK_DIR" "$RESTART_DIR" "$SPINUP_DIR" "$ESTIMATION_DIR"
cp "$EXEC_CMF" "$WORK_DIR/MAIN_cmf"
YEAR=$FIRST_YEAR
while [ "$YEAR" -le "$LAST_YEAR" ]; do
    NEXT_YEAR=$((YEAR + 1))
    YEAR_DIR="$WORK_DIR/$YEAR"
    if [ "$YEAR" -le "$SPINUP_END_YEAR" ]; then
        OUTPUT_DIR="$SPINUP_DIR"
        PERIOD_CLASS=spinup
    else
        OUTPUT_DIR="$ESTIMATION_DIR"
        PERIOD_CLASS=estimation
    fi
    OUTPUT_FILE="$OUTPUT_DIR/o_outflw${YEAR}.nc"
    RESTART_FILE="$RESTART_DIR/restart$(printf '%04d010100' "$NEXT_YEAR").nc"
    MARKER="$YEAR_DIR/year.complete"
    YEAR_NAMELIST="$YEAR_DIR/input_cmf_${YEAR}.nam"
    ACTIVE_NAMELIST="$YEAR_DIR/input_cmf.nam"

    if [ "$RUN_MODE" = resume ] && [ -f "$MARKER" ]; then
        "$PYTHON_CMD" "$HELPER" validate-year "$OUTPUT_FILE" "$RESTART_FILE" "$YEAR" 80 120
        printf 'Year %s is already complete; validated and skipped.\n' "$YEAR"
        PREVIOUS_RESTART="$RESTART_FILE"
        YEAR=$NEXT_YEAR
        continue
    fi
    if [ "$RUN_MODE" = "resume" ]; then
        check_no_later_year_products "$YEAR"
        if [ "$YEAR" -gt "$FIRST_YEAR" ]; then
            PREVIOUS_YEAR=$((YEAR - 1))
            PREVIOUS_OUTPUT_DIR="$ESTIMATION_DIR"
            if [ "$PREVIOUS_YEAR" -le "$SPINUP_END_YEAR" ]; then
                PREVIOUS_OUTPUT_DIR="$SPINUP_DIR"
            fi
            PREVIOUS_OUTPUT="$PREVIOUS_OUTPUT_DIR/o_outflw${PREVIOUS_YEAR}.nc"
            PREVIOUS_RESTART="$RESTART_DIR/restart$(printf '%04d010100' "$YEAR").nc"
            if [ ! -f "$WORK_DIR/$PREVIOUS_YEAR/year.complete" ]; then
                printf '[ERROR] Previous year %s is not marked complete; refusing to resume %s.\n' "$PREVIOUS_YEAR" "$YEAR" >&2
                exit 1
            fi
            "$PYTHON_CMD" "$HELPER" validate-year "$PREVIOUS_OUTPUT" "$PREVIOUS_RESTART" "$PREVIOUS_YEAR" 80 120
        fi
        if [ -e "$OUTPUT_FILE" ] || [ -e "$RESTART_FILE" ] || [ -e "$YEAR_DIR" ]; then
            printf '[INFO] Replacing only incomplete-year products for %s.\n' "$YEAR"
            rm -f "$OUTPUT_FILE" "$RESTART_FILE"
            rm -rf "$YEAR_DIR"
        fi
    elif [ -e "$OUTPUT_FILE" ] || [ -e "$RESTART_FILE" ] || [ -e "$MARKER" ]; then
        printf '[ERROR] Partial or unmarked products exist for year %s; refusing to overwrite.\n' "$YEAR" >&2
        printf 'Use RUN_MODE=resume to replace the first incomplete year, or select a new RUN_ROOT.\n' >&2
        exit 1
    fi
    if [ "$YEAR" -gt "$FIRST_YEAR" ]; then
        PREVIOUS_YEAR=$((YEAR - 1))
        PREVIOUS_RESTART="$RESTART_DIR/restart$(printf '%04d010100' "$YEAR").nc"
        if [ ! -f "$PREVIOUS_RESTART" ] || [ ! -f "$WORK_DIR/$PREVIOUS_YEAR/year.complete" ]; then
            printf '[ERROR] Previous annual Restart is not complete: %s\n' "$PREVIOUS_RESTART" >&2
            exit 1
        fi
    fi

    mkdir -p "$YEAR_DIR"
    RUNOFF_FILE="$RUNOFF_DIR/runoff${YEAR}.nc"
    if [ ! -f "$RUNOFF_FILE" ]; then
        printf '[ERROR] Missing annual runoff NetCDF for year %s: %s\n' "$YEAR" "$RUNOFF_FILE" >&2
        exit 1
    fi
    if [ "$YEAR" -eq "$FIRST_YEAR" ]; then
        LRESTART=".FALSE."
        CRESTSTO="NONE"
    else
        LRESTART=".TRUE."
        CRESTSTO="$PREVIOUS_RESTART"
    fi
    cat > "$ACTIVE_NAMELIST" <<EOF
&NRUNVER
LADPSTP = .TRUE.               ! Use adaptive substeps under the configured base timestep.
LPTHOUT = .TRUE.               ! Route flow through the standard bifurcation network.
LDAMOUT = .FALSE.              ! Disable reservoir operation for naturalized-flow statistics.
LRESTART = ${LRESTART}         ! Initialize the first year; continue later years from the prior Restart.
/
&NDIMTIME
CDIMINFO = "${DIMINFO}"       ! Map and runoff-grid dimensions for the input matrix.
DT = 3600                     ! Base model timestep [s].
IFRQ_INP = 24                  ! Update the daily runoff forcing every 24 hours.
/
&NPARAM
PMANRIV = 0.03D0              ! River Manning roughness [s m-1/3].
PMANFLD = 0.10D0              ! Floodplain Manning roughness [s m-1/3].
PDSTMTH = 10000.D0             ! Downstream distance at the river mouth [m].
PCADP = 0.7D0                 ! CFL coefficient for adaptive timestep control [-].
/
&NSIMTIME
SYEAR = ${YEAR}               ! Calendar year for this annual segment.
SMON = 1                      ! Start on January 1.
SDAY = 1                    ! Simulation start day.
SHOUR = 0                   ! Simulation start hour [0-23].
EYEAR = ${NEXT_YEAR}          ! End at the next January 1 (exclusive).
EMON = 1                    ! Simulation end month (end time is exclusive).
EDAY = 1                    ! Simulation end day (end time is exclusive).
EHOUR = 0                   ! Simulation end hour (end time is exclusive).
/
&NMAP
LMAPCDF = .FALSE.              ! Read the standard individual NetCDF map files.
CNEXTXY = "${MAPDIR}/nextxy.nc" ! River-network downstream connectivity.
CGRAREA = "${MAPDIR}/ctmare.nc" ! Unit-catchment area [m2].
CELEVTN = "${MAPDIR}/elevtn.nc" ! River-bank elevation [m].
CNXTDST = "${MAPDIR}/nxtdst.nc" ! Distance to downstream outlet [m].
CRIVLEN = "${MAPDIR}/rivlen.nc" ! River-channel length [m].
CFLDHGT = "${MAPDIR}/fldhgt.nc" ! Floodplain elevation profile [m].
CRIVWTH = "${MAPDIR}/rivwth_merit.nc" ! MERIT-based river width [m].
CRIVHGT = "${MAPDIR}/rivhgt.nc" ! River-channel depth [m].
CRIVMAN = "${MAPDIR}/rivman.nc" ! River Manning roughness [s m-1/3].
CPTHOUT = "${MAPDIR}/bifprm.nc" ! Bifurcation-routing parameters.
/
&NRESTART
CRESTSTO = "${CRESTSTO}"     ! Previous annual Restart; NONE for the first year.
CRESTDIR = "${RESTART_DIR}/"  ! Directory for annual NetCDF Restart files.
CVNREST = "restart"           ! Restart filename prefix.
LRESTCDF = .TRUE.              ! Use NetCDF Restart files.
IFRQ_RST = 0                   ! Write Restart only at the end of this segment.
/
&NFORCE
LINPCDF = .TRUE.               ! Read annual NetCDF runoff files.
CROFFREQ = "YEAR"              ! One input file per calendar year.
LINTERP = .TRUE.               ! Map runoff with the prepared input matrix.
LITRPCDF = .TRUE.              ! Read the input matrix from NetCDF.
CINPMAT = "${INPMAT}"         ! Matrix paired with the Mekong map and forcing grid.
DROFUNIT = 86400000            ! Convert source runoff from mm/day to mm/s.
CROFDIR = "${RUNOFF_DIR}"     ! Directory containing runoffYYYY.nc.
CROFPRE = "runoff"             ! Annual runoff filename prefix.
CROFSUF = ".nc"                ! Annual runoff filename suffix.
CVNROF = "runoff"              ! Runoff variable name in each NetCDF file.
CVNTIME = "time"               ! CF time-coordinate variable name.
/
&NOUTPUT
CMF_BASE = "${CMF_V50_ROOT}"  ! Repository root used to resolve shared model resources.
COUTVAR_TABLE = ""            ! Use CMF_BASE/variable_table/output_variables.csv.
COUTDIR = "${OUTPUT_DIR}/"    ! Spin-up or estimation output directory for this year.
CVARSOUT = "outflw"            ! Daily river discharge used by later estimation steps.
COUTTAG = "${YEAR}"           ! Identify the annual segment in output filenames.
LOUTVEC = .FALSE.              ! Write gridded output, not vector output.
LOUTCDF = .TRUE.               ! Write NetCDF output.
IFRQ_OUT = 24                  ! Save daily output [hours].
/
EOF
    cp "$ACTIVE_NAMELIST" "$YEAR_NAMELIST"
    STEP_NUMBER=$((STEP_NUMBER + 1))
    cmf_check_step "$STEP_NUMBER" "$TOTAL_STEPS" "Run ${PERIOD_CLASS} year ${YEAR}"
    START_SECONDS=$(date +%s)
    if (cd "$YEAR_DIR" && OMP_NUM_THREADS="$OMP_NUM_THREADS" ./../MAIN_cmf < input_cmf.nam > "console_${YEAR}.log" 2>&1); then
        RUN_STATUS=0
    else
        RUN_STATUS=$?
    fi
    ELAPSED_SECONDS=$(($(date +%s) - START_SECONDS))
    {
        printf 'Year: %s\n' "$YEAR"
        printf 'Period: %s\n' "$PERIOD_CLASS"
        printf 'Elapsed seconds: %s\n' "$ELAPSED_SECONDS"
        printf 'Exit status: %s\n' "$RUN_STATUS"
    } > "$YEAR_DIR/run_time_${YEAR}.log"
    if [ "$RUN_STATUS" -ne 0 ]; then
        printf '[ERROR] Model failed in year %s; see %s/console_%s.log\n' "$YEAR" "$YEAR_DIR" "$YEAR" >&2
        exit "$RUN_STATUS"
    fi
    if [ ! -f "$YEAR_DIR/log_CaMa.txt" ]; then
        printf '[ERROR] Model returned success but did not create its run log: %s/log_CaMa.txt\n' "$YEAR_DIR" >&2
        exit 1
    fi
    cp "$YEAR_DIR/log_CaMa.txt" "$YEAR_DIR/log_CaMa_${YEAR}.txt"
    "$PYTHON_CMD" "$HELPER" validate-year "$OUTPUT_FILE" "$RESTART_FILE" "$YEAR" 80 120
    printf 'complete\n' > "$MARKER"
    PREVIOUS_RESTART="$RESTART_FILE"
    YEAR=$NEXT_YEAR
done

cmf_check_success
printf 'Naturalized run completed through %s. Spin-up outputs: %s; estimation outputs: %s\n' "$LAST_YEAR" "$SPINUP_DIR" "$ESTIMATION_DIR"
printf 'Annual logs, Namelists, and completion markers: %s\n' "$WORK_DIR"
printf 'Annual NetCDF restarts: %s\n' "$RESTART_DIR"
