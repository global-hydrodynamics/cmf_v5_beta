#!/usr/bin/env bash
# Run the 40-day Mekong case with two MPI ranks and one OpenMP thread per rank.
# It uses Tutorial01's standard nextxy.nc network and the Tutorial-owned
# two-region map; outputs are isolated under out/mpi2-omp1/.
#
# Prerequisites: configure CMF_V50_ROOT, build src_main/mpi/MAIN_cmf_mpi, and
# run s01-mpi_map_setup.sh. Save a tested machine-local config/Launcher with
# s01-setup_fortran.sh. Run this script from any working directory.
set -eu

: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
. "$CMF_V50_ROOT/tools/cmf_shell_functions.sh"
. "$CMF_V50_ROOT/tools/cmf_mpi_launcher.sh"

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
MAPDIR="$CMF_V50_ROOT/map/mekong_15min"

# -------------------------- User settings ------------------------------
# Parallel layout: MPI_NPROCS must equal the region count in REGION_MAP.
# OMP_NUM_THREADS applies independently to each MPI rank.
MPI_NPROCS=2
OMP_NUM_THREADS=1
REGION_MAP="$SCRIPT_DIR/map_work/mpireg-${MPI_NPROCS}.nc"

# Simulation period. End time is exclusive; this is a 40-day run.
START_YEAR=2000
START_MONTH=1
START_DAY=1
START_HOUR=0
END_YEAR=2000
END_MONTH=2
END_DAY=10
END_HOUR=0

# Model time stepping and routing options.
DT=3600                       # Base timestep [s]; adaptive stepping may shorten it.
LADPSTP=".TRUE."             # Use adaptive time stepping.
LPTHOUT=".TRUE."             # Route flow through configured bifurcation paths.

# Map connectivity and forcing. Keep this map/input-matrix pair together.
NEXTXY="$MAPDIR/nextxy.nc"
ROFFTAG="repo-mek_1deg_bin"
INPMAT_TAG="repo-mek_1deg"
RUNOFF_DIR="$CMF_V50_ROOT/inp/$ROFFTAG/runoff"
DIMINFO="$MAPDIR/diminfo_${INPMAT_TAG}.nml"
INPMAT="$MAPDIR/inpmat_${INPMAT_TAG}.nc"
IFRQ_INP=24                   # Daily runoff update interval [hours].
LINPCDF=".FALSE."            # Use monthly Binary runoff files.
CROFFREQ="MON"               # Group daily records by calendar month.
LINTERP=".TRUE."             # Map runoff using the configured input matrix.
LITRPCDF=".TRUE."            # Read the input matrix from NetCDF.
DROFUNIT=86400000             # Convert runoff from mm/day to m/s.
CROFPRE="Roff____"
CROFSUF=".one"

# Output only discharge for parallel comparison; keep daily NetCDF and Restart.
CVARSOUT="outflw"
IFRQ_OUT=24                   # Daily output interval [hours].
LOUTCDF=".TRUE."             # Write daily output as NetCDF.
LRESTCDF=".TRUE."            # Write the end-of-run Restart as NetCDF.
CVNREST="restart"
IFRQ_RST=0                    # Write Restart at the end of the run only.

RUNDIR="$SCRIPT_DIR/out/mpi2-omp1"
EXEC_CMF="$CMF_V50_ROOT/src_main/mpi/MAIN_cmf_mpi"
# ----------------------------------------------------------------------
# User settings end here. Paths, Namelist generation, and execution follow.
# ----------------------------------------------------------------------

TOTAL_STEPS=2

cmf_check_init "Run ext02 Mekong MPI2-OMP1 (40 days)"

cmf_check_step 1 "$TOTAL_STEPS" "Prepare isolated MPI2-OMP1 run directory"
mkdir -p "$RUNDIR"
rm -f "$RUNDIR/MAIN_cmf_mpi" "$RUNDIR/input_cmf.nam" \
    "$RUNDIR/log_CaMa.txt"* "$RUNDIR/mapdata.txt" "$RUNDIR/mapdata.nml" \
    "$RUNDIR/run.stdout.log" "$RUNDIR/run_time.log" \
    "$RUNDIR/outflw"* "$RUNDIR/o_outflw"* \
    "$RUNDIR/storge"* "$RUNDIR/sfcelv"* "$RUNDIR/flddph"* "$RUNDIR/fldfrc"* \
    "$RUNDIR/o_storge"* "$RUNDIR/o_sfcelv"* "$RUNDIR/o_flddph"* \
    "$RUNDIR/o_fldfrc"* "$RUNDIR/$CVNREST"*
cp "$EXEC_CMF" "$RUNDIR/MAIN_cmf_mpi"
cd "$RUNDIR"

cmf_check_step 2 "$TOTAL_STEPS" "Configure and launch two MPI ranks with one OpenMP thread each"
cat > input_cmf.nam <<EOF_NAM
&NRUNVER
LADPSTP = ${LADPSTP}          ! Adaptive stepping; DT below is its base step.
LPTHOUT = ${LPTHOUT}          ! Enable the configured bifurcation pathways.
! LDAMOUT, LRESTART, LLEAPYR use source defaults: FALSE, FALSE, TRUE.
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
CMPIREG = "${REGION_MAP}"    ! Region count must match MPI_NPROCS.
/
&NRESTART
CRESTDIR = "./"              ! Save Restart in this isolated run directory.
CVNREST  = "${CVNREST}"      ! Restart filename prefix.
LRESTCDF = ${LRESTCDF}        ! Write NetCDF Restart.
IFRQ_RST = ${IFRQ_RST}        ! End-of-run only (0).
/
&NFORCE
LINPCDF  = ${LINPCDF}         ! Read monthly Binary runoff.
CROFFREQ = "${CROFFREQ}"    ! Daily records grouped by calendar month.
LINTERP  = ${LINTERP}         ! Map runoff through the input matrix.
LITRPCDF = ${LITRPCDF}        ! The input matrix is NetCDF.
CINPMAT  = "${INPMAT}"       ! Matrix for this map/runoff grid pair.
DROFUNIT = ${DROFUNIT}        ! Convert runoff from mm/day to m/s.
CROFDIR  = "${RUNOFF_DIR}"   ! Directory containing runoff files.
CROFPRE  = "${CROFPRE}"      ! Prefix before YYYYMM.
CROFSUF  = "${CROFSUF}"      ! Binary runoff filename suffix.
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
