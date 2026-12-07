#!/bin/sh
set -eu

: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# Run a base-Map control simulation to create the reference discharge series
# used by the later inflow dataset. The first year (2000) is spin-up only; the
# target year (2001) writes hourly outflw. No inflow overlay or inflow dataset is
# selected here. The annual Restart carries the initialized state into 2001.

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
OMP_NUM_THREADS=4                    # OpenMP threads for the serial-domain sample.
DT=600                                # Base model timestep [s], matching Tutorial 02.
SPINUP_YEAR=2000                      # Initialization year; its outflw is not retained.
TARGET_YEAR=2001                      # Full year exported as hourly mean discharge.
MAPDIR="$CMF_V50_ROOT/map/mekong_15min" # Read-only Base Map; no inflow overlay.
RUNOFF_DIR="$CMF_V50_ROOT/inp/repo-mek_1deg" # Daily NetCDF runoff input.
RUNDIR="$SCRIPT_DIR/out/CTRL"       # Tutorial-local, Git-ignored experiment output.
EXEC_CMF="$CMF_V50_ROOT/src_main/MAIN_cmf" # Existing NetCDF-enabled model executable.
DIMINFO="$MAPDIR/diminfo_repo-mek_1deg.nml"
INPMAT="$MAPDIR/inpmat_repo-mek_1deg.nc"
# ----------------------------------------------------------------------
# User settings end here. The remaining settings match Tutorial 02 Default.
# ----------------------------------------------------------------------

cmf_check_init "Upstream Inflow Tutorial CTRL simulation"

mkdir -p "$RUNDIR"
if [ ! -x "$EXEC_CMF" ]; then
    printf '[ERROR] NetCDF-enabled model executable not found: %s\n' "$EXEC_CMF" >&2
    exit 1
fi
for YEAR in "$SPINUP_YEAR" "$TARGET_YEAR"; do
    if [ ! -f "$RUNOFF_DIR/runoff${YEAR}.nc" ]; then
        printf '[ERROR] Missing annual runoff file: %s\n' "$RUNOFF_DIR/runoff${YEAR}.nc" >&2
        exit 1
    fi
done

# Remove only files owned by this two-year CTRL workflow, so reruns regenerate them.
rm -f "$RUNDIR/o_outflw${TARGET_YEAR}.nc" \
      "$RUNDIR/restart$(printf '%04d010100' "$TARGET_YEAR").nc" \
      "$RUNDIR/restart$(printf '%04d010100' "$((TARGET_YEAR + 1))").nc" \
      "$RUNDIR/input_cmf.nam" "$RUNDIR/input_cmf_${SPINUP_YEAR}.nam" \
      "$RUNDIR/input_cmf_${TARGET_YEAR}.nam" "$RUNDIR/console_${SPINUP_YEAR}.log" \
      "$RUNDIR/console_${TARGET_YEAR}.log" "$RUNDIR/log_CaMa_${SPINUP_YEAR}.txt" \
      "$RUNDIR/log_CaMa_${TARGET_YEAR}.txt" "$RUNDIR/run_time_${SPINUP_YEAR}.log" \
      "$RUNDIR/run_time_${TARGET_YEAR}.log" "$RUNDIR/MAIN_cmf" "$RUNDIR/mapdata.nml"
cp "$EXEC_CMF" "$RUNDIR/MAIN_cmf"

YEAR=$SPINUP_YEAR
while [ "$YEAR" -le "$TARGET_YEAR" ]; do
    NEXT_YEAR=$((YEAR + 1))
    if [ "$YEAR" -eq "$SPINUP_YEAR" ]; then
        LRESTART=".FALSE."
        CRESTSTO="NONE"
        CVARSOUT=""
        IFRQ_OUT=24
    else
        PREVIOUS_RESTART="$RUNDIR/restart$(printf '%04d010100' "$YEAR").nc"
        if [ ! -f "$PREVIOUS_RESTART" ]; then
            printf '[ERROR] Missing spin-up Restart: %s\n' "$PREVIOUS_RESTART" >&2
            exit 1
        fi
        LRESTART=".TRUE."
        CRESTSTO="$PREVIOUS_RESTART"
        CVARSOUT="outflw"
        IFRQ_OUT=1
    fi
    RUNOFF_FILE="$RUNOFF_DIR/runoff${YEAR}.nc"

    cmf_check_step "$((YEAR - SPINUP_YEAR + 1))" 2 "Run CTRL segment for ${YEAR}"

    cat > "$RUNDIR/input_cmf.nam" <<EOF
