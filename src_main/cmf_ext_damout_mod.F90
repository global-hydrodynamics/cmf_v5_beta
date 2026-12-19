MODULE CMF_EXT_DAMOUT_MOD
!==========================================================
!* PURPOSE: Represent reservoir operation as an optional extension to CaMa-Flood.
! The module applies the Yamazaki–Funato or Hanazaki et al. (2022) release rule.
! Standard river and floodplain hydrodynamics remain the physical water state;
! reservoir storage is an operation ledger coupled through controlled cell outflow.
! The workflow reads parameters, maps active reservoirs, estimates operation
! inflow, calculates release, updates the ledger from physical flow, and writes
! optional diagnostics.
!
!* SOURCE ATTRIBUTION: R. Hanazaki & D. Yamazaki (U-Tokyo), February 2020.
! The upstream kinematic-wave treatment retains its existing citation to
! Shin et al. (2019, Water Resources Research).
!
! (C) R. Hanazaki & D.Yamazaki (U-Tokyo)  Feb 2020
!
! Licensed under the Apache License, Version 2.0 (the "License");
!   You may not use this file except in compliance with the License.
!   You may obtain a copy of the License at: http://www.apache.org/licenses/LICENSE-2.0
!
! Unless required by applicable law or agreed to in writing, software distributed under the License is
!  distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
! See the License for the specific language governing permissions and limitations under the License.
!==========================================================
USE PARKIND1,                ONLY: JPIM, JPRB, JPRM, JPRD
USE CMF_UTILS_MOD,           ONLY: INQUIRE_FID
USE YOS_CMF_INPUT,           ONLY: LOGNAM, IMIS, LDAMOUT, LPTHOUT, LRESTART
USE YOS_CMF_INPUT,           ONLY: NX, NY, DT, LLEAPYR
USE YOS_CMF_MAP,             ONLY: I2VECTOR, I1NEXT, NSEQMAX, NSEQALL, NSEQRIV
USE YOS_CMF_MAP,             ONLY: NPTHOUT, NPTHLEV, PTH_UPST, PTH_DOWN, PTH_ELV, I2MASK
USE YOS_CMF_MAP,             ONLY: I2REGION, REGIONALL, REGIONTHIS
USE YOS_CMF_PROG,            ONLY: D2RIVOUT, D2FLDOUT, P2RIVSTO, P2FLDSTO, P2DAMSTO, P2DAMINF, D2RUNOFF
USE YOS_CMF_DIAG,            ONLY: D2RIVINF, D2FLDINF
USE YOS_CMF_TIME,            ONLY: ISYYYY, IYYYYMMDD, JYYYYMMDD, JHHMM, KSTEP, NSTEPS
USE YOS_CMF_DIAG,            ONLY: D2RIVOUT_oAVG, D2FLDOUT_oAVG, D2DAMINF_oAVG, NADD_out
USE CMF_UTILS_MOD,           ONLY: DATE2MIN

IMPLICIT NONE
SAVE
PRIVATE :: DAMOUT_UTIL_READ_PARAMS, DAMOUT_UTIL_PARSE_CSV, DAMOUT_UTIL_NORMALIZE_HEADER, &
  DAMOUT_UTIL_PARAM_ERROR, DAMOUT_UTIL_REBUILD_ACTIVE_MAP, DAMOUT_UTIL_SUPPRESS_ACTIVE_BIFURCATIONS, &
  DAMOUT_UTIL_OUTPUT_INIT, DAMOUT_UTIL_WRITE_STATIC_ROW, DAMOUT_UTIL_CSV_QUOTE, &
  DAMOUT_UTIL_CSV_INIT_FILES, DAMOUT_UTIL_WRITE_VALUES, DAMOUT_UTIL_CSV_WRITE, &
  DAMOUT_UTIL_OUTPUT_ERROR, DAMOUT_UTIL_NETCDF_CREATE, DAMOUT_UTIL_NC_PUT_STATIC_INT, &
  DAMOUT_UTIL_NC_PUT_STATIC_REAL, DAMOUT_UTIL_NC_PUT_STATIC_CHAR, DAMOUT_UTIL_NETCDF_WRITE, &
  DAMOUT_UTIL_NC_PUT_RECORD_R8, DAMOUT_UTIL_NC_PUT_RECORD_R8_2D, &
  DAMOUT_UTIL_NC_PUT_RECORD_R4_2D, DAMOUT_UTIL_NC_PUT_RECORD_INT_2D, DAMOUT_UTIL_NC_CHECK
PUBLIC :: CMF_DAMOUT_NMLIST, CMF_DAMOUT_INIT, CMF_DAMOUT_INSTALL_NEW_DAM
PUBLIC :: CMF_DAMOUT_CALC, CMF_DAMOUT_WATBAL, CMF_DAMOUT_WRTE

!*** Reservoir-operation namelist and output controls
CHARACTER(LEN=256) :: CDAMFILE        !! Header-based reservoir parameter CSV path.
LOGICAL            :: LDAMH22         !! Select Hanazaki et al. (2022) when true.
LOGICAL            :: LDAMYBY         !! Activate reservoirs by construction year.
LOGICAL            :: LiVnorm         !! Optional cold-start adjustment to conservation storage.
LOGICAL            :: LDAMCSV         !! Write reservoir-specific CSV diagnostics.
LOGICAL            :: LDAMCDF         !! Write reservoir-specific NetCDF diagnostics.
CHARACTER(LEN=256) :: CDAMOUTDIR      !! Destination for reservoir-specific diagnostics.
CHARACTER(LEN=16)  :: CDAMCSV_LAYOUT  !! CSV organization: COMBINED or SEPARATE.
NAMELIST/NDAMOUT/ CDAMFILE, LDAMCSV, LDAMCDF, CDAMOUTDIR, CDAMCSV_LAYOUT, &
  LDAMH22, LDAMYBY, LiVnorm

!*** Input reservoir parameters and derived operation thresholds
INTEGER(KIND=JPIM) :: IDAM, NDAM       !! Current reservoir index and number of input records.
INTEGER(KIND=JPIM) :: NDAMX            !! Number of reservoir cells in this local model domain.
INTEGER(KIND=JPIM), ALLOCATABLE :: DamID(:)       !! Stable GRanD reservoir identifier.
CHARACTER(LEN=256), ALLOCATABLE :: DamName(:)     !! Input reservoir name.
INTEGER(KIND=JPIM), ALLOCATABLE :: DamIX(:), DamIY(:) !! One-based model column and row.
REAL(KIND=JPRB), ALLOCATABLE :: DamLon(:), DamLat(:) !! Input location [degrees].
REAL(KIND=JPRB), ALLOCATABLE :: upreal(:)          !! Upstream drainage area [km2].
REAL(KIND=JPRB), ALLOCATABLE :: DamTotalVol(:)  !! Input total reservoir capacity after conversion [m3].
REAL(KIND=JPRB), ALLOCATABLE :: DamInputQn(:)   !! Input long-term mean discharge, preserved from CSV [m3 s-1].
REAL(KIND=JPRB), ALLOCATABLE :: Qf(:)           !! Flood-discharge threshold [m3 s-1].
REAL(KIND=JPRB), ALLOCATABLE :: Qn(:)           !! Effective scheme discharge threshold [m3 s-1].
INTEGER(KIND=JPIM), ALLOCATABLE :: DamYear(:)   !! Construction year; -99 means unspecified.
INTEGER(KIND=JPIM), ALLOCATABLE :: DamStat(:)   !! 2=active, 1=just activated, -1=future, IMIS=unavailable.

! Derived scheme capacities and thresholds use model storage units [m3].
REAL(KIND=JPRB), ALLOCATABLE :: EmeVol(:)       !! Emergency-operation threshold: ConVol + 95% of FldVol [m3].
REAL(KIND=JPRB), ALLOCATABLE :: FldVol(:)       !! Flood-control storage capacity [m3].
REAL(KIND=JPRB), ALLOCATABLE :: ConVol(:)       !! Conservation storage capacity [m3].
REAL(KIND=JPRB), ALLOCATABLE :: NorVol(:)       !! Hanazaki normal-storage threshold [m3].
REAL(KIND=JPRB), ALLOCATABLE :: AdjVol(:)       !! Yamazaki–Funato transition-storage threshold [m3].
REAL(KIND=JPRB), ALLOCATABLE :: Qa(:)           !! Yamazaki–Funato intermediate discharge threshold [m3 s-1].
REAL(KIND=JPRB), ALLOCATABLE :: R_VolUpa(:)        !! Hanazaki flood-storage / upstream-area ratio [m].

! Prognostic bookkeeping and mapping to the local river network.
REAL(KIND=JPRD), ALLOCATABLE :: DamPhysicalInflowSum(:) !! Physical inflow accumulated over an output interval [m3].
INTEGER(KIND=JPIM), ALLOCATABLE :: DamSeq(:)    !! Local model sequence index; IMIS if not operable here.
INTEGER(KIND=JPIM), ALLOCATABLE :: I1DAM(:)     !! Routing class: 0 ordinary, 1/11 dam, 10 upstream of a dam.

CONTAINS
!*** Principal scientific workflow
! -- CMF_DAMOUT_NMLIST          : Read reservoir-operation options.
! -- CMF_DAMOUT_INIT            : Initialize reservoir data, operation state, and masks.
! -- CMF_DAMOUT_INSTALL_NEW_DAM : Activate construction-year reservoirs at annual boundaries.
! -- CMF_DAMOUT_CALC            : Estimate operation inflow and calculate release.
! -- CMF_DAMOUT_WATBAL          : Update the reservoir accounting ledger from physical flows.
! -- CMF_DAMOUT_WRTE            : Write configured reservoir diagnostics.
!
!*** Implementation utilities (private)
!*** Reservoir parameter input and CSV parsing
! -- DAMOUT_UTIL_READ_PARAMS
! -- DAMOUT_UTIL_PARSE_CSV
! -- DAMOUT_UTIL_NORMALIZE_HEADER
! -- DAMOUT_UTIL_PARAM_ERROR
!*** Active-reservoir classification and routing masks
! -- DAMOUT_UTIL_REBUILD_ACTIVE_MAP
! -- DAMOUT_UTIL_SUPPRESS_ACTIVE_BIFURCATIONS
!*** CSV diagnostic output
! -- DAMOUT_UTIL_OUTPUT_INIT
! -- DAMOUT_UTIL_WRITE_STATIC_ROW
! -- DAMOUT_UTIL_CSV_QUOTE
! -- DAMOUT_UTIL_CSV_INIT_FILES
! -- DAMOUT_UTIL_WRITE_VALUES
! -- DAMOUT_UTIL_CSV_WRITE
! -- DAMOUT_UTIL_OUTPUT_ERROR
!*** NetCDF diagnostic output
! -- DAMOUT_UTIL_NETCDF_CREATE
! -- DAMOUT_UTIL_NC_PUT_STATIC_INT
! -- DAMOUT_UTIL_NC_PUT_STATIC_REAL
! -- DAMOUT_UTIL_NC_PUT_STATIC_CHAR
! -- DAMOUT_UTIL_NETCDF_WRITE
! -- DAMOUT_UTIL_NC_PUT_RECORD_R8
! -- DAMOUT_UTIL_NC_PUT_RECORD_R8_2D
! -- DAMOUT_UTIL_NC_PUT_RECORD_R4_2D
! -- DAMOUT_UTIL_NC_PUT_RECORD_INT_2D
! -- DAMOUT_UTIL_NC_CHECK
!####################################################################
SUBROUTINE CMF_DAMOUT_NMLIST
! Read the optional reservoir-operation settings before model initialization.
! -- Called from CMF_DRV_NMLIST
USE YOS_CMF_INPUT,      ONLY: CSETFILE,NSETFILE,LDAMOUT

