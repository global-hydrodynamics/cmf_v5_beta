#!/bin/sh
# Run the Mekong reservoir-operation experiment with Phase 3 parameters.
set -eu

: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# -------------------------- User settings ------------------------------
FIRST_YEAR=${FIRST_YEAR:-2000}                 # First simulation year.
LAST_YEAR=${LAST_YEAR:-2010}                   # Last simulation year, inclusive.
SCHEME=${SCHEME:-yamazaki_funato}              # yamazaki_funato or hanazaki_2022.
OMP_NUM_THREADS=${OMP_NUM_THREADS:-4}           # Non-MPI OpenMP threads.
RUN_MODE=${RUN_MODE:-fresh}                    # fresh refuses prior results; resume validates completed years.
YEAR_BY_YEAR=${YEAR_BY_YEAR:-.TRUE.}            # Activate each reservoir from its construction year.
WRITE_RESERVOIR_CSV=${WRITE_RESERVOIR_CSV:-.TRUE.} # Write reservoir-specific CSV time series.
WRITE_RESERVOIR_NETCDF=${WRITE_RESERVOIR_NETCDF:-.TRUE.} # Write reservoir-specific NetCDF time series.
CSV_LAYOUT=${CSV_LAYOUT:-COMBINED}             # COMBINED or SEPARATE reservoir CSV layout.
RUN_ROOT=${RUN_ROOT:-"$CMF_V50_ROOT/tutorial/ext03-reservoir_operation/out/reservoir_operation"}
PYTHON_CMD=${PYTHON_CMD:-python3}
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
    *) printf '[ERROR] SCHEME must be yamazaki_funato or hanazaki_2022.\n' >&2; exit 2 ;;
esac
case "$YEAR_BY_YEAR" in .TRUE.|.FALSE.) ;; *) printf '[ERROR] YEAR_BY_YEAR must be .TRUE. or .FALSE.\n' >&2; exit 2 ;; esac
case "$RUN_MODE" in fresh|resume) ;; *) printf '[ERROR] RUN_MODE must be fresh or resume.\n' >&2; exit 2 ;; esac
case "$FIRST_YEAR:$LAST_YEAR" in *[!0-9:]*|:*|*:) printf '[ERROR] Year settings must be integers.\n' >&2; exit 2 ;; esac
if [ "$FIRST_YEAR" -gt "$LAST_YEAR" ]; then printf '[ERROR] FIRST_YEAR must be <= LAST_YEAR.\n' >&2; exit 2; fi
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
    if [ "$YEAR" -eq "$FIRST_YEAR" ]; then LRESTART=.FALSE.; CRESTSTO=NONE
    else
        LRESTART=.TRUE.
        CRESTSTO="$RESTART_ROOT/restart$(printf '%04d010100' "$YEAR").nc"
        [ -f "$CRESTSTO" ] || { printf '[ERROR] Previous annual Restart is missing: %s\n' "$CRESTSTO" >&2; exit 1; }
    fi
    RUNOFF_FILE="$RUNOFF_DIR/runoff${YEAR}.nc"
    [ -f "$RUNOFF_FILE" ] || { printf '[ERROR] Missing runoff file: %s\n' "$RUNOFF_FILE" >&2; exit 1; }
    cat > "$YEAR_DIR/input_cmf.nam" <<EOF
&NRUNVER
LADPSTP=.TRUE.
LPTHOUT=.TRUE.
LDAMOUT=.TRUE.
LRESTART=$LRESTART
/
&NDIMTIME
CDIMINFO="$DIMINFO"
DT=3600
IFRQ_INP=24
/
&NPARAM
PMANRIV=0.03D0
PMANFLD=0.10D0
PDSTMTH=10000.D0
PCADP=0.7D0
/
&NSIMTIME
SYEAR=$YEAR
SMON=1
SDAY=1
SHOUR=0
EYEAR=$NEXT_YEAR
EMON=1
EDAY=1
EHOUR=0
/
&NMAP
LMAPCDF=.FALSE.
CNEXTXY="$MAPDIR/nextxy.nc"
CGRAREA="$MAPDIR/ctmare.nc"
CELEVTN="$MAPDIR/elevtn.nc"
CNXTDST="$MAPDIR/nxtdst.nc"
CRIVLEN="$MAPDIR/rivlen.nc"
CFLDHGT="$MAPDIR/fldhgt.nc"
CRIVWTH="$MAPDIR/rivwth_merit.nc"
CRIVHGT="$MAPDIR/rivhgt.nc"
CRIVMAN="$MAPDIR/rivman.nc"
CPTHOUT="$MAPDIR/bifprm.nc"
/
&NRESTART
CRESTSTO="$CRESTSTO"
CRESTDIR="$RESTART_ROOT/"
CVNREST="restart"
LRESTCDF=.TRUE.
IFRQ_RST=0
/
&NFORCE
LINPCDF=.TRUE.
CROFFREQ="YEAR"
LINTERP=.TRUE.
LITRPCDF=.TRUE.
CINPMAT="$INPMAT"
DROFUNIT=86400000
CROFDIR="$RUNOFF_DIR"
CROFPRE="runoff"
CROFSUF=".nc"
CVNROF="runoff"
CVNTIME="time"
/
&NDAMOUT
CDAMFILE="$PARAM_FILE"
LDAMCSV=$WRITE_RESERVOIR_CSV
LDAMCDF=$WRITE_RESERVOIR_NETCDF
CDAMOUTDIR="$OUT_DIR/"
CDAMCSV_LAYOUT="$CSV_LAYOUT"
LDAMH22=$LDAMH22
LDAMYBY=$YEAR_BY_YEAR
LiVnorm=.FALSE.
/
&NOUTPUT
CMF_BASE="$CMF_V50_ROOT"
COUTVAR_TABLE=""
COUTDIR="$OUT_DIR/"
CVARSOUT="outflw,rivdph,damsto,daminf"
COUTTAG="_${YEAR}"
LOUTVEC=.FALSE.
LOUTCDF=.TRUE.
IFRQ_OUT=24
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