&NRUNVER
LKINE = .FALSE.
LFPLAIN = .TRUE.
LPTHOUT = .TRUE.
LDAMOUT = .FALSE.
LFLDOUT = .TRUE.
LSLPMIX = .FALSE.
LADPSTP = .TRUE.
LRESTART = $LRESTART
LLEAPYR = .TRUE.
/
&NDIMTIME
CDIMINFO = "$DIMINFO"
DT = $DT
IFRQ_INP = 24
/
&NPARAM
PMANRIV = 0.03D0
PMANFLD = 0.10D0
PDSTMTH = 10000.D0
PCADP = 0.7D0
/
&NSIMTIME
SYEAR = $YEAR
SMON = 1
SDAY = 1
SHOUR = 0
EYEAR = $NEXT_YEAR
EMON = 1
EDAY = 1
EHOUR = 0
/
&NMAP
LMAPCDF = .FALSE.
CNEXTXY = "$MAPDIR/nextxy_noedge.nc"
CGRAREA = "$MAPDIR/ctmare.nc"
CELEVTN = "$MAPDIR/elevtn.nc"
CNXTDST = "$MAPDIR/nxtdst.nc"
CRIVLEN = "$MAPDIR/rivlen.nc"
CFLDHGT = "$MAPDIR/fldhgt.nc"
CRIVWTH = "$MAPDIR/rivwth_merit.nc"
CRIVHGT = "$MAPDIR/rivhgt.nc"
CRIVMAN = "$MAPDIR/rivman.nc"
CPTHOUT = "$MAPDIR/bifprm.nc"
/
&NRESTART
CRESTSTO = "$CRESTSTO"
CRESTDIR = "./"
CVNREST = "restart"
LRESTCDF = .TRUE.
IFRQ_RST = 0
/
&NFORCE
LINPCDF = .TRUE.
CROFFREQ = "YEAR"
LINTERP = .TRUE.
LITRPCDF = .TRUE.
CINPMAT = "$INPMAT"
DROFUNIT = 86400000
CVNTIME = "time"
CVNROF = "runoff"
CROFDIR = "$RUNOFF_DIR"
CROFPRE = "runoff"
CROFSUF = ".nc"
/
&NOUTPUT
CMF_BASE = "$CMF_V50_ROOT"
COUTVAR_TABLE = ""
COUTDIR = "./"
CVARSOUT = "$CVARSOUT"
COUTTAG = "$YEAR"
LOUTVEC = .FALSE.
LOUTCDF = .TRUE.
IFRQ_OUT = $IFRQ_OUT
/
EOF
    cp "$RUNDIR/input_cmf.nam" "$RUNDIR/input_cmf_${YEAR}.nam"
    if (cd "$RUNDIR" && OMP_NUM_THREADS="$OMP_NUM_THREADS" ./MAIN_cmf > "console_${YEAR}.log" 2>&1); then
        cp "$RUNDIR/log_CaMa.txt" "$RUNDIR/log_CaMa_${YEAR}.txt"
    else
        STATUS=$?
        printf '[ERROR] CTRL year %s failed; see %s/console_%s.log\n' "$YEAR" "$RUNDIR" "$YEAR" >&2
        exit "$STATUS"
    fi
    YEAR=$NEXT_YEAR
done

cmf_check_success
printf 'CTRL spin-up: %s; hourly target output: %s/o_outflw%s.nc\n' \
    "$SPINUP_YEAR" "$RUNDIR" "$TARGET_YEAR"