IMPLICIT NONE
!================================================
WRITE(LOGNAM,*) ""
WRITE(LOGNAM,*) "!---------------------!"

!*** 1. open namelist
NSETFILE=INQUIRE_FID()
OPEN(NSETFILE,FILE=CSETFILE,STATUS="OLD")
WRITE(LOGNAM,*) "CMF::DAMOUT_NMLIST: namelist OPEN in unit: ", TRIM(CSETFILE), NSETFILE

!*** 2. default value
CDAMFILE="./dam_params.csv"
LDAMCSV=.FALSE.
LDAMCDF=.FALSE.
CDAMOUTDIR="./"
CDAMCSV_LAYOUT="COMBINED"
LDAMH22=.FALSE.
LDAMYBY=.FALSE.
LiVnorm=.FALSE.

!*** 3. read namelist
REWIND(NSETFILE)
READ(NSETFILE,NML=NDAMOUT)

IF( LDAMOUT )THEN
  WRITE(LOGNAM,*)   "=== NAMELIST, NDAMOUT ==="
  WRITE(LOGNAM,*)   "CDAMFILE: " , CDAMFILE
  WRITE(LOGNAM,*)   "LDAMCSV:  " , LDAMCSV
  WRITE(LOGNAM,*)   "LDAMCDF:  " , LDAMCDF
  WRITE(LOGNAM,*)   "CDAMOUTDIR: ",TRIM(CDAMOUTDIR)
  WRITE(LOGNAM,*)   "CDAMCSV_LAYOUT: ",TRIM(CDAMCSV_LAYOUT)
  WRITE(LOGNAM,*)   "LDAMH22:  " , LDAMH22
  WRITE(LOGNAM,*)   "LDAMYBY:  " , LDAMYBY
  WRITE(LOGNAM,*)   "LiVnorm: " , LiVnorm
ENDIF

CLOSE(NSETFILE)

WRITE(LOGNAM,*) "CMF::DAMOUT_NMLIST: end"

END SUBROUTINE CMF_DAMOUT_NMLIST
!####################################################################

!####################################################################
SUBROUTINE CMF_DAMOUT_INIT
! Map input reservoir records to local river cells and establish operation state.
USE YOS_CMF_TIME, ONLY: ISYYYY

IMPLICIT NONE
INTEGER(KIND=JPIM) :: ISEQ, IX, IY
INTEGER(KIND=JPIM) :: IREGION
REAL(KIND=JPRB) :: Vyr, Qsto
REAL(KIND=JPRD) :: LiVnormAdjustment
!================================================
WRITE(LOGNAM,*) "CMF::DAMOUT_INIT: START ",TRIM(CDAMFILE)

CALL DAMOUT_UTIL_READ_PARAMS

ALLOCATE(DamSeq(NDAM),EmeVol(NDAM),NorVol(NDAM))
ALLOCATE(AdjVol(NDAM),Qa(NDAM),R_VolUpa(NDAM),DamPhysicalInflowSum(NDAM))
ALLOCATE(I1DAM(NSEQMAX))
DamSeq=IMIS
DamStat=IMIS
I1DAM=0
DamPhysicalInflowSum=0._JPRD
NDAMX=0
LiVnormAdjustment=0._JPRD

!*** 1. Map reservoir records to local river-network sequence indices.
DO IDAM=1,NDAM
  IX=DamIX(IDAM)
  IY=DamIY(IDAM)
  ISEQ=I2VECTOR(IX,IY)
  IF(ISEQ<=0)THEN
    IREGION=I2REGION(IX,IY)
    IF(IREGION>=1 .AND. IREGION<=REGIONALL .AND. IREGION/=REGIONTHIS) CYCLE
    WRITE(LOGNAM,*) "ERROR [CMF_DAMOUT_INIT]: reservoir ID ",DamID(IDAM), &
      " field DamIX/DamIY is not a river cell in this map: ",IX,IY
    STOP 1
  ENDIF
  IF(I1NEXT(ISEQ)<=0)THEN
    ! Match the established map contract: a terminal cell without a downstream
    ! river link cannot participate in reservoir operation.
    WRITE(LOGNAM,*) "WARNING [CMF_DAMOUT_INIT]: reservoir ID ",DamID(IDAM), &
      " has no downstream river link and is excluded from operation: ",IX,IY
    DamSeq(IDAM)=IMIS
    DamStat(IDAM)=IMIS
    CYCLE
  ENDIF

  DamSeq(IDAM)=ISEQ
  NDAMX=NDAMX+1
  ! The emergency threshold lies near the top of flood-control storage.
  EmeVol(IDAM)=ConVol(IDAM)+FldVol(IDAM)*0.95_JPRB

  IF(LDAMH22)THEN
    NorVol(IDAM)=ConVol(IDAM)*0.5_JPRB
    R_VolUpa(IDAM)=FldVol(IDAM)*1.E-6_JPRB/upreal(IDAM)
  ELSE
    ! Preserve the scheme's existing transformation from input mean flow to effective Qn.
    Vyr=DamInputQn(IDAM)*(365._JPRB*24._JPRB*60._JPRB*60._JPRB)
    Qsto=(ConVol(IDAM)*0.7_JPRB+Vyr/4._JPRB)/(180._JPRB*24._JPRB*60._JPRB*60._JPRB)
    Qn(IDAM)=MIN(DamInputQn(IDAM),Qsto)*1.5_JPRB
    AdjVol(IDAM)=ConVol(IDAM)+FldVol(IDAM)*0.1_JPRB
    Qa(IDAM)=(Qn(IDAM)+Qf(IDAM))*0.5_JPRB
  ENDIF

  DamStat(IDAM)=2
  IF(LDAMYBY .AND. DamYear(IDAM)>0)THEN
    IF(ISYYYY<DamYear(IDAM))THEN
      DamStat(IDAM)=-1
    ELSEIF(ISYYYY==DamYear(IDAM))THEN
      DamStat(IDAM)=1
    ENDIF
  ENDIF
ENDDO

WRITE(LOGNAM,*) "CMF::DAMOUT_INIT: local reservoirs:",NDAMX," of ",NDAM
IF(NDAMX==0 .AND. REGIONALL==1)THEN
  WRITE(LOGNAM,*) "ERROR [CMF_DAMOUT_INIT]: no reservoir cells are present in the active map domain."
  STOP 1
ENDIF

!*** 2. Classify active reservoirs and upstream cells for the operation calculation.
CALL DAMOUT_UTIL_REBUILD_ACTIVE_MAP

!*** 3. Initialize the management storage ledger for cold starts and Restarts.
IF(.NOT.LRESTART) P2DAMSTO(:,1)=0._JPRD
DO IDAM=1,NDAM
  IF(DamStat(IDAM)<=0) CYCLE
  ISEQ=DamSeq(IDAM)
  ! A Restart restores the existing ledger; cold starts and newly active dams initialize it.
  IF(.NOT.LRESTART .OR. DamStat(IDAM)==1)THEN
    P2DAMSTO(ISEQ,1)=P2RIVSTO(ISEQ,1)+P2FLDSTO(ISEQ,1)
    ! LiVnorm is an optional cold-start adjustment, reported separately from physical inflow.
    IF(LiVnorm .AND. .NOT.LRESTART .AND. P2DAMSTO(ISEQ,1)<ConVol(IDAM))THEN
      LiVnormAdjustment=LiVnormAdjustment+ConVol(IDAM)-P2DAMSTO(ISEQ,1)
      P2DAMSTO(ISEQ,1)=ConVol(IDAM)
      P2RIVSTO(ISEQ,1)=ConVol(IDAM)
      P2FLDSTO(ISEQ,1)=0._JPRD
    ENDIF
  ENDIF
ENDDO
P2DAMINF(1:NSEQALL,1)=0._JPRD
IF(LiVnormAdjustment>0._JPRD) WRITE(LOGNAM,*) &
  "CMF::DAMOUT_INIT: LiVnorm cold-start initialization adjustment [m3] (not physical inflow): ",LiVnormAdjustment

!*** 4. Suppress bifurcations intersecting active reservoirs and initialize diagnostics.
CALL DAMOUT_UTIL_SUPPRESS_ACTIVE_BIFURCATIONS
IF(ALLOCATED(I2REGION)) DEALLOCATE(I2REGION)
IF(LDAMCSV .OR. LDAMCDF) CALL DAMOUT_UTIL_OUTPUT_INIT
WRITE(LOGNAM,*) "CMF::DAMOUT_INIT: END"
END SUBROUTINE CMF_DAMOUT_INIT
!####################################################################

!####################################################################
SUBROUTINE CMF_DAMOUT_INSTALL_NEW_DAM
! Activate construction-year reservoirs by reinterpreting existing cell water as ledger storage.
IMPLICIT NONE
INTEGER(KIND=JPIM) :: CURRENT_YEAR, ID, ISEQ, INSTALLED
REAL(KIND=JPRD) :: REBASE_CHANGE, CELL_STORAGE
!================================================
!*** 1. Restrict activation to an enabled year-by-year January boundary.
IF(.NOT.LDAMOUT) RETURN
IF(.NOT.LDAMYBY) RETURN
IF(MOD(IYYYYMMDD,10000)/=101) RETURN
! Leave a terminal boundary to later Restart initialization when no step follows.
IF(KSTEP>=NSTEPS) RETURN
CURRENT_YEAR=IYYYYMMDD/10000
INSTALLED=0
REBASE_CHANGE=0._JPRD
!*** 2. Initialize newly constructed reservoirs from existing cell water.
DO ID=1,NDAM
  IF(DamStat(ID)/=-1 .OR. DamYear(ID)/=CURRENT_YEAR) CYCLE
  ISEQ=DamSeq(ID)
  IF(ISEQ<=0) CYCLE
  ! Reservoir operation begins by accounting for water already in the receiving cell.
  CELL_STORAGE=P2RIVSTO(ISEQ,1)+P2FLDSTO(ISEQ,1)
  REBASE_CHANGE=REBASE_CHANGE+CELL_STORAGE-P2DAMSTO(ISEQ,1)
  ! Reinterpret existing cell water as the operation ledger; the hydraulic
  ! river/floodplain state is not modified at activation.
  P2DAMSTO(ISEQ,1)=CELL_STORAGE
  DamPhysicalInflowSum(ID)=0._JPRD
  DamStat(ID)=2
  INSTALLED=INSTALLED+1
ENDDO
IF(INSTALLED<=0) RETURN
!*** 3. Refresh active routing masks and bifurcation handling.
CALL DAMOUT_UTIL_REBUILD_ACTIVE_MAP
CALL DAMOUT_UTIL_SUPPRESS_ACTIVE_BIFURCATIONS
!*** 4. Report the ledger rebase without changing hydraulic storage.
WRITE(LOGNAM,*) "CMF::DAMOUT_INSTALL_NEW_DAM: year/count/reconciled ledger difference [m3]: ", &
  CURRENT_YEAR,INSTALLED,REBASE_CHANGE
