#!/usr/bin/env bash
# Run the Tutorial01 40-day Mekong case with the existing basin-based MPI
# runtime. This experiment isolates its Namelist, logs, NetCDF outputs, and
# Restart under out/mpi2-omp1; only the river network and MPI region map differ
# from Tutorial01 (nextxy.nc and the Tutorial-owned mpireg-2.nc).
set -eu

: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"
. "$CMF_V50_ROOT/tools/cmf_mpi_launcher.sh"

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
MPI_NPROCS=2
OMP_NUM_THREADS=1
MAPDIR="$CMF_V50_ROOT/map/mekong_15min"
NEXTXY="$MAPDIR/nextxy.nc"
REGION_MAP="$SCRIPT_DIR/map_work/mpireg-${MPI_NPROCS}.nc"
RUNDIR="$SCRIPT_DIR/out/mpi2-omp1"
EXEC_CMF="$CMF_V50_ROOT/src_main/mpi/MAIN_cmf_mpi"
ROFFTAG="repo-mek_1deg_bin"
INPMAT_TAG="repo-mek_1deg"
RUNOFF_DIR="$CMF_V50_ROOT/inp/$ROFFTAG/runoff"
DIMINFO="$MAPDIR/diminfo_${INPMAT_TAG}.nml"
INPMAT="$MAPDIR/inpmat_${INPMAT_TAG}.nc"

START_YEAR=2000
START_MONTH=1
START_DAY=1
START_HOUR=0
END_YEAR=2000
END_MONTH=2
END_DAY=10
END_HOUR=0
DT=3600
OMP_NUM_THREADS=1
LADPSTP=".TRUE."
LPTHOUT=".TRUE."
LDAMOUT=".FALSE."
LRESTART=".FALSE."
LLEAPYR=".TRUE."
IFRQ_INP=24
DROFUNIT=86400000
LINPCDF=".FALSE."
CROFFREQ="MON"
LINTERP=".TRUE."
LITRPCDF=".TRUE."
CROFPRE="Roff____"
CROFSUF=".one"
CVARSOUT="outflw,storge,sfcelv,flddph,fldfrc"
IFRQ_OUT=24
LOUTCDF=".TRUE."
LRESTCDF=".TRUE."
CVNREST="restart"
IFRQ_RST=0

TOTAL_STEPS=2
cmf_check_init "Run ext02 Mekong MPI2-OMP1 (40 days)"

cmf_check_step 1 "$TOTAL_STEPS" "Prepare isolated MPI2-OMP1 run directory"
mkdir -p "$RUNDIR"
rm -f "$RUNDIR/MAIN_cmf_mpi" "$RUNDIR/input_cmf.nam" \
    "$RUNDIR/log_CaMa.txt"* "$RUNDIR/mapdata.txt" "$RUNDIR/mapdata.nml" \
    "$RUNDIR/run.stdout.log" "$RUNDIR/run_time.log" \
    "$RUNDIR/outflw"* "$RUNDIR/storge"* "$RUNDIR/sfcelv"* \
    "$RUNDIR/flddph"* "$RUNDIR/fldfrc"* "$RUNDIR/o_outflw"* \
    "$RUNDIR/o_storge"* "$RUNDIR/o_sfcelv"* "$RUNDIR/o_flddph"* \
    "$RUNDIR/o_fldfrc"* "$RUNDIR/$CVNREST"*
cp "$EXEC_CMF" "$RUNDIR/MAIN_cmf_mpi"
cd "$RUNDIR"

