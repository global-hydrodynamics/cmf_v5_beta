#!/bin/sh
set -eu

: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# Run a control simulation on the Mekong Base Map to create the discharge
# dataset used by later inflow activities. Use the complete `nextxy.nc` network
# so CTRL, MASK, and INFLOW experiments share the same river connectivity except
# where the inflow preprocessing intentionally changes it. The 2000 segment is
# spin-up and its daily `outflw` is retained for the matching inflow dataset;
# its final Restart initializes the 2001 target segment, whose daily `outflw`
# is also retained. Upstream inflow remains disabled. Inputs are the existing
# NetCDF model executable, Base Map, annual `repo-mek_1deg` runoff, and input
# matrix. Outputs and logs belong only to this Tutorial's ignored `out/CTRL/`.

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
OMP_NUM_THREADS=4                    # OpenMP threads for the serial-domain sample.
DT=600                                # Base model timestep [s], matching Tutorial 02.
SPINUP_YEAR=2000                      # Initialization year; daily outflw is retained for inflow preparation.
TARGET_YEAR=2001                      # Full year exported as daily mean discharge.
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
# This dedicated run directory is owned by this workflow; clear its outputs so
# the spin-up Restart is always regenerated with the currently selected Map.
rm -f "$RUNDIR"/o_outflw*.nc "$RUNDIR"/o_rivdph*.nc "$RUNDIR"/o_pthflw*.nc \
      "$RUNDIR"/restart*.nc \
      "$RUNDIR"/input_cmf*.nam "$RUNDIR"/console_*.log \
      "$RUNDIR"/log_CaMa*.txt "$RUNDIR"/run_time_*.log \
      "$RUNDIR"/MAIN_cmf "$RUNDIR"/mapdata.nml "$RUNDIR"/mapdata.txt
cp "$EXEC_CMF" "$RUNDIR/MAIN_cmf"

YEAR=$SPINUP_YEAR
while [ "$YEAR" -le "$TARGET_YEAR" ]; do
    NEXT_YEAR=$((YEAR + 1))
    if [ "$YEAR" -eq "$SPINUP_YEAR" ]; then
        LRESTART=".FALSE."
        CRESTSTO="NONE"
        CVARSOUT="outflw,rivdph,pthflw"
        IFRQ_OUT=24
    else
        PREVIOUS_RESTART="$RUNDIR/restart$(printf '%04d010100' "$YEAR").nc"
        LRESTART=".TRUE."
        CRESTSTO="$PREVIOUS_RESTART"
        CVARSOUT="outflw,rivdph,pthflw"
        IFRQ_OUT=24
    fi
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
LUPSINF = .FALSE.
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
CNEXTXY = "$MAPDIR/nextxy.nc"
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
    (cd "$RUNDIR" && OMP_NUM_THREADS="$OMP_NUM_THREADS" ./MAIN_cmf > "console_${YEAR}.log" 2>&1)
    cp "$RUNDIR/log_CaMa.txt" "$RUNDIR/log_CaMa_${YEAR}.txt"
    YEAR=$NEXT_YEAR
done

cmf_check_success
printf 'CTRL daily outputs retained: %s/o_outflw%s.nc and %s/o_outflw%s.nc\n' \
    "$RUNDIR" "$SPINUP_YEAR" "$RUNDIR" "$TARGET_YEAR"