END SUBROUTINE CMF_DAMOUT_INSTALL_NEW_DAM
!####################################################################

!####################################################################
SUBROUTINE CMF_DAMOUT_CALC
! Estimate operation inflow, apply a release rule, and route release through river outflow.
IMPLICIT NONE
! Per-thread work values used by the reservoir loop.
INTEGER(KIND=JPIM),SAVE    :: ISEQD
! Per-thread storage, inflow, and release values.
REAL(KIND=JPRB),SAVE       :: DamVol
REAL(KIND=JPRB),SAVE       :: DamInflow
REAL(KIND=JPRB),SAVE       :: DamOutflw           !! Reservoir release [m3 s-1].
REAL(KIND=JPRB),SAVE       :: DamOutTmp           !! Reservoir release candidate [m3 s-1].
!$OMP THREADPRIVATE    (ISEQD,DamVol,DamInflow,DamOutflw,DamOutTmp)
!================================================
!====================

!*** 1. Estimate operation inflow using the existing upstream kinematic-wave treatment.
! This limits the upstream storage-buffer effect described by Shin et al. (2019).
CALL DAMOUT_UTIL_UPDATE_INFLOW


!*** 2. Select release from storage state and estimated operation inflow.
!$OMP PARALLEL DO
DO IDAM=1, NDAM
  IF( DamStat(IDAM)<=0 ) CYCLE  !! Inactive, future, and unavailable records have no operation state.

  !*** 2a. Read the current operation-ledger storage and estimated inflow.
  ISEQD=DamSeq(IDAM)
  DamVol    = REAL(P2DAMSTO(ISEQD,1),KIND=JPRB)
  DamInflow = REAL(P2DAMINF(ISEQD,1),KIND=JPRB)

  !*** 2b. Apply the selected operation rule.
  IF( LDAMH22 )THEN
    ! Hanazaki et al. (2022): NorVol separates normal storage from conservation storage.
    !*** 2b.1. Water-supply storage range.
    IF( DamVol <= NorVol(IDAM) )THEN
      DamOutflw = Qn(IDAM) * (DamVol / ConVol(IDAM) )
    !*** 2b.2. Transition toward flood control within conservation storage.
    ELSEIF( NorVol(IDAM)<DamVol .and. DamVol<=ConVol(IDAM) )THEN
      IF( Qf(IDAM)<=DamInflow )THEN
        DamOutflw = Qn(IDAM)*0.5 +   (DamVol-NorVol(IDAM))/( ConVol(IDAM)-NorVol(IDAM))      * (Qf(IDAM) - Qn(IDAM))
      ELSE
        DamOutflw = Qn(IDAM)*0.5 + (((DamVol-NorVol(IDAM))/( EmeVol(IDAM)-NorVol(IDAM)))**2) * (Qf(IDAM) - Qn(IDAM))
      ENDIF
    !*** 2b.3. Flood-control range between conservation and emergency thresholds.
    ELSEIF( ConVol(IDAM)<DamVol .and. DamVol<EmeVol(IDAM) ) THEN
      IF( Qf(IDAM) <= DamInflow ) THEN
        ! R_VolUpa is flood capacity per upstream area; retain the scheme's 0.2 m factor.
      DamOutflw = Qf(IDAM) + max((1. - R_VolUpa(IDAM)/0.2),0._JPRB) &
          * (DamVol-ConVol(IDAM))/(EmeVol(IDAM)-ConVol(IDAM)) * (DamInflow-Qf(IDAM))
      ! Below Qf, retain the scheme-defined release curve outside active flood control.
      ELSE
        DamOutflw = Qn(IDAM)*0.5 + (((DamVol-NorVol(IDAM))/(EmeVol(IDAM)-NorVol(IDAM)))**2)* (Qf(IDAM) - Qn(IDAM))
      ENDIF
    !*** 2b.4. Emergency range: pass inflow when it exceeds Qf; otherwise release Qf.
    ELSE
      DamOutflw = max(DamInflow, Qf(IDAM))
    ENDIF

  ELSE
    ! Yamazaki–Funato: Qn, Qa, and Qf define a gradual transition across storage.
    !*** 2b.1. Conserve water below conservation storage.
    IF( DamVol<=ConVol(IDAM) )THEN
      DamOutflw = Qn(IDAM) * (DamVol/ConVol(IDAM))**0.5
    !*** 2b.2. Smooth the transition immediately above conservation storage.
    ELSEIF( DamVol>ConVol(IDAM) .and. DamVol<=AdjVol(IDAM) ) THEN
      DamOutflw = Qn(IDAM) + ( (DamVol-ConVol(IDAM)) / (AdjVol(IDAM)-ConVol(IDAM)) )**3.0 * (Qa(IDAM) - Qn(IDAM))
    !*** 2b.3. Increase release through the flood-control storage range.
    ELSEIF( DamVol>AdjVol(IDAM) .and. DamVol<=EmeVol(IDAM) ) THEN
      ! Above Qf, release responds to inflow and the storage-based curve.
      IF( DamInflow >= Qf(IDAM) ) THEN
        DamOutflw = Qn(IDAM) + ( (DamVol-ConVol(IDAM)) / (EmeVol(IDAM)-ConVol(IDAM)) )**1.0 * (DamInflow- Qn(IDAM))
        DamOutTmp = Qa(IDAM) + ( (DamVol-AdjVol(IDAM)) / (EmeVol(IDAM)-AdjVol(IDAM)) )**0.1 * (Qf(IDAM) - Qa(IDAM))
        DamOutflw = max( DamOutflw,DamOutTmp )
      ! Below Qf, use the non-flood release curve.
      ELSE
        DamOutflw = Qa(IDAM) + ( (DamVol-AdjVol(IDAM)) / (EmeVol(IDAM)-AdjVol(IDAM)) )**0.1 * (Qf(IDAM) - Qa(IDAM))
      ENDIF
    !*** 2b.4. Above emergency storage, release inflow or Qf, whichever is larger.
    ELSEIF( DamVol>EmeVol(IDAM) )THEN
      ! Above Qf, release responds to inflow and the storage-based curve.
      IF( DamInflow >= Qf(IDAM) ) THEN
        DamOutflw = DamInflow
      ! At or below Qf, retain the Qf release threshold.
      ELSE
        DamOutflw = Qf(IDAM)
      ENDIF
    ENDIF
  ENDIF

  !*** 2c. Limit release by operation storage and water available in the cell.
  DamOutflw = min( DamOutflw, DamVol/DT, real(P2RIVSTO(ISEQD,1)+P2FLDSTO(ISEQD,1),JPRB)/DT )
  DamOutflw = max( DamOutflw, 0._JPRB )

  ! Preserve the established convention: controlled release is river outflow, not floodplain outflow.
  D2RIVOUT(ISEQD,1) = DamOutflw
  D2FLDOUT(ISEQD,1) = 0._JPRB
END DO
!$OMP END PARALLEL DO
!====================================

CONTAINS
! -- DAMOUT_UTIL_UPDATE_INFLOW: Estimate operation inflow and set upstream kinematic outflow.
SUBROUTINE DAMOUT_UTIL_UPDATE_INFLOW
! Estimate operation inflow and calculate upstream kinematic outflow.
USE YOS_CMF_INPUT,      ONLY: PMINSLP, PMANFLD
USE YOS_CMF_MAP,        ONLY: D2RIVLEN, D2RIVMAN, D2ELEVTN, D2NXTDST, D2RIVWTH
USE YOS_CMF_PROG,       ONLY: D2RIVOUT_PRE, D2FLDOUT_PRE
USE YOS_CMF_DIAG,       ONLY: D2RIVDPH, D2RIVVEL, D2FLDDPH

IMPLICIT NONE
! SAVE for OpenMP
INTEGER(KIND=JPIM),SAVE    :: ISEQ, JSEQ
REAL(KIND=JPRB),SAVE       :: DSLOPE,DAREA,DVEL,DSLOPE_F,DARE_F,DVEL_F
!$OMP THREADPRIVATE     (JSEQ,DSLOPE,DAREA,DVEL,DSLOPE_F,DARE_F,DVEL_F)
!============================

!*** 1. Initialize operation-inflow accumulation and clear replaced upstream flows.
!$OMP PARALLEL DO SIMD
DO ISEQ=1, NSEQALL
  IF( I1DAM(ISEQ)>0 )THEN  !! Replace upstream/dam flows with the operation inflow estimate.
    D2RIVOUT(ISEQ,1) = 0._JPRB
    D2FLDOUT(ISEQ,1) = 0._JPRB
    P2DAMINF(ISEQ,1) = D2RUNOFF(ISEQ,1)  !! Include local runoff in estimated operation inflow.
  ENDIF
END DO
!$OMP END PARALLEL DO SIMD

!*** 2. Accumulate upstream discharge from the previous model step into reservoirs.
#ifndef NoAtom_CMF
!$OMP PARALLEL DO  !! No OMP Atomic for bit-identical simulation (set in Mkinclude)
#endif
DO ISEQ=1, NSEQALL
  IF( I1DAM(ISEQ)==10 .or. I1DAM(ISEQ)==11 )THEN  !! Add prior-step channel flow along reservoir-linked paths.
    JSEQ=I1NEXT(ISEQ)
#ifndef NoAtom_CMF
!$OMP ATOMIC
#endif
    P2DAMINF(JSEQ,1) = P2DAMINF(JSEQ,1) + D2RIVOUT_PRE(ISEQ,1) + D2FLDOUT_PRE(ISEQ,1)
  ENDIF
END DO
#ifndef NoAtom_CMF
!$OMP END PARALLEL DO
#endif

!*** 3. Estimate kinematic river and floodplain outflow in upstream cells.
!$OMP PARALLEL DO  !! No OMP Atomic for bit-identical simulation (set in Mkinclude)
DO ISEQ=1, NSEQRIV
  IF( I1DAM(ISEQ)==10 )THEN  !! if downstream is DAM
    JSEQ   = I1NEXT(ISEQ)
    ! Manning-based kinematic estimate for the river channel.
    DSLOPE = (D2ELEVTN(ISEQ,1)-D2ELEVTN(JSEQ,1)) * D2NXTDST(ISEQ,1)**(-1.)
    DSLOPE = max(DSLOPE,PMINSLP)

    DVEL   = D2RIVMAN(ISEQ,1)**(-1.) * DSLOPE**0.5 * D2RIVDPH(ISEQ,1)**(2./3.)
    DAREA  = D2RIVWTH(ISEQ,1) * D2RIVDPH(ISEQ,1)

    D2RIVVEL(ISEQ,1) = DVEL
    D2RIVOUT(ISEQ,1) = DAREA * DVEL
    D2RIVOUT(ISEQ,1) = MIN( D2RIVOUT(ISEQ,1), real(P2RIVSTO(ISEQ,1),JPRB)/DT )
    ! Manning-based kinematic estimate for water outside the river channel.
    DSLOPE_F = min( 0.005_JPRB,DSLOPE )    !! Limit floodplain slope used by the existing kinematic estimate.
    DVEL_F   = PMANFLD**(-1.) * DSLOPE_F**0.5 * D2FLDDPH(ISEQ,1)**(2./3.)
    DARE_F   = REAL(P2FLDSTO(ISEQ,1),KIND=JPRB) * D2RIVLEN(ISEQ,1)**(-1.)
    DARE_F   = MAX( DARE_F - D2FLDDPH(ISEQ,1)*D2RIVWTH(ISEQ,1), 0._JPRB )   !! Exclude channel area.

    D2FLDOUT(ISEQ,1) = DARE_F * DVEL_F
    D2FLDOUT(ISEQ,1) = MIN(  D2FLDOUT(ISEQ,1), REAL(P2FLDSTO(ISEQ,1),KIND=JPRB)/DT )
  ENDIF