cmf_check_step 2 "$TOTAL_STEPS" "Configure and launch two MPI ranks with one OpenMP thread each"
cat > input_cmf.nam <<EOF_NAM
&NRUNVER
LADPSTP  = ${LADPSTP}
LPTHOUT  = ${LPTHOUT}
LDAMOUT  = ${LDAMOUT}
LRESTART = ${LRESTART}
LLEAPYR  = ${LLEAPYR}
/
&NDIMTIME
CDIMINFO = "${DIMINFO}"
DT       = ${DT}
IFRQ_INP = ${IFRQ_INP}
/
&NPARAM
PMANRIV  = 0.03D0
PMANFLD  = 0.10D0
PDSTMTH  = 10000.D0
PCADP    = 0.7D0
/
&NSIMTIME
SYEAR = ${START_YEAR}
SMON  = ${START_MONTH}
SDAY  = ${START_DAY}
SHOUR = ${START_HOUR}
EYEAR = ${END_YEAR}
EMON  = ${END_MONTH}
EDAY  = ${END_DAY}
EHOUR = ${END_HOUR}
/
&NMAP
LMAPCDF = .FALSE.
CNEXTXY = "${NEXTXY}"
CGRAREA = "${MAPDIR}/ctmare.nc"
CELEVTN = "${MAPDIR}/elevtn.nc"
CNXTDST = "${MAPDIR}/nxtdst.nc"
CRIVLEN = "${MAPDIR}/rivlen.nc"
CFLDHGT = "${MAPDIR}/fldhgt.nc"
CRIVWTH = "${MAPDIR}/rivwth_merit.nc"
CRIVHGT = "${MAPDIR}/rivhgt.nc"
CRIVMAN = "${MAPDIR}/rivman.nc"
CPTHOUT = "${MAPDIR}/bifprm.csv"
CMPIREG = "${REGION_MAP}"
/
&NRESTART
CRESTDIR = "./"
CVNREST  = "${CVNREST}"
LRESTCDF = ${LRESTCDF}
IFRQ_RST = ${IFRQ_RST}
/
&NFORCE
LINPCDF  = ${LINPCDF}
CROFFREQ = "${CROFFREQ}"
LINTERP  = ${LINTERP}
LITRPCDF = ${LITRPCDF}
CINPMAT  = "${INPMAT}"
DROFUNIT = ${DROFUNIT}
CROFDIR  = "${RUNOFF_DIR}"
CROFPRE  = "${CROFPRE}"
CROFSUF  = "${CROFSUF}"
/
&NOUTPUT
CMF_BASE = "${CMF_V50_ROOT}"
COUTVAR_TABLE = ""
COUTDIR  = "./"
CVARSOUT = "${CVARSOUT}"
COUTTAG  = "${START_YEAR}"
LOUTVEC  = .FALSE.
LOUTCDF  = ${LOUTCDF}
IFRQ_OUT = ${IFRQ_OUT}
/
EOF_NAM

START_TIME=$(date +%s)
if cmf_launch "$MPI_NPROCS" "$OMP_NUM_THREADS" \
    ./MAIN_cmf_mpi > run.stdout.log 2>&1; then
    RUN_STATUS=0
else
    RUN_STATUS=$?
fi
ELAPSED_SECONDS=$(($(date +%s) - START_TIME))
printf 'Elapsed seconds: %s\nExit status: %s\n' "$ELAPSED_SECONDS" "$RUN_STATUS" > run_time.log
[ "$RUN_STATUS" -eq 0 ] || exit "$RUN_STATUS"

PROCESS=1
while [ "$PROCESS" -le "$MPI_NPROCS" ]; do
    PROCESS_LOG="$RUNDIR/log_CaMa.txt-$PROCESS"
    grep -Eq "REGIONALL=[[:space:]]*$MPI_NPROCS" "$PROCESS_LOG"
    grep -Eq 'NSEQMAX=[[:space:]]*[1-9][0-9]*' "$PROCESS_LOG"
    PROCESS=$((PROCESS + 1))
done

cmf_check_success
printf 'Run directory: %s\n' "$RUNDIR"
printf 'MPI executable: %s\n' "$EXEC_CMF"
printf 'Launcher configuration: %s\n' "$CMF_MPI_LAUNCHER_CONFIG"
printf 'MPI ranks: %s; OpenMP threads per rank: %s\n' "$MPI_NPROCS" "$OMP_NUM_THREADS"
