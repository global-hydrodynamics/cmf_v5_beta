#!/usr/bin/env bash
# Run the ext02 366-day Mekong parallel-execution comparison: MPI4-OMP1.
# Prerequisites: configure CMF_V50_ROOT; use the prebuilt executable, map,
# runoff/input matrix, and (for MPI) Tutorial-local region map and Launcher.
# Run from any directory. The Namelist, logs, outputs, and end Restart are kept
# in this experiment's isolated out/ directory. The only intended difference
# among the four experiment scripts is the parallel layout and matching map.
set -eu

: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"
. "$CMF_V50_ROOT/tools/cmf_mpi_launcher.sh"

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
MAPDIR="$CMF_V50_ROOT/map/mekong_15min"

# -------------------------- User settings ------------------------------
# Keep total workers at four for the three parallel runs; OMP threads are per
# process. For MPI, rank count must match the selected region map.
EXPERIMENT_NAME="MPI4-OMP1"
MPI_NPROCS=4              # Four ranks must match the four regions in the map.
OMP_NUM_THREADS=1          # OpenMP threads per process (four total workers).
REGION_MAP="$SCRIPT_DIR/map_work/mpireg-4.nc"

# Common scientific experiment conditions (end time is exclusive: 366 days, leap year 2000).
START_YEAR=2000
START_MONTH=1
START_DAY=1
START_HOUR=0
END_YEAR=2001
END_MONTH=1
END_DAY=1
END_HOUR=0
DT=3600                              # Base timestep [s]; adaptive stepping may shorten it.
LADPSTP=".TRUE."                    # Adaptive timestep.
LPTHOUT=".TRUE."                    # Route the configured bifurcation pathways.

# Use the same 1-degree Mekong daily runoff series in its full-year NetCDF form.
# The short Binary fixture contains only Jan-Feb; the annual NetCDF supplies all 366 days.
# Keep the standard Mekong network and its paired 1-degree runoff input matrix.
NEXTXY="$MAPDIR/nextxy.nc"
ROFFTAG="repo-mek_1deg"
INPMAT_TAG="repo-mek_1deg"
RUNOFF_DIR="$CMF_V50_ROOT/inp/$ROFFTAG"
DIMINFO="$MAPDIR/diminfo_${INPMAT_TAG}.nml"
INPMAT="$MAPDIR/inpmat_${INPMAT_TAG}.nc"
IFRQ_INP=24                          # Daily forcing update interval [hours].
LINPCDF=".TRUE."                    # Annual NetCDF runoff files.
CROFFREQ="YEAR"                     # One file with daily records per calendar year.
LINTERP=".TRUE."                    # Apply the map/runoff input matrix.
LITRPCDF=".TRUE."                   # Read that matrix from NetCDF.
DROFUNIT=86400000                    # Convert runoff from mm/day to m/s.
CROFPRE="runoff"
CROFSUF=".nc"
CVNTIME="time"
CVNROF="runoff"

# Keep daily discharge output and an end-of-run NetCDF Restart for every run.
CVARSOUT="outflw"
IFRQ_OUT=24                          # Daily output interval [hours].
LOUTCDF=".TRUE."
LRESTCDF=".TRUE."
CVNREST="restart"
IFRQ_RST=0                           # Write Restart at the end of the run only.
# ------------------------ End user settings ----------------------------

RUNDIR="$SCRIPT_DIR/out/mpi4-omp1"
EXEC_CMF="$CMF_V50_ROOT/src_main/mpi/MAIN_cmf_mpi"
PROCESS_COUNT=3

cmf_check_init "Run ext02 Mekong MPI4-OMP1 (full leap year)"

cmf_check_step 1 "$PROCESS_COUNT" "Prepare isolated MPI4-OMP1 run directory"
mkdir -p "$RUNDIR"
rm -f "$RUNDIR/MAIN_cmf_mpi" "$RUNDIR/input_cmf.nam" \
    "$RUNDIR/log_CaMa.txt"* "$RUNDIR/mapdata.txt" "$RUNDIR/mapdata.nml" \
    "$RUNDIR/run.stdout.log" "$RUNDIR/run_time.log" "$RUNDIR/run_time.raw" \
    "$RUNDIR/outflw"* "$RUNDIR/o_outflw"* "$RUNDIR/restart"*
cp "$EXEC_CMF" "$RUNDIR/MAIN_cmf_mpi"
cd "$RUNDIR"