END DO
!$OMP END PARALLEL DO

END SUBROUTINE DAMOUT_UTIL_UPDATE_INFLOW
!==========================================================
END SUBROUTINE CMF_DAMOUT_CALC
!####################################################################

!####################################################################
SUBROUTINE CMF_DAMOUT_WATBAL
! Update management storage from physical hydrodynamic inflow and controlled release.
IMPLICIT NONE
! Per-thread work values used by the reservoir loop.
INTEGER(KIND=JPIM),SAVE    :: ISEQD
REAL(KIND=JPRB),SAVE       :: DamInflow
REAL(KIND=JPRB),SAVE       :: DamOutflw           !! Reservoir release [m3 s-1].
REAL(KIND=JPRD),SAVE       :: GlbDAMSTO, GlbDAMSTONXT, GlbDAMINF, GlbDAMOUT, DamMiss
!================================================
!*** 1. Accumulate physical inflow, release, and storage changes for active reservoirs.
!$OMP THREADPRIVATE    (ISEQD,DamInflow,DamOutflw)
! ==========================================

GlbDAMSTO    = 0._JPRB
GlbDAMSTONXT = 0._JPRB
GlbDAMINF    = 0._JPRB
GlbDAMOUT    = 0._JPRB

!$OMP PARALLEL DO REDUCTION(+:GlbDAMSTO, GlbDAMSTONXT, GlbDAMINF, GlbDAMOUT)
DO IDAM=1, NDAM
  IF( DamStat(IDAM)<=0 ) CYCLE  !! inactive/future and out-of-domain rows have no reservoir balance
  ISEQD = DamSeq(IDAM)

  ! Physical inflow closes the water balance and differs from the operation estimate.
  DamInflow = D2RIVINF(ISEQD,1) + D2FLDINF(ISEQD,1) + D2RUNOFF(ISEQD,1)
  DamOutflw = D2RIVOUT(ISEQD,1) + D2FLDOUT(ISEQD,1)
  DamPhysicalInflowSum(IDAM)=DamPhysicalInflowSum(IDAM)+REAL(DamInflow,KIND=JPRD)*REAL(DT,KIND=JPRD)

  GlbDAMSTO = GlbDAMSTO + P2DAMSTO(ISEQD,1)
  GlbDAMINF = GlbDAMINF + DamInflow*DT
  GlbDAMOUT = GlbDAMOUT + DamOutflw*DT

  ! Management storage tracks water already represented by river/floodplain state;
  ! it is not an additional independent volume.
  P2DAMSTO(ISEQD,1) = P2DAMSTO(ISEQD,1) + DamInflow * DT - DamOutflw * DT

  GlbDAMSTONXT = GlbDAMSTONXT + P2DAMSTO(ISEQD,1)
END DO
!$OMP END PARALLEL DO

!*** 2. Diagnose the aggregate reservoir-ledger balance residual and report it in Gm3.
DamMiss = GlbDAMSTO-GlbDAMSTONXT+GlbDAMINF-GlbDAMOUT
WRITE(LOGNAM,*) "CMF::DAM_CALC: DamMiss at all dams:", DamMiss*1.D-9

END SUBROUTINE CMF_DAMOUT_WATBAL
!####################################################################

!####################################################################
SUBROUTINE CMF_DAMOUT_WRTE
! Write configured diagnostics and reset the interval physical-inflow accumulator.
IMPLICIT NONE
IF(.NOT.(LDAMCSV .OR. LDAMCDF)) RETURN
CALL DAMOUT_UTIL_WRITE_VALUES
DamPhysicalInflowSum=0._JPRD
END SUBROUTINE CMF_DAMOUT_WRTE
!*** Reservoir parameter input and CSV parsing

SUBROUTINE DAMOUT_UTIL_READ_PARAMS
! Read the header-first CSV, validate records, and convert storage capacities to m3.
USE, INTRINSIC :: IEEE_ARITHMETIC, ONLY: IEEE_IS_FINITE

IMPLICIT NONE
INTEGER(KIND=JPIM) :: NDAMFILE, IOS, NFIELD, I, J, NRECORD, IDVALUE
INTEGER(KIND=JPIM) :: COL_ID,COL_NAME,COL_LAT,COL_LON,COL_AREA,COL_IX,COL_IY
INTEGER(KIND=JPIM) :: COL_FLOOD,COL_CONS,COL_TOTAL,COL_QN,COL_QF,COL_YEAR
INTEGER(KIND=JPIM) :: IXVALUE,IYVALUE,YEARVALUE
REAL(KIND=JPRB) :: LATVALUE,LONVALUE,AREAVALUE,FLOODVALUE,CONSVALUE
REAL(KIND=JPRB) :: TOTALVALUE,QNVALUE,QFVALUE,TOL
CHARACTER(LEN=4096) :: LINE
CHARACTER(LEN=512) :: FIELDS(64)
CHARACTER(LEN=64) :: HEADER
LOGICAL :: OK
!================================================
!*** 1. Read the header and locate required fields by name.
WRITE(LOGNAM,*) "CMF::DAMOUT_READ_PARAMS: START ",TRIM(CDAMFILE)
NDAMFILE=INQUIRE_FID()
OPEN(NDAMFILE,FILE=TRIM(CDAMFILE),STATUS="OLD",ACTION="READ",IOSTAT=IOS)
IF(IOS/=0)THEN
  WRITE(LOGNAM,*) "ERROR [CMF_DAMOUT_READ_PARAMS]: cannot open ",TRIM(CDAMFILE)
  STOP 1
ENDIF

READ(NDAMFILE,'(A)',IOSTAT=IOS) LINE
IF(IOS/=0) CALL DAMOUT_UTIL_PARAM_ERROR(0,"header","missing CSV header")
CALL DAMOUT_UTIL_PARSE_CSV(LINE,FIELDS,NFIELD,OK)
IF(.NOT.OK) CALL DAMOUT_UTIL_PARAM_ERROR(0,"header","malformed CSV header")
COL_ID=0
COL_NAME=0
COL_LAT=0
COL_LON=0
COL_AREA=0
COL_IX=0
COL_IY=0
COL_FLOOD=0
COL_CONS=0
COL_TOTAL=0
COL_QN=0
COL_QF=0
COL_YEAR=0
DO I=1,NFIELD
  CALL DAMOUT_UTIL_NORMALIZE_HEADER(FIELDS(I),HEADER)
  SELECT CASE(TRIM(HEADER))
  CASE("GRAND_ID")
  COL_ID=I
  CASE("DAMNAME")
  COL_NAME=I
  CASE("DAMLAT_DEG")
  COL_LAT=I
  CASE("DAMLON_DEG")
  COL_LON=I
  CASE("UPAREA_KM2")
  COL_AREA=I
  CASE("DAMIX")
  COL_IX=I
  CASE("DAMIY")
  COL_IY=I
  CASE("FLOODSTORAGE_MCM")
  COL_FLOOD=I
  CASE("CONSERVATIONSTORAGE_MCM")
  COL_CONS=I
  CASE("TOTALSTORAGE_MCM")
  COL_TOTAL=I
  CASE("QN_M3S")
  COL_QN=I
  CASE("QF_M3S")
  COL_QF=I
  CASE("CONSTRUCTIONYEAR")
  COL_YEAR=I
  END SELECT
ENDDO
IF(MIN(COL_ID,COL_NAME,COL_LAT,COL_LON,COL_AREA,COL_IX,COL_IY,COL_FLOOD, &
  COL_CONS,COL_TOTAL,COL_QN,COL_QF,COL_YEAR)==0) &
  CALL DAMOUT_UTIL_PARAM_ERROR(0,"header","required column missing")

!*** 2. Count records, allocate arrays, then validate and convert each row.
NDAM=0
DO
  READ(NDAMFILE,'(A)',IOSTAT=IOS) LINE
  IF(IOS<0) EXIT
  IF(IOS>0) CALL DAMOUT_UTIL_PARAM_ERROR(NDAM+1,"record","read failure")
  IF(LEN_TRIM(LINE)==0) CYCLE
  NDAM=NDAM+1
ENDDO
IF(NDAM<=0) CALL DAMOUT_UTIL_PARAM_ERROR(0,"records","no reservoir records")
REWIND(NDAMFILE)
READ(NDAMFILE,'(A)',IOSTAT=IOS) LINE

