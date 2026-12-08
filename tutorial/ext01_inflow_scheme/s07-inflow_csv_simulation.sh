#!/bin/sh
set -eu

: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"

# Run the INFLOW-CSV reference experiment to show replacement upstream supply through the standard CSV dataset.
# Inputs are the Mekong Base Map, its Tutorial-local routing overlay, annual
# repo-mek_1deg runoff, and (when enabled) the SEQ daily inflow dataset.
# The experiment cold-starts 2000, then uses only its own final Restart for
# 2001. Daily outflw, rivdph snapshots, pthflw means, Restarts and logs are
# written to this experiment's Git-ignored output directory.

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)

# ----------------------------------------------------------------------
# User settings
# ----------------------------------------------------------------------
OMP_NUM_THREADS=4
DT=600
SPINUP_YEAR=2000
TARGET_YEAR=2001
MAPDIR="$CMF_V50_ROOT/map/mekong_15min"
ROUTING_MAP="$SCRIPT_DIR/map/vientiane_ubon/nextxy_inflow.nc"
RUNOFF_DIR="$CMF_V50_ROOT/inp/repo-mek_1deg"
RUNDIR="$SCRIPT_DIR/out/INFLOW-CSV"
EXEC_CMF="$CMF_V50_ROOT/src_main/MAIN_cmf"
DIMINFO="$MAPDIR/diminfo_repo-mek_1deg.nml"
INPMAT="$MAPDIR/inpmat_repo-mek_1deg.nc"
INFLOW_DIR="$SCRIPT_DIR/inflow/vientiane_ubon"
# ----------------------------------------------------------------------
# User settings end here. Model settings match s03-ctrl_simulation.sh except
# for this experiment's routing Map and the Upstream Inflow Scheme.
# ----------------------------------------------------------------------

cmf_check_init "Upstream Inflow Tutorial INFLOW-CSV simulation"

mkdir -p "$RUNDIR"
# Replace only outputs owned by this experiment so no hourly or stale products
# are mixed with the current daily run.
rm -f "$RUNDIR"/o_outflw*.nc "$RUNDIR"/o_rivdph*.nc "$RUNDIR"/o_pthflw*.nc \
      "$RUNDIR"/restart*.nc "$RUNDIR"/input_cmf*.nam \
      "$RUNDIR"/console_*.log "$RUNDIR"/log_CaMa*.txt \
      "$RUNDIR"/run_time_*.log "$RUNDIR"/MAIN_cmf \
      "$RUNDIR"/mapdata.nml "$RUNDIR"/mapdata.txt
cp "$EXEC_CMF" "$RUNDIR/MAIN_cmf"

YEAR=$SPINUP_YEAR
while [ "$YEAR" -le "$TARGET_YEAR" ]; do
    NEXT_YEAR=$((YEAR + 1))
    if [ "$YEAR" -eq "$SPINUP_YEAR" ]; then
        LRESTART=".FALSE."
        CRESTSTO="NONE"
    else
        PREVIOUS_RESTART="$RUNDIR/restart$(printf '%04d010100' "$YEAR").nc"
        LRESTART=".TRUE."
        CRESTSTO="$PREVIOUS_RESTART"
    fi
    cmf_check_step "$((YEAR - SPINUP_YEAR + 1))" 2 "Run INFLOW-CSV segment for $YEAR"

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
LUPSINF = .TRUE.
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
CNEXTXY = "$ROUTING_MAP"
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
CVARSOUT = "outflw,rivdph,pthflw"
COUTTAG = "$YEAR"
LOUTVEC = .FALSE.
LOUTCDF = .TRUE.
IFRQ_OUT = 24
/
&NUPSINF
CINFFMT = "CSV"
CINFREQ = "SEQ"
IFRQ_INF = 24
CINFDIR = "$INFLOW_DIR"
CINFPOINT = "$INFLOW_DIR/inflow_points.csv"
CINFPRE = "inflow"
CINFSUF = ".csv"
/
EOF
    cp "$RUNDIR/input_cmf.nam" "$RUNDIR/input_cmf_${YEAR}.nam"
    (cd "$RUNDIR" && OMP_NUM_THREADS="$OMP_NUM_THREADS" ./MAIN_cmf > "console_${YEAR}.log" 2>&1)
    cp "$RUNDIR/log_CaMa.txt" "$RUNDIR/log_CaMa_${YEAR}.txt"
    YEAR=$NEXT_YEAR
done

cmf_check_success
printf 'INFLOW-CSV daily outputs saved under %s\n' "$RUNDIR"