cmf_check_step 2 "$PROCESS_COUNT" "Write the common scientific Namelist"
cat > input_cmf.nam <<EOF_NAM
&NRUNVER
LADPSTP = ${LADPSTP}          ! Adaptive stepping; DT below is its base step.
LPTHOUT = ${LPTHOUT}          ! Enable the configured bifurcation pathways.
! LDAMOUT, LRESTART, LLEAPYR retain source defaults: FALSE, FALSE, TRUE.
/
&NDIMTIME
CDIMINFO = "${DIMINFO}"      ! Mekong map and paired runoff-grid dimensions.
DT       = ${DT}              ! Base time step [s].
IFRQ_INP = ${IFRQ_INP}        ! Runoff update interval [hours].
/
&NPARAM
PMANRIV = 0.03D0              ! River Manning roughness [s m-1/3].
PMANFLD = 0.10D0              ! Floodplain Manning roughness [s m-1/3].
PDSTMTH = 10000.D0            ! Downstream distance at river mouth [m].
PCADP   = 0.7D0               ! CFL coefficient for adaptive stepping [-].
/
&NSIMTIME
SYEAR = ${START_YEAR}         ! Inclusive simulation start.
SMON  = ${START_MONTH}
SDAY  = ${START_DAY}
SHOUR = ${START_HOUR}
EYEAR = ${END_YEAR}           ! Exclusive simulation end.
EMON  = ${END_MONTH}
EDAY  = ${END_DAY}
EHOUR = ${END_HOUR}
/
&NMAP
LMAPCDF = .FALSE.             ! Read individual NetCDF map variables.
CNEXTXY = "${NEXTXY}"        ! Standard river-network connectivity.
CGRAREA = "${MAPDIR}/ctmare.nc"       ! Unit catchment area [m2].
CELEVTN = "${MAPDIR}/elevtn.nc"       ! River-bank elevation [m].
CNXTDST = "${MAPDIR}/nxtdst.nc"       ! Distance to downstream outlet [m].
CRIVLEN = "${MAPDIR}/rivlen.nc"       ! River channel length [m].
CFLDHGT = "${MAPDIR}/fldhgt.nc"       ! Floodplain elevation profile [m].
CRIVWTH = "${MAPDIR}/rivwth_merit.nc" ! MERIT-derived river width [m].
CRIVHGT = "${MAPDIR}/rivhgt.nc"       ! River channel depth [m].
CRIVMAN = "${MAPDIR}/rivman.nc"       ! River Manning roughness.
CPTHOUT = "${MAPDIR}/bifprm.csv"      ! Bifurcation-channel parameters.
CMPIREG  = "${REGION_MAP}" ! 4 MPI ranks require the 4-region map.
/
&NRESTART
CRESTDIR = "./"              ! Save Restart in this isolated run directory.
CVNREST  = "${CVNREST}"      ! Restart filename prefix.
LRESTCDF = ${LRESTCDF}        ! Write NetCDF Restart.
IFRQ_RST = ${IFRQ_RST}        ! End-of-run only (0).
/
&NFORCE
LINPCDF  = ${LINPCDF}         ! Read annual NetCDF runoff.
CROFFREQ = "${CROFFREQ}"    ! One NetCDF file per calendar year.
LINTERP  = ${LINTERP}         ! Map runoff through the input matrix.
LITRPCDF = ${LITRPCDF}        ! The input matrix is NetCDF.
CINPMAT  = "${INPMAT}"       ! Matrix for this map/runoff-grid pair.
DROFUNIT = ${DROFUNIT}        ! Convert runoff from mm/day to m/s.
CROFDIR  = "${RUNOFF_DIR}"   ! Directory containing runoff files.
CROFPRE  = "${CROFPRE}"      ! Annual runoff filename prefix.
CROFSUF  = "${CROFSUF}"      ! NetCDF runoff filename suffix.
CVNTIME  = "${CVNTIME}"     ! CF time coordinate.
CVNROF   = "${CVNROF}"      ! Daily runoff variable.
/
&NOUTPUT
CMF_BASE = "${CMF_V50_ROOT}" ! Repository root for output-variable metadata.
COUTDIR  = "./"             ! Write beside this Namelist in RUNDIR.
CVARSOUT = "${CVARSOUT}"    ! Discharge only, for parallel comparison.
COUTTAG  = "${START_YEAR}"  ! Tag outputs with the simulation start year.
LOUTCDF  = ${LOUTCDF}        ! NetCDF output format.
IFRQ_OUT = ${IFRQ_OUT}       ! Daily output interval [hours].
/
EOF_NAM

cmf_check_step 3 "$PROCESS_COUNT" "Run MPI4-OMP1 and record wall-clock time"
TIMEFORMAT='%3R'
START_TIME=$(date '+%Y-%m-%dT%H:%M:%S%z')
if { time cmf_launch "$MPI_NPROCS" "$OMP_NUM_THREADS" ./MAIN_cmf_mpi > run.stdout.log 2>&1; } 2> run_time.raw; then
    RUN_STATUS=0
else
    RUN_STATUS=$?
fi
END_TIME=$(date '+%Y-%m-%dT%H:%M:%S%z')
ELAPSED_SECONDS=$(cat run_time.raw)
rm -f run_time.raw
cat > run_time.log <<EOF_TIME
Experiment=$EXPERIMENT_NAME
MPIRanks=$MPI_NPROCS
OpenMPThreadsPerProcess=$OMP_NUM_THREADS
StartTime=$START_TIME
EndTime=$END_TIME
ElapsedSeconds=$ELAPSED_SECONDS
ExitStatus=$RUN_STATUS
EOF_TIME
if [ "$RUN_STATUS" -ne 0 ]; then
    printf '[ERROR] MPI4-OMP1 failed with exit status %s; see run.stdout.log and run_time.log.\n' "$RUN_STATUS" >&2
    exit "$RUN_STATUS"
fi

cmf_check_success
printf 'Run directory: %s\n' "$RUNDIR"
printf 'Executable: %s\n' "$EXEC_CMF"
printf 'MPI ranks: %s; OpenMP threads per process: %s\n' "$MPI_NPROCS" "$OMP_NUM_THREADS"
