#!/bin/sh
# Produce annual naturalized Mekong discharge records with chained NetCDF Restarts.
# Run from any directory with CMF_V50_ROOT set: sh tutorial/ext03-reservoir_operation/s01-naturalized_simulation.sh
set -eu

# CaMa-Flood general setting (check CMF root, import CMF common shell functions)
: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# -------------------------- User settings ------------------------------
RUN_MODE=${RUN_MODE:-fresh}  # fresh refuses prior results; resume validates and continues them.
RUN_ROOT=${RUN_ROOT:-"${CMF_V50_ROOT}/tutorial/ext03-reservoir_operation/out/naturalized"}  # Tutorial-owned results; never points into shared map/input data.
RUNOFF_DIR=${RUNOFF_DIR:-"${CMF_V50_ROOT}/inp/repo-mek_1deg"}  # Tracked annual NetCDF runoff; override only for an equivalent dataset.
FIRST_YEAR=${FIRST_YEAR:-1979}  # First available simulation year; begins without a Restart.
SPINUP_END_YEAR=${SPINUP_END_YEAR:-1980}  # Years through this value are excluded from discharge statistics.
ESTIMATION_START_YEAR=${ESTIMATION_START_YEAR:-1981}  # First year retained for later discharge statistics.
LAST_YEAR=${LAST_YEAR:-2010}  # Last available year; reduce for focused validation.
OMP_NUM_THREADS=${OMP_NUM_THREADS:-4}  # OpenMP threads for non-MPI execution.
PYTHON_CMD=${PYTHON_CMD:-python3}  # Python with netCDF4 for focused forcing/output validation.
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
   [ "$ESTIMATION_START_YEAR" -ne "$((SPINUP_END_YEAR + 1))" ] || [ "$LAST_YEAR" -lt "$FIRST_YEAR" ]; then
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
PREVIOUS_RESTART=""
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
LADPSTP = .TRUE.
LPTHOUT = .TRUE.
LDAMOUT = .FALSE.
LRESTART = ${LRESTART}
/
&NDIMTIME
CDIMINFO = "${DIMINFO}"
DT = 3600
IFRQ_INP = 24
/
&NPARAM
PMANRIV = 0.03D0
PMANFLD = 0.10D0
PDSTMTH = 10000.D0
PCADP = 0.7D0
/
&NSIMTIME
SYEAR = ${YEAR}
SMON = 1
SDAY = 1
SHOUR = 0
EYEAR = ${NEXT_YEAR}
EMON = 1
EDAY = 1
EHOUR = 0
/
&NMAP
LMAPCDF = .FALSE.
CNEXTXY = "${MAPDIR}/nextxy.nc"
CGRAREA = "${MAPDIR}/ctmare.nc"
CELEVTN = "${MAPDIR}/elevtn.nc"
CNXTDST = "${MAPDIR}/nxtdst.nc"
CRIVLEN = "${MAPDIR}/rivlen.nc"
CFLDHGT = "${MAPDIR}/fldhgt.nc"
CRIVWTH = "${MAPDIR}/rivwth_merit.nc"
CRIVHGT = "${MAPDIR}/rivhgt.nc"
CRIVMAN = "${MAPDIR}/rivman.nc"
CPTHOUT = "${MAPDIR}/bifprm.nc"
/
&NRESTART
CRESTSTO = "${CRESTSTO}"
CRESTDIR = "${RESTART_DIR}/"
CVNREST = "restart"
LRESTCDF = .TRUE.
IFRQ_RST = 0
/
&NFORCE
LINPCDF = .TRUE.
CROFFREQ = "YEAR"
LINTERP = .TRUE.
LITRPCDF = .TRUE.
CINPMAT = "${INPMAT}"
DROFUNIT = 86400000
CROFDIR = "${RUNOFF_DIR}"
CROFPRE = "runoff"
CROFSUF = ".nc"
CVNROF = "runoff"
CVNTIME = "time"
/
&NOUTPUT
CMF_BASE = "${CMF_V50_ROOT}"
COUTVAR_TABLE = ""
COUTDIR = "${OUTPUT_DIR}/"
CVARSOUT = "outflw"
COUTTAG = "${YEAR}"
LOUTVEC = .FALSE.
LOUTCDF = .TRUE.
IFRQ_OUT = 24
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