ALLOCATE(DamID(NDAM),DamName(NDAM),DamIX(NDAM),DamIY(NDAM),DamLon(NDAM),DamLat(NDAM))
ALLOCATE(upreal(NDAM),DamTotalVol(NDAM),DamInputQn(NDAM),Qn(NDAM),Qf(NDAM))
ALLOCATE(DamYear(NDAM),DamStat(NDAM),FldVol(NDAM),ConVol(NDAM))
NRECORD=0
DO
  READ(NDAMFILE,'(A)',IOSTAT=IOS) LINE
  IF(IOS<0) EXIT
  IF(IOS>0) CALL DAMOUT_UTIL_PARAM_ERROR(NRECORD+1,"record","read failure")
  IF(LEN_TRIM(LINE)==0) CYCLE
  NRECORD=NRECORD+1
  CALL DAMOUT_UTIL_PARSE_CSV(LINE,FIELDS,NFIELD,OK)
  IF(.NOT.OK .OR. NFIELD<MAX(COL_ID,COL_NAME,COL_LAT,COL_LON,COL_AREA, &
    COL_IX,COL_IY,COL_FLOOD,COL_CONS,COL_TOTAL,COL_QN,COL_QF,COL_YEAR)) &
    CALL DAMOUT_UTIL_PARAM_ERROR(NRECORD,"record","malformed or incomplete CSV row")
  READ(FIELDS(COL_ID),*,IOSTAT=IOS) IDVALUE
  IF(IOS/=0) CALL DAMOUT_UTIL_PARAM_ERROR(NRECORD,"GRAND_ID","expected integer")
  READ(FIELDS(COL_IX),*,IOSTAT=IOS) IXVALUE
  IF(IOS/=0) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"DamIX","expected integer")
  READ(FIELDS(COL_IY),*,IOSTAT=IOS) IYVALUE
  IF(IOS/=0) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"DamIY","expected integer")
  READ(FIELDS(COL_YEAR),*,IOSTAT=IOS) YEARVALUE
  IF(IOS/=0) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"ConstructionYear","expected integer or -99")
  READ(FIELDS(COL_LAT),*,IOSTAT=IOS) LATVALUE
  IF(IOS/=0) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"DamLat_deg","expected number")
  READ(FIELDS(COL_LON),*,IOSTAT=IOS) LONVALUE
  IF(IOS/=0) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"DamLon_deg","expected number")
  READ(FIELDS(COL_AREA),*,IOSTAT=IOS) AREAVALUE
  IF(IOS/=0) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"UpArea_km2","expected number")
  READ(FIELDS(COL_FLOOD),*,IOSTAT=IOS) FLOODVALUE
  IF(IOS/=0) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"FloodStorage_mcm","expected number")
  READ(FIELDS(COL_CONS),*,IOSTAT=IOS) CONSVALUE
  IF(IOS/=0) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"ConservationStorage_mcm","expected number")
  READ(FIELDS(COL_TOTAL),*,IOSTAT=IOS) TOTALVALUE
  IF(IOS/=0) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"TotalStorage_mcm","expected number")
  READ(FIELDS(COL_QN),*,IOSTAT=IOS) QNVALUE
  IF(IOS/=0) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"Qn_m3s","expected number")
  READ(FIELDS(COL_QF),*,IOSTAT=IOS) QFVALUE
  IF(IOS/=0) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"Qf_m3s","expected number")

  IF(LEN_TRIM(FIELDS(COL_NAME))==0) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"DamName","must not be empty")
  IF(IDVALUE<=0) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"GRAND_ID","must be positive")
  IF(IXVALUE<1 .OR. IXVALUE>NX) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"DamIX","outside map bounds")
  IF(IYVALUE<1 .OR. IYVALUE>NY) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"DamIY","outside map bounds")
  IF(.NOT.IEEE_IS_FINITE(LATVALUE) .OR. LATVALUE< -90._JPRB .OR. LATVALUE>90._JPRB) &
    CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"DamLat_deg","outside valid latitude range")
  IF(.NOT.IEEE_IS_FINITE(LONVALUE) .OR. LONVALUE< -180._JPRB .OR. LONVALUE>360._JPRB) &
    CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"DamLon_deg","outside valid longitude range")
  IF(.NOT.IEEE_IS_FINITE(AREAVALUE) .OR. AREAVALUE<=0._JPRB) &
    CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"UpArea_km2","must be finite and positive")
  IF(.NOT.IEEE_IS_FINITE(FLOODVALUE) .OR. FLOODVALUE<0._JPRB) &
    CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"FloodStorage_mcm","must be finite and nonnegative")
  IF(.NOT.IEEE_IS_FINITE(CONSVALUE) .OR. CONSVALUE<=0._JPRB) &
    CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"ConservationStorage_mcm","must be finite and positive")
  IF(.NOT.IEEE_IS_FINITE(TOTALVALUE) .OR. TOTALVALUE<=0._JPRB) &
    CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"TotalStorage_mcm","must be finite and positive")
  TOL=1.E-6_JPRB*MAX(TOTALVALUE,1._JPRB)
  IF(ABS(FLOODVALUE+CONSVALUE-TOTALVALUE)>TOL) &
    CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"TotalStorage_mcm","must equal flood plus conservation storage")
  IF(.NOT.IEEE_IS_FINITE(QNVALUE) .OR. QNVALUE<=0._JPRB) &
    CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"Qn_m3s","must be finite and positive")
  IF(.NOT.IEEE_IS_FINITE(QFVALUE) .OR. QFVALUE<QNVALUE) &
    CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"Qf_m3s","must be at least Qn_m3s")
  IF(YEARVALUE/=-99 .AND. YEARVALUE<0) &
    CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"ConstructionYear","expected year or -99")

  DO J=1,NRECORD-1
    IF(DamID(J)==IDVALUE) CALL DAMOUT_UTIL_PARAM_ERROR(IDVALUE,"GRAND_ID","duplicate identifier")
  ENDDO
  DamID(NRECORD)=IDVALUE
  DamName(NRECORD)=TRIM(FIELDS(COL_NAME))
  DamLat(NRECORD)=LATVALUE
  DamLon(NRECORD)=LONVALUE
  upreal(NRECORD)=AREAVALUE
  DamIX(NRECORD)=IXVALUE
  DamIY(NRECORD)=IYVALUE
  FldVol(NRECORD)=FLOODVALUE*1.E6_JPRB
  ConVol(NRECORD)=CONSVALUE*1.E6_JPRB
  DamTotalVol(NRECORD)=TOTALVALUE*1.E6_JPRB
  DamInputQn(NRECORD)=QNVALUE
  Qn(NRECORD)=QNVALUE
  Qf(NRECORD)=QFVALUE
  DamYear(NRECORD)=YEARVALUE
  DamStat(NRECORD)=IMIS
ENDDO
CLOSE(NDAMFILE)
WRITE(LOGNAM,*) "CMF::DAMOUT_READ_PARAMS: read valid records:",NDAM
WRITE(LOGNAM,*) "CMF::DAMOUT_READ_PARAMS: END"
END SUBROUTINE DAMOUT_UTIL_READ_PARAMS

SUBROUTINE DAMOUT_UTIL_PARSE_CSV(LINE,FIELDS,NFIELD,OK)
! Parse one CSV record while preserving quoted commas and escaped quotes.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: LINE
CHARACTER(LEN=*),INTENT(OUT) :: FIELDS(:)
INTEGER(KIND=JPIM),INTENT(OUT) :: NFIELD
LOGICAL,INTENT(OUT) :: OK
INTEGER(KIND=JPIM) :: I,POS,LINE_LENGTH
LOGICAL :: IN_QUOTE
CHARACTER(LEN=1) :: CH
!================================================
FIELDS=''
NFIELD=1
POS=0
IN_QUOTE=.FALSE.
OK=.TRUE.
LINE_LENGTH=LEN_TRIM(LINE)
I=1
DO WHILE(I<=LINE_LENGTH)
  CH=LINE(I:I)
  IF(CH==ACHAR(34))THEN
    IF(IN_QUOTE .AND. I<LINE_LENGTH .AND. LINE(I+1:I+1)==ACHAR(34))THEN
      POS=POS+1
      IF(POS>LEN(FIELDS(1)))THEN
        OK=.FALSE.
        RETURN
      ENDIF
      FIELDS(NFIELD)(POS:POS)=ACHAR(34)
      I=I+1
    ELSE
      IN_QUOTE=.NOT.IN_QUOTE
    ENDIF
  ELSEIF(CH==',' .AND. .NOT.IN_QUOTE)THEN
    NFIELD=NFIELD+1
    IF(NFIELD>SIZE(FIELDS))THEN
      OK=.FALSE.
      RETURN
    ENDIF
    POS=0
  ELSEIF(CH/=ACHAR(13))THEN
    POS=POS+1
    IF(POS>LEN(FIELDS(NFIELD)))THEN
      OK=.FALSE.
      RETURN
    ENDIF
    FIELDS(NFIELD)(POS:POS)=CH
  ENDIF
  I=I+1
ENDDO
IF(IN_QUOTE) OK=.FALSE.
END SUBROUTINE DAMOUT_UTIL_PARSE_CSV

SUBROUTINE DAMOUT_UTIL_NORMALIZE_HEADER(FIELD,HEADER)
! Trim and uppercase a CSV header for case-insensitive lookup.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: FIELD
CHARACTER(LEN=*),INTENT(OUT) :: HEADER
INTEGER(KIND=JPIM) :: I,C
!================================================
HEADER=TRIM(ADJUSTL(FIELD))
DO I=1,LEN_TRIM(HEADER)
  C=IACHAR(HEADER(I:I))
  IF(C>=97 .AND. C<=122) HEADER(I:I)=ACHAR(C-32)
ENDDO
END SUBROUTINE DAMOUT_UTIL_NORMALIZE_HEADER

SUBROUTINE DAMOUT_UTIL_PARAM_ERROR(RECORD_ID,FIELD,MESSAGE)
! Report a parameter-record error with its source field and stop.
IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: RECORD_ID
CHARACTER(LEN=*),INTENT(IN) :: FIELD,MESSAGE
!================================================
WRITE(LOGNAM,*) "ERROR [CMF_DAMOUT_READ_PARAMS]: record/ID ",RECORD_ID, &
  " field ",TRIM(FIELD),": ",TRIM(MESSAGE)
STOP 1
END SUBROUTINE DAMOUT_UTIL_PARAM_ERROR

!####################################################################

!*** Active-reservoir classification and routing masks

SUBROUTINE DAMOUT_UTIL_REBUILD_ACTIVE_MAP
! Rebuild I1DAM routing classes and I2MASK values for active reservoir cells.
IMPLICIT NONE
INTEGER(KIND=JPIM) :: ISEQ,JSEQ,ID
!================================================
! I1DAM: 1/11 marks dam cells; 10 marks an upstream cell routed to a dam.
! I2MASK: 2 retains dam cells, 1 marks upstream cells, and 0 clears stale marks.
DO ISEQ=1,NSEQALL
  IF(I1DAM(ISEQ)>0) I2MASK(ISEQ,1)=0
ENDDO
I1DAM=0
DO ID=1,NDAM
  IF(DamSeq(ID)<=0 .OR. DamStat(ID)<=0) CYCLE
  I1DAM(DamSeq(ID))=1
  I2MASK(DamSeq(ID),1)=2
ENDDO
DO ISEQ=1,NSEQALL
  IF(I1DAM(ISEQ)<=0 .AND. I1NEXT(ISEQ)>0)THEN
    JSEQ=I1NEXT(ISEQ)
    IF(I1DAM(JSEQ)==1 .OR. I1DAM(JSEQ)==11)THEN
      I1DAM(ISEQ)=10
      I2MASK(ISEQ,1)=1
    ENDIF
  ENDIF
  IF(I1DAM(ISEQ)==1 .AND. I1NEXT(ISEQ)>0)THEN
    JSEQ=I1NEXT(ISEQ)
    IF(I1DAM(JSEQ)==1 .OR. I1DAM(JSEQ)==11)THEN
      I1DAM(ISEQ)=11
      I2MASK(ISEQ,1)=2
    ENDIF
  ENDIF
ENDDO
END SUBROUTINE DAMOUT_UTIL_REBUILD_ACTIVE_MAP

SUBROUTINE DAMOUT_UTIL_SUPPRESS_ACTIVE_BIFURCATIONS
! Disable bifurcation paths touching active reservoirs, which have one controlled outlet.
IMPLICIT NONE
INTEGER(KIND=JPIM) :: IPTH,ISEQP,JSEQP,ILEV
!================================================
IF(.NOT.LPTHOUT) RETURN
DO IPTH=1,NPTHOUT
  ISEQP=PTH_UPST(IPTH)
  JSEQP=PTH_DOWN(IPTH)
  IF(ISEQP<=0 .OR. JSEQP<=0) CYCLE
  IF(I1DAM(ISEQP)>0 .OR. I1DAM(JSEQP)>0)THEN
    DO ILEV=1,NPTHLEV
      PTH_ELV(IPTH,ILEV)=1.E20
    ENDDO
  ENDIF
ENDDO
END SUBROUTINE DAMOUT_UTIL_SUPPRESS_ACTIVE_BIFURCATIONS

!####################################################################

!*** Reservoir diagnostic output: CSV and shared helpers

SUBROUTINE DAMOUT_UTIL_OUTPUT_INIT
! Create stable metadata and initialize the configured CSV or NetCDF diagnostics.
IMPLICIT NONE
INTEGER(KIND=JPIM) :: UNIT, IOS, ID
CHARACTER(LEN=512) :: PATH, OUTDIR
!================================================
!*** 1. Enforce the existing serial-only and CSV-layout constraints.
IF(REGIONALL>1)THEN
  WRITE(LOGNAM,*) "ERROR [DAMOUT_OUTPUT_INIT]: reservoir CSV/NetCDF diagnostics are not supported with MPI."
  STOP 1
ENDIF
IF(LDAMCSV)THEN
  IF(TRIM(CDAMCSV_LAYOUT)/="COMBINED" .AND. TRIM(CDAMCSV_LAYOUT)/="SEPARATE")THEN
    WRITE(LOGNAM,*) "ERROR [DAMOUT_OUTPUT_INIT]: CDAMCSV_LAYOUT must be COMBINED or SEPARATE."
    STOP 1
  ENDIF
  IF(TRIM(CDAMCSV_LAYOUT)=="COMBINED" .AND. 1+5*NDAM>16384)THEN
    WRITE(LOGNAM,*) "ERROR [DAMOUT_OUTPUT_INIT]: COMBINED CSV exceeds Excel's 16,384-column limit; use SEPARATE."
    STOP 1
  ENDIF
ENDIF
!*** 2. Create the static index and initialize the requested time series.
OUTDIR=TRIM(CDAMOUTDIR)
IF(LEN_TRIM(OUTDIR)==0) OUTDIR="./"
IF(OUTDIR(LEN_TRIM(OUTDIR):LEN_TRIM(OUTDIR))/="/") OUTDIR=TRIM(OUTDIR)//"/"
PATH=TRIM(OUTDIR)//"reservoir_info.csv"
IF(LDAMCSV)THEN
  UNIT=INQUIRE_FID()
  OPEN(UNIT,FILE=TRIM(PATH),STATUS="REPLACE",ACTION="WRITE",IOSTAT=IOS)
  IF(IOS/=0) CALL DAMOUT_UTIL_OUTPUT_ERROR("cannot create "//TRIM(PATH))
  WRITE(UNIT,'(A)') &
    "GRAND_ID,DamName,DamLat_deg,DamLon_deg,DamIX,DamIY,UpArea_km2,"// &
    "FloodStorage_mcm,ConservationStorage_mcm,TotalStorage_mcm,Qn_input_m3s,"// &
    "Qn_effective_m3s,Qf_m3s,ConstructionYear,map_operable"
  DO ID=1,NDAM
    CALL DAMOUT_UTIL_WRITE_STATIC_ROW(UNIT,ID)
  ENDDO
  CLOSE(UNIT)
  CALL DAMOUT_UTIL_CSV_INIT_FILES(OUTDIR)
ENDIF
IF(LDAMCDF) CALL DAMOUT_UTIL_NETCDF_CREATE(TRIM(OUTDIR)//"reservoir.nc")
WRITE(LOGNAM,*) "CMF::DAMOUT: initialized reservoir diagnostics in ",TRIM(OUTDIR)
END SUBROUTINE DAMOUT_UTIL_OUTPUT_INIT

SUBROUTINE DAMOUT_UTIL_WRITE_STATIC_ROW(UNIT,ID)
! Write one reservoir metadata row to the static CSV index.
IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: UNIT,ID
CHARACTER(LEN=512) :: QUOTED_NAME
INTEGER(KIND=JPIM) :: OPERABLE
!================================================
QUOTED_NAME=DAMOUT_UTIL_CSV_QUOTE(TRIM(DamName(ID)))
OPERABLE=0
IF(DamSeq(ID)>0) OPERABLE=1
WRITE(UNIT,'(I0,",",A,",",ES24.16E3,",",ES24.16E3,",",I0,",",I0,",", &
  &ES24.16E3,",",ES24.16E3,",",ES24.16E3,",",ES24.16E3,",",ES24.16E3,",", &
  &ES24.16E3,",",ES24.16E3,",",I0,",",I0)') &
  DamID(ID),TRIM(QUOTED_NAME),DamLat(ID),DamLon(ID),DamIX(ID),DamIY(ID),upreal(ID), &
  FldVol(ID)*1.E-6_JPRB,ConVol(ID)*1.E-6_JPRB,DamTotalVol(ID)*1.E-6_JPRB, &
  DamInputQn(ID),Qn(ID),Qf(ID),DamYear(ID),OPERABLE
END SUBROUTINE DAMOUT_UTIL_WRITE_STATIC_ROW

FUNCTION DAMOUT_UTIL_CSV_QUOTE(TEXT) RESULT(QUOTED)
! Quote a reservoir name using the existing CSV escaping convention.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: TEXT
CHARACTER(LEN=512) :: QUOTED
INTEGER(KIND=JPIM) :: I,POS
!================================================
QUOTED='"'
POS=1
DO I=1,LEN_TRIM(TEXT)
  POS=POS+1
  IF(TEXT(I:I)=='"')THEN
    QUOTED(POS:POS+1)='""'
    POS=POS+1
  ELSE
    QUOTED(POS:POS)=TEXT(I:I)
  ENDIF
ENDDO
POS=POS+1
QUOTED(POS:POS)='"'
END FUNCTION DAMOUT_UTIL_CSV_QUOTE


SUBROUTINE DAMOUT_UTIL_CSV_INIT_FILES(OUTDIR)
! Create headers for the selected combined or separate CSV layout.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: OUTDIR
INTEGER(KIND=JPIM) :: UNIT,IOS,ID,J
CHARACTER(LEN=24),PARAMETER :: VARNAME(5)=[CHARACTER(LEN=24) :: 'damsto','daminf','damout','physin','damact']
CHARACTER(LEN=512) :: PATH,COL
!================================================
IF(TRIM(CDAMCSV_LAYOUT)=="COMBINED")THEN
  PATH=TRIM(OUTDIR)//"reservoir_combined.csv"
  UNIT=INQUIRE_FID()
  OPEN(UNIT,FILE=TRIM(PATH),STATUS="REPLACE",ACTION="WRITE",IOSTAT=IOS)
  IF(IOS/=0) CALL DAMOUT_UTIL_OUTPUT_ERROR("cannot create "//TRIM(PATH))
  WRITE(UNIT,'(A)',ADVANCE='NO') "datetime"
  DO ID=1,NDAM
    DO J=1,5
      WRITE(COL,'(I0,"_",A)') DamID(ID),TRIM(VARNAME(J))
      WRITE(UNIT,'(",",A)',ADVANCE='NO') TRIM(COL)
    ENDDO
  ENDDO
  WRITE(UNIT,*)
  CLOSE(UNIT)
ELSE
  DO J=1,5
    PATH=TRIM(OUTDIR)//"reservoir_"//TRIM(VARNAME(J))//".csv"
    UNIT=INQUIRE_FID()
    OPEN(UNIT,FILE=TRIM(PATH),STATUS="REPLACE",ACTION="WRITE",IOSTAT=IOS)
    IF(IOS/=0) CALL DAMOUT_UTIL_OUTPUT_ERROR("cannot create "//TRIM(PATH))
    WRITE(UNIT,'(A)',ADVANCE='NO') "datetime"
    DO ID=1,NDAM
      WRITE(UNIT,'(",",I0)',ADVANCE='NO') DamID(ID)
    ENDDO
    WRITE(UNIT,*)
    CLOSE(UNIT)
  ENDDO
ENDIF
END SUBROUTINE DAMOUT_UTIL_CSV_INIT_FILES

SUBROUTINE DAMOUT_UTIL_WRITE_VALUES
! Assemble storage snapshots and interval-integrated inflow for the current output interval.
IMPLICIT NONE
INTEGER(KIND=JPIM) :: ID,ISEQ
REAL(KIND=JPRB),ALLOCATABLE :: STO(:),INF(:),REL(:),PHYS(:)
INTEGER(KIND=JPIM),ALLOCATABLE :: ACT(:)
ALLOCATE(STO(NDAM),INF(NDAM),REL(NDAM),PHYS(NDAM),ACT(NDAM))
STO=1.E20_JPRB
INF=1.E20_JPRB
REL=1.E20_JPRB
PHYS=1.E20_JPRB
ACT=-9999
DO ID=1,NDAM
  IF(DamSeq(ID)<=0) CYCLE
  ! IMIS identifies unavailable map cells; zero marks a known but inactive reservoir.
  IF(DamStat(ID)<=0)THEN
    ACT(ID)=0
    CYCLE
  ENDIF
  ISEQ=DamSeq(ID)
  ACT(ID)=1
  STO(ID)=REAL(P2DAMSTO(ISEQ,1),KIND=JPRB)
  INF(ID)=D2DAMINF_oAVG(ISEQ,1)
  REL(ID)=D2RIVOUT_oAVG(ISEQ,1)+D2FLDOUT_oAVG(ISEQ,1)
  ! Convert accumulated physical volume to the interval-mean rate written with diagnostics.
  IF(NADD_out>0._JPRB) PHYS(ID)=REAL(DamPhysicalInflowSum(ID)/REAL(NADD_out,KIND=JPRD),KIND=JPRB)
ENDDO
IF(LDAMCSV) CALL DAMOUT_UTIL_CSV_WRITE(STO,INF,REL,PHYS,ACT)
IF(LDAMCDF) CALL DAMOUT_UTIL_NETCDF_WRITE(STO,INF,REL,PHYS,ACT)
DEALLOCATE(STO,INF,REL,PHYS,ACT)
END SUBROUTINE DAMOUT_UTIL_WRITE_VALUES

SUBROUTINE DAMOUT_UTIL_CSV_WRITE(STO,INF,REL,PHYS,ACT)
! Append one timestamp of reservoir snapshots and interval-mean fluxes.
IMPLICIT NONE
REAL(KIND=JPRB),INTENT(IN) :: STO(:),INF(:),REL(:),PHYS(:)
INTEGER(KIND=JPIM),INTENT(IN) :: ACT(:)
INTEGER(KIND=JPIM) :: UNIT,IOS,J,ID
CHARACTER(LEN=512) :: OUTDIR,PATH
CHARACTER(LEN=32) :: TIMESTAMP
CHARACTER(LEN=32),PARAMETER :: VARNAME(5)=[CHARACTER(LEN=32) :: 'damsto','daminf','damout','physin','damact']
REAL(KIND=JPRB) :: VALUE
OUTDIR=TRIM(CDAMOUTDIR)
IF(LEN_TRIM(OUTDIR)==0) OUTDIR="./"
IF(OUTDIR(LEN_TRIM(OUTDIR):LEN_TRIM(OUTDIR))/="/") OUTDIR=TRIM(OUTDIR)//"/"
WRITE(TIMESTAMP,'(I4.4,"-",I2.2,"-",I2.2,"T",I2.2,":",I2.2,":00")') &
  JYYYYMMDD/10000,MOD(JYYYYMMDD/100,100),MOD(JYYYYMMDD,100),JHHMM/100,MOD(JHHMM,100)
IF(TRIM(CDAMCSV_LAYOUT)=="COMBINED")THEN
  PATH=TRIM(OUTDIR)//"reservoir_combined.csv"
  UNIT=INQUIRE_FID()
  OPEN(UNIT,FILE=TRIM(PATH),STATUS="OLD",POSITION="APPEND",ACTION="WRITE",IOSTAT=IOS)
  IF(IOS/=0) CALL DAMOUT_UTIL_OUTPUT_ERROR("cannot append "//TRIM(PATH))
  WRITE(UNIT,'(A)',ADVANCE='NO') TRIM(TIMESTAMP)
  DO ID=1,NDAM
    WRITE(UNIT,'(",",ES24.16E3,",",ES24.16E3,",",ES24.16E3,",",ES24.16E3,",",I0)',ADVANCE='NO') &
      STO(ID),INF(ID),REL(ID),PHYS(ID),ACT(ID)
  ENDDO
  WRITE(UNIT,*)
  CLOSE(UNIT)
ELSE
  DO J=1,5
    PATH=TRIM(OUTDIR)//"reservoir_"//TRIM(VARNAME(J))//".csv"
    UNIT=INQUIRE_FID()
    OPEN(UNIT,FILE=TRIM(PATH),STATUS="OLD",POSITION="APPEND",ACTION="WRITE",IOSTAT=IOS)
    IF(IOS/=0) CALL DAMOUT_UTIL_OUTPUT_ERROR("cannot append "//TRIM(PATH))
    WRITE(UNIT,'(A)',ADVANCE='NO') TRIM(TIMESTAMP)
    DO ID=1,NDAM
      SELECT CASE(J)
      CASE(1)
      VALUE=STO(ID)
      CASE(2)
      VALUE=INF(ID)
      CASE(3)
      VALUE=REL(ID)
      CASE(4)
      VALUE=PHYS(ID)
      END SELECT
      IF(J==5)THEN
        WRITE(UNIT,'(",",I0)',ADVANCE='NO') ACT(ID)
      ELSE
        WRITE(UNIT,'(",",ES24.16E3)',ADVANCE='NO') VALUE
      ENDIF
    ENDDO
    WRITE(UNIT,*)
    CLOSE(UNIT)
  ENDDO
ENDIF
END SUBROUTINE DAMOUT_UTIL_CSV_WRITE

SUBROUTINE DAMOUT_UTIL_OUTPUT_ERROR(MESSAGE)
! Report a reservoir-diagnostic output error and stop.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: MESSAGE
WRITE(LOGNAM,*) "ERROR [CMF_DAMOUT_OUTPUT]: ",TRIM(MESSAGE)
STOP 1
END SUBROUTINE DAMOUT_UTIL_OUTPUT_ERROR

!####################################################################

!*** Reservoir diagnostic output: NetCDF

SUBROUTINE DAMOUT_UTIL_NETCDF_CREATE(PATH)
! Define reservoir and time dimensions, metadata, interval bounds, and diagnostic variables.
USE NETCDF

IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: PATH
INTEGER(KIND=JPIM) :: NCID,DIM_DAM,TIMEID,BOUNDSID,STRID,VARID,I
INTEGER(KIND=JPIM) :: ID_VALUES(NDAM),IX_VALUES(NDAM),IY_VALUES(NDAM),YEAR_VALUES(NDAM),OPERABLE(NDAM)
CHARACTER(LEN=1) :: NAME_VALUES(256,NDAM)
REAL(KIND=JPRD) :: LAT(NDAM),LON(NDAM),UPAREA(NDAM),FLOOD(NDAM),CONS(NDAM),TOTAL(NDAM),QNIN(NDAM),QNEFF(NDAM),QFVAL(NDAM)
CHARACTER(LEN=64) :: TIME_UNITS
CALL DAMOUT_UTIL_NC_CHECK(NF90_CREATE(PATH,NF90_NETCDF4+NF90_CLOBBER,NCID),"create file")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_DIM(NCID,"reservoir",NDAM,DIM_DAM),"define reservoir dimension")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_DIM(NCID,"time",NF90_UNLIMITED,TIMEID),"define time dimension")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_DIM(NCID,"bounds",2,BOUNDSID),"define time bounds dimension")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_DIM(NCID,"name_strlen",256,STRID),"define name dimension")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,NF90_GLOBAL,"Conventions","CF-1.8"),"write global conventions")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"grand_id",NF90_INT,(/DIM_DAM/),VARID),"define grand_id")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"long_name","stable GRanD reservoir identifier"),"attribute grand_id")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"name",NF90_CHAR,(/STRID,DIM_DAM/),VARID),"define reservoir name")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"long_name","reservoir name"),"attribute reservoir name")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"latitude",NF90_DOUBLE,(/DIM_DAM/),VARID),"define latitude")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units","degrees_north"),"attribute latitude")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"longitude",NF90_DOUBLE,(/DIM_DAM/),VARID),"define longitude")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units","degrees_east"),"attribute longitude")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"dam_ix",NF90_INT,(/DIM_DAM/),VARID),"define map x")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"long_name","one-based CaMa-Flood map column index"),"attribute map x")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units","1"),"units map x")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"dam_iy",NF90_INT,(/DIM_DAM/),VARID),"define map y")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"long_name","one-based CaMa-Flood map row index"),"attribute map y")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units","1"),"units map y")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"uparea",NF90_DOUBLE,(/DIM_DAM/),VARID),"define upstream area")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units","km2"),"attribute upstream area")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"flood_storage_capacity",NF90_DOUBLE,(/DIM_DAM/),VARID),"define flood capacity")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units","m3"),"attribute flood capacity")
CALL DAMOUT_UTIL_NC_CHECK( &
  NF90_DEF_VAR(NCID,"conservation_storage_capacity",NF90_DOUBLE,(/DIM_DAM/),VARID), &
  "define conservation capacity")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units","m3"),"attribute conservation capacity")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"total_storage_capacity",NF90_DOUBLE,(/DIM_DAM/),VARID),"define total capacity")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units","m3"),"attribute total capacity")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"qn_input",NF90_DOUBLE,(/DIM_DAM/),VARID),"define input Qn")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units","m3 s-1"),"attribute input Qn")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"qn_effective",NF90_DOUBLE,(/DIM_DAM/),VARID),"define effective Qn")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units","m3 s-1"),"attribute effective Qn")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"qf",NF90_DOUBLE,(/DIM_DAM/),VARID),"define Qf")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units","m3 s-1"),"attribute Qf")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"construction_year",NF90_INT,(/DIM_DAM/),VARID),"define construction year")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"missing_value",-99),"attribute construction year")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"map_operable",NF90_INT,(/DIM_DAM/),VARID),"define map operability")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"flag_values",(/0,1/)),"attribute map operability")
CALL DAMOUT_UTIL_NC_CHECK( &
  NF90_PUT_ATT(NCID,VARID,"flag_meanings","no_downstream_or_outside local_operable"), &
  "attribute map operability meanings")
! Static reservoir metadata uses the reservoir dimension; diagnostics use reservoir × time.
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"time",NF90_DOUBLE,(/TIMEID/),VARID),"define time")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"standard_name","time"),"attribute time")
WRITE(TIME_UNITS,'("seconds since ",I4.4,"-01-01 00:00:00")') ISYYYY
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units",TRIM(TIME_UNITS)),"attribute time units")
IF(LLEAPYR)THEN
  CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"calendar","gregorian"),"attribute calendar")
ELSE
  CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"calendar","365_day"),"attribute calendar")
ENDIF
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"bounds","time_bounds"),"attribute time bounds")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"time_bounds",NF90_DOUBLE,(/BOUNDSID,TIMEID/),VARID),"define time bounds")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"damsto",NF90_FLOAT,(/DIM_DAM,TIMEID/),VARID),"define damsto")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"long_name","reservoir storage snapshot at time"),"attribute damsto")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units","m3"),"units damsto")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"_FillValue",1.E20_JPRB),"fill damsto")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"daminf",NF90_FLOAT,(/DIM_DAM,TIMEID/),VARID),"define daminf")
CALL DAMOUT_UTIL_NC_CHECK( &
  NF90_PUT_ATT(NCID,VARID,"long_name","operation-scheme inflow rate averaged over the output interval"), &
  "attribute daminf")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units","m3 s-1"),"units daminf")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"_FillValue",1.E20_JPRB),"fill daminf")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"cell_methods","time: mean within time_bounds"),"cell methods daminf")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"damout",NF90_FLOAT,(/DIM_DAM,TIMEID/),VARID),"define damout")
CALL DAMOUT_UTIL_NC_CHECK( &
  NF90_PUT_ATT(NCID,VARID,"long_name","reservoir release rate averaged over the output interval"), &
  "attribute damout")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units","m3 s-1"),"units damout")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"_FillValue",1.E20_JPRB),"fill damout")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"cell_methods","time: mean within time_bounds"),"cell methods damout")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"physin",NF90_FLOAT,(/DIM_DAM,TIMEID/),VARID),"define physin")
CALL DAMOUT_UTIL_NC_CHECK( &
  NF90_PUT_ATT(NCID,VARID,"long_name","physical water-balance inflow rate averaged over the output interval"), &
  "attribute physin")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"units","m3 s-1"),"units physin")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"_FillValue",1.E20_JPRB),"fill physin")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"cell_methods","time: mean within time_bounds"),"cell methods physin")
CALL DAMOUT_UTIL_NC_CHECK(NF90_DEF_VAR(NCID,"damact",NF90_INT,(/DIM_DAM,TIMEID/),VARID),"define activation status")
CALL DAMOUT_UTIL_NC_CHECK( &
  NF90_PUT_ATT(NCID,VARID,"long_name","reservoir operation activation status"), &
  "attribute activation status")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"_FillValue",-9999),"fill activation status")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"flag_values",(/0,1/)),"attribute activation values")
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_ATT(NCID,VARID,"flag_meanings","inactive active"),"attribute activation meanings")
CALL DAMOUT_UTIL_NC_CHECK( &
  NF90_PUT_ATT(NCID,NF90_GLOBAL,"daminf_definition", &
  "Flow estimate used by the operation scheme; not physical water-balance inflow."), &
  "attribute daminf definition")
CALL DAMOUT_UTIL_NC_CHECK( &
  NF90_PUT_ATT(NCID,NF90_GLOBAL,"physin_definition", &
  "Physical inflow from river, floodplain, and local runoff used in the reservoir water balance."), &
  "attribute physin definition")
CALL DAMOUT_UTIL_NC_CHECK(NF90_ENDDEF(NCID),"end definition")
DO I=1,NDAM
  ID_VALUES(I)=DamID(I)
  IX_VALUES(I)=DamIX(I)
  IY_VALUES(I)=DamIY(I)
  YEAR_VALUES(I)=DamYear(I)
  OPERABLE(I)=0
  IF(DamSeq(I)>0) OPERABLE(I)=1
  LAT(I)=DamLat(I)
  LON(I)=DamLon(I)
  UPAREA(I)=upreal(I)
  FLOOD(I)=FldVol(I)
  CONS(I)=ConVol(I)
  TOTAL(I)=DamTotalVol(I)
  QNIN(I)=DamInputQn(I)
  QNEFF(I)=Qn(I)
  QFVAL(I)=Qf(I)
  NAME_VALUES(:,I)=' '
  DO VARID=1,LEN_TRIM(DamName(I))
    NAME_VALUES(VARID,I)=DamName(I)(VARID:VARID)
  ENDDO
ENDDO
CALL DAMOUT_UTIL_NC_PUT_STATIC_INT(NCID,"grand_id",ID_VALUES)
CALL DAMOUT_UTIL_NC_PUT_STATIC_CHAR(NCID,"name",NAME_VALUES)
CALL DAMOUT_UTIL_NC_PUT_STATIC_REAL(NCID,"latitude",LAT)
CALL DAMOUT_UTIL_NC_PUT_STATIC_REAL(NCID,"longitude",LON)
CALL DAMOUT_UTIL_NC_PUT_STATIC_INT(NCID,"dam_ix",IX_VALUES)
CALL DAMOUT_UTIL_NC_PUT_STATIC_INT(NCID,"dam_iy",IY_VALUES)
CALL DAMOUT_UTIL_NC_PUT_STATIC_REAL(NCID,"uparea",UPAREA)
CALL DAMOUT_UTIL_NC_PUT_STATIC_REAL(NCID,"flood_storage_capacity",FLOOD)
CALL DAMOUT_UTIL_NC_PUT_STATIC_REAL(NCID,"conservation_storage_capacity",CONS)
CALL DAMOUT_UTIL_NC_PUT_STATIC_REAL(NCID,"total_storage_capacity",TOTAL)
CALL DAMOUT_UTIL_NC_PUT_STATIC_REAL(NCID,"qn_input",QNIN)
CALL DAMOUT_UTIL_NC_PUT_STATIC_REAL(NCID,"qn_effective",QNEFF)
CALL DAMOUT_UTIL_NC_PUT_STATIC_REAL(NCID,"qf",QFVAL)
CALL DAMOUT_UTIL_NC_PUT_STATIC_INT(NCID,"construction_year",YEAR_VALUES)
CALL DAMOUT_UTIL_NC_PUT_STATIC_INT(NCID,"map_operable",OPERABLE)
CALL DAMOUT_UTIL_NC_CHECK(NF90_CLOSE(NCID),"close file")
END SUBROUTINE DAMOUT_UTIL_NETCDF_CREATE

SUBROUTINE DAMOUT_UTIL_NC_PUT_STATIC_INT(NCID,NAME,VALUES)
! Write a static integer reservoir-coordinate variable.
USE NETCDF

IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: NCID
CHARACTER(LEN=*),INTENT(IN) :: NAME
INTEGER(KIND=JPIM),INTENT(IN) :: VALUES(:)
INTEGER(KIND=JPIM) :: VARID,IOS
IOS=NF90_INQ_VARID(NCID,TRIM(NAME),VARID)
CALL DAMOUT_UTIL_NC_CHECK(IOS,"find "//TRIM(NAME))
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_VAR(NCID,VARID,VALUES),"write "//TRIM(NAME))
END SUBROUTINE DAMOUT_UTIL_NC_PUT_STATIC_INT

SUBROUTINE DAMOUT_UTIL_NC_PUT_STATIC_REAL(NCID,NAME,VALUES)
! Write a static real-valued reservoir-coordinate variable.
USE NETCDF

IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: NCID
CHARACTER(LEN=*),INTENT(IN) :: NAME
REAL(KIND=JPRD),INTENT(IN) :: VALUES(:)
INTEGER(KIND=JPIM) :: VARID
CALL DAMOUT_UTIL_NC_CHECK(NF90_INQ_VARID(NCID,TRIM(NAME),VARID),"find "//TRIM(NAME))
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_VAR(NCID,VARID,VALUES),"write "//TRIM(NAME))
END SUBROUTINE DAMOUT_UTIL_NC_PUT_STATIC_REAL

SUBROUTINE DAMOUT_UTIL_NC_PUT_STATIC_CHAR(NCID,NAME,VALUES)
! Write static character metadata for each reservoir.
USE NETCDF

IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: NCID
CHARACTER(LEN=*),INTENT(IN) :: NAME
CHARACTER(LEN=1),INTENT(IN) :: VALUES(:,:)
INTEGER(KIND=JPIM) :: VARID,START(2),COUNT(2)
CALL DAMOUT_UTIL_NC_CHECK(NF90_INQ_VARID(NCID,TRIM(NAME),VARID),"find "//TRIM(NAME))
START=(/1,1/)
COUNT=SHAPE(VALUES)
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_VAR(NCID,VARID,VALUES,START,COUNT),"write "//TRIM(NAME))
END SUBROUTINE DAMOUT_UTIL_NC_PUT_STATIC_CHAR

SUBROUTINE DAMOUT_UTIL_NETCDF_WRITE(STO,INF,REL,PHYS,ACT)
! Append storage snapshots, interval-mean fluxes, and their time bounds.
USE NETCDF

IMPLICIT NONE
REAL(KIND=JPRB),INTENT(IN) :: STO(:),INF(:),REL(:),PHYS(:)
INTEGER(KIND=JPIM),INTENT(IN) :: ACT(:)
INTEGER(KIND=JPIM) :: NCID,IOS,TIMEID,NREC,REC
INTEGER(KIND=JPIM) :: START2(2),COUNT2(2),START1(1)
REAL(KIND=JPRB) :: STO2(NDAM,1),INF2(NDAM,1),REL2(NDAM,1),PHYS2(NDAM,1)
INTEGER(KIND=JPIM) :: ACT2(NDAM,1)
REAL(KIND=JPRD) :: TVAL,BOUNDS(2,1),ENDSEC
CHARACTER(LEN=512) :: PATH
PATH=TRIM(CDAMOUTDIR)
IF(LEN_TRIM(PATH)==0) PATH="./"
IF(PATH(LEN_TRIM(PATH):LEN_TRIM(PATH))/="/") PATH=TRIM(PATH)//"/"
PATH=TRIM(PATH)//"reservoir.nc"
IOS=NF90_OPEN(TRIM(PATH),NF90_WRITE,NCID)
CALL DAMOUT_UTIL_NC_CHECK(IOS,"open "//TRIM(PATH))
CALL DAMOUT_UTIL_NC_CHECK(NF90_INQ_DIMID(NCID,"time",TIMEID),"find time dimension")
CALL DAMOUT_UTIL_NC_CHECK(NF90_INQUIRE_DIMENSION(NCID,TIMEID,LEN=NREC),"read time length")
REC=NREC+1
! Labels denote the interval end; bounds retain the elapsed model seconds for this interval.
ENDSEC=REAL(DATE2MIN(JYYYYMMDD,JHHMM)-DATE2MIN(ISYYYY*10000+101,0),KIND=JPRD)*60._JPRD
TVAL=ENDSEC
BOUNDS(1,1)=ENDSEC-REAL(NADD_out,KIND=JPRD)
BOUNDS(2,1)=ENDSEC
STO2(:,1)=STO
INF2(:,1)=INF
REL2(:,1)=REL
PHYS2(:,1)=PHYS
ACT2(:,1)=ACT
START1=REC
START2=(/1,REC/)
COUNT2=(/NDAM,1/)
CALL DAMOUT_UTIL_NC_PUT_RECORD_R8(NCID,"time",START1,TVAL)
CALL DAMOUT_UTIL_NC_PUT_RECORD_R8_2D(NCID,"time_bounds",START2,BOUNDS)
CALL DAMOUT_UTIL_NC_PUT_RECORD_R4_2D(NCID,"damsto",START2,STO2)
CALL DAMOUT_UTIL_NC_PUT_RECORD_R4_2D(NCID,"daminf",START2,INF2)
CALL DAMOUT_UTIL_NC_PUT_RECORD_R4_2D(NCID,"damout",START2,REL2)
CALL DAMOUT_UTIL_NC_PUT_RECORD_R4_2D(NCID,"physin",START2,PHYS2)
CALL DAMOUT_UTIL_NC_PUT_RECORD_INT_2D(NCID,"damact",START2,ACT2)
CALL DAMOUT_UTIL_NC_CHECK(NF90_CLOSE(NCID),"close time series")
END SUBROUTINE DAMOUT_UTIL_NETCDF_WRITE

SUBROUTINE DAMOUT_UTIL_NC_PUT_RECORD_R8(NCID,NAME,START,VALUE)
! Write one double-precision static or time-coordinate value.
USE NETCDF

IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: NCID,START(:)
CHARACTER(LEN=*),INTENT(IN) :: NAME
REAL(KIND=JPRD),INTENT(IN) :: VALUE
INTEGER(KIND=JPIM) :: VARID
CALL DAMOUT_UTIL_NC_CHECK(NF90_INQ_VARID(NCID,TRIM(NAME),VARID),"find "//TRIM(NAME))
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_VAR(NCID,VARID,VALUE,START),"write "//TRIM(NAME))
END SUBROUTINE DAMOUT_UTIL_NC_PUT_RECORD_R8

SUBROUTINE DAMOUT_UTIL_NC_PUT_RECORD_R8_2D(NCID,NAME,START,VALUES)
! Write one double-precision reservoir/time record slice.
USE NETCDF

IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: NCID,START(:)
CHARACTER(LEN=*),INTENT(IN) :: NAME
REAL(KIND=JPRD),INTENT(IN) :: VALUES(:,:)
INTEGER(KIND=JPIM) :: VARID
CALL DAMOUT_UTIL_NC_CHECK(NF90_INQ_VARID(NCID,TRIM(NAME),VARID),"find "//TRIM(NAME))
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_VAR(NCID,VARID,VALUES,START),"write "//TRIM(NAME))
END SUBROUTINE DAMOUT_UTIL_NC_PUT_RECORD_R8_2D

SUBROUTINE DAMOUT_UTIL_NC_PUT_RECORD_R4_2D(NCID,NAME,START,VALUES)
! Write one single-precision reservoir/time record slice.
USE NETCDF

IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: NCID,START(:)
CHARACTER(LEN=*),INTENT(IN) :: NAME
REAL(KIND=JPRB),INTENT(IN) :: VALUES(:,:)
INTEGER(KIND=JPIM) :: VARID
CALL DAMOUT_UTIL_NC_CHECK(NF90_INQ_VARID(NCID,TRIM(NAME),VARID),"find "//TRIM(NAME))
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_VAR(NCID,VARID,VALUES,START),"write "//TRIM(NAME))
END SUBROUTINE DAMOUT_UTIL_NC_PUT_RECORD_R4_2D

SUBROUTINE DAMOUT_UTIL_NC_PUT_RECORD_INT_2D(NCID,NAME,START,VALUES)
! Write one integer reservoir/time record slice.
USE NETCDF

IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: NCID,START(:),VALUES(:,:)
CHARACTER(LEN=*),INTENT(IN) :: NAME
INTEGER(KIND=JPIM) :: VARID
CALL DAMOUT_UTIL_NC_CHECK(NF90_INQ_VARID(NCID,TRIM(NAME),VARID),"find "//TRIM(NAME))
CALL DAMOUT_UTIL_NC_CHECK(NF90_PUT_VAR(NCID,VARID,VALUES,START),"write "//TRIM(NAME))
END SUBROUTINE DAMOUT_UTIL_NC_PUT_RECORD_INT_2D

SUBROUTINE DAMOUT_UTIL_NC_CHECK(IOS,CONTEXT)
! Convert a NetCDF status code into the module fatal-error convention.
USE NETCDF

IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: IOS
CHARACTER(LEN=*),INTENT(IN) :: CONTEXT
IF(IOS==NF90_NOERR) RETURN
WRITE(LOGNAM,*) "ERROR [CMF_DAMOUT_NETCDF]: ",TRIM(CONTEXT),": ",TRIM(NF90_STRERROR(IOS))
STOP 1
END SUBROUTINE DAMOUT_UTIL_NC_CHECK

END MODULE CMF_EXT_DAMOUT_MOD
