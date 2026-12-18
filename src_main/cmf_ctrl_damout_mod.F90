MODULE CMF_CTRL_DAMOUT_MOD
!==========================================================
!* PURPOSE: CaMa-Flood reservoir operation scheme (under development)
!
! (C) R. Hanazaki & D.Yamazaki (U-Tokyo)  Feb 2020
!
!* CONTAINS:
! -- CMF_DEM_NMLIST  : Read setting from namelist
! -- CMF_DAM_INIT    : Initialize dam data
! -- CMF_CALC_DAMOUT : Calculate inflow and outflow at dam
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
USE YOS_CMF_INPUT,           ONLY: NX, NY, DT
USE YOS_CMF_MAP,             ONLY: I2VECTOR, I1NEXT, NSEQMAX, NSEQALL, NSEQRIV
USE YOS_CMF_MAP,             ONLY: NPTHOUT, NPTHLEV, PTH_UPST, PTH_DOWN, PTH_ELV, I2MASK
USE YOS_CMF_MAP,             ONLY: I2REGION, REGIONALL, REGIONTHIS
USE YOS_CMF_PROG,            ONLY: D2RIVOUT, D2FLDOUT, P2RIVSTO, P2FLDSTO, P2DAMSTO, P2DAMINF, D2RUNOFF
USE YOS_CMF_DIAG,            ONLY: D2RIVINF, D2FLDINF
USE YOS_CMF_TIME,            ONLY: IYYYYMMDD,ISYYYY
!============================
IMPLICIT NONE
SAVE
!*** NAMELIST/NDAM/
CHARACTER(LEN=256)              :: CDAMFILE    !! dam paramter file
LOGICAL                         :: LDAMTXT     !! true: dam inflow-outflw txt output
LOGICAL                         :: LDAMH22     !! true: Use Hanazaki 2022 scheme
LOGICAL                         :: LDAMYBY     !! true: Use Year-By-Year dam activation
LOGICAL                         :: LiVnorm     !! true: initialize dam storage with Normal Volume
NAMELIST/NDAMOUT/   CDAMFILE, LDAMTXT, LDAMH22, LDAMYBY, LiVnorm

!*** dam parameters
INTEGER(KIND=JPIM)              :: IDAM, NDAM  !! number of dams
INTEGER(KIND=JPIM)              :: NDAMX       !! exclude dams

INTEGER(KIND=JPIM),ALLOCATABLE  :: DamID(:) !! Stable GRanD ID
CHARACTER(LEN=256),ALLOCATABLE  :: DamName(:)  !! Reservoir name
INTEGER(KIND=JPIM),ALLOCATABLE  :: DamIX(:), DamIY(:)  !! IX,IY of dam grid
REAL(KIND=JPRB),ALLOCATABLE     :: DamLon(:), DamLat(:)  !! longitude, latitude of dam body
REAL(KIND=JPRB),ALLOCATABLE     :: upreal(:)   !! CaMa upstream area [km2]
REAL(KIND=JPRB),ALLOCATABLE     :: DamTotalVol(:) !! Input total storage capacity [m3]
REAL(KIND=JPRB),ALLOCATABLE     :: DamInputQn(:) !! Input long-term mean flow [m3/s]
REAL(KIND=JPRB),ALLOCATABLE     :: R_VolUpa(:) !! ratio: flood storage capacity / drainage area
REAL(KIND=JPRB),ALLOCATABLE     :: Qf(:), Qn(:) !! Qn is transformed to the effective Yamazaki-Funato threshold
INTEGER(KIND=JPIM),ALLOCATABLE  :: DamYear(:)  !! Dam activation year
INTEGER(KIND=JPIM),ALLOCATABLE  :: DamStat(:)  !! Dam Status, 2=old, 1=new, -1=not_yet, IMIS=out_of_domain

REAL(KIND=JPRB),ALLOCATABLE     :: EmeVol(:)   !! storage volume to start emergency operation
REAL(KIND=JPRB),ALLOCATABLE     :: FldVol(:)   !! flood control volume: exclusive for flood control
REAL(KIND=JPRB),ALLOCATABLE     :: ConVol(:)   !! conservative volume: mainly for water supply
REAL(KIND=JPRB),ALLOCATABLE     :: NorVol(:)   !! normal storage volume: impoundment

! internal dam param for stability
REAL(KIND=JPRB),ALLOCATABLE     :: AdjVol(:)   !! Dam storage for stabilization 
REAL(KIND=JPRB),ALLOCATABLE     :: Qa(:)       !! Dam outflow for stabilization


!*** dam map
INTEGER(KIND=JPIM),ALLOCATABLE  :: DamSeq(:)   !! coresponding ISEQ of each dam
INTEGER(KIND=JPIM),ALLOCATABLE  :: I1DAM(:)    !! dam map: 1=dam, 10=upstream of dam, 11: dam grid & downstream is also dam, 0=other

CONTAINS
!####################################################################
!* CONTAINS:
! -- CMF_DEMOUT_NMLIST  : Read setting from namelist
! -- CMF_DAMOUT_INIT    : Initialize dam data
! -- CMF_DAMOUT_CALC    : Calculate inflow and outflow at dam
! -- CMF_DAMOUT_WATBAL  : Calculate water balance at dam
! -- CMF_DAMOUT_WRITE   : Write dam-related variables in text file
!####################################################################
SUBROUTINE CMF_DAMOUT_NMLIST
! reed setting from namelist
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
LDAMTXT=.TRUE.
LDAMH22=.FALSE.
LDAMYBY=.FALSE.
LiVnorm=.FALSE.

!*** 3. read namelist
REWIND(NSETFILE)
READ(NSETFILE,NML=NDAMOUT)

IF( LDAMOUT )THEN
  WRITE(LOGNAM,*)   "=== NAMELIST, NDAMOUT ==="
  WRITE(LOGNAM,*)   "CDAMFILE: " , CDAMFILE
  WRITE(LOGNAM,*)   "LDAMTXT:  " , LDAMTXT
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
! Initialize reservoir parameters, map ownership, operation state, and storage.
USE YOS_CMF_TIME, ONLY: ISYYYY
IMPLICIT NONE
INTEGER(KIND=JPIM) :: ISEQ, JSEQ, IX, IY, IPTH, ILEV, ISEQP, JSEQP
INTEGER(KIND=JPIM) :: IREGION
REAL(KIND=JPRB) :: Vyr, Qsto
WRITE(LOGNAM,*) "CMF::DAMOUT_INIT: START ",TRIM(CDAMFILE)

CALL CMF_DAMOUT_READ_PARAMS

ALLOCATE(DamSeq(NDAM),EmeVol(NDAM),NorVol(NDAM))
ALLOCATE(AdjVol(NDAM),Qa(NDAM),R_VolUpa(NDAM))
ALLOCATE(I1DAM(NSEQMAX))
DamSeq=IMIS
DamStat=IMIS
I1DAM=0
NDAMX=0

!*** 1. Assign each valid reservoir to the local model sequence.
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
  EmeVol(IDAM)=ConVol(IDAM)+FldVol(IDAM)*0.95_JPRB

  IF(LDAMH22)THEN
    NorVol(IDAM)=ConVol(IDAM)*0.5_JPRB
    R_VolUpa(IDAM)=FldVol(IDAM)*1.E-6_JPRB/upreal(IDAM)
  ELSE
    ! Retain the established Yamazaki-Funato operation threshold transform.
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
      I1DAM(ISEQ)=-1
    ELSEIF(ISYYYY==DamYear(IDAM))THEN
      DamStat(IDAM)=1
      I1DAM(ISEQ)=1
      I2MASK(ISEQ,1)=2
    ELSE
      I1DAM(ISEQ)=1
      I2MASK(ISEQ,1)=2
    ENDIF
  ELSE
    I1DAM(ISEQ)=1
    I2MASK(ISEQ,1)=2
  ENDIF
ENDDO

WRITE(LOGNAM,*) "CMF::DAMOUT_INIT: local reservoirs:",NDAMX," of ",NDAM
IF(NDAMX==0 .AND. REGIONALL==1)THEN
  WRITE(LOGNAM,*) "ERROR [CMF_DAMOUT_INIT]: no reservoir cells are present in the active map domain."
  STOP 1
ENDIF

!*** 2. Mark active reservoir upstream cells for the kinematic inflow treatment.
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

!*** 3. Initialize reservoir accounting, preserving the established LiVnorm behavior.
IF(.NOT.LRESTART) P2DAMSTO(:,1)=0._JPRD
DO IDAM=1,NDAM
  IF(DamStat(IDAM)==IMIS) CYCLE
  ISEQ=DamSeq(IDAM)
  IF(DamStat(IDAM)==-1)THEN
    IF(.NOT.LRESTART) P2DAMSTO(ISEQ,1)=P2RIVSTO(ISEQ,1)+P2FLDSTO(ISEQ,1)
  ELSEIF(.NOT.LRESTART .OR. DamStat(IDAM)==1)THEN
    P2DAMSTO(ISEQ,1)=P2RIVSTO(ISEQ,1)+P2FLDSTO(ISEQ,1)
    IF(LiVnorm .AND. P2DAMSTO(ISEQ,1)<ConVol(IDAM))THEN
      P2DAMSTO(ISEQ,1)=ConVol(IDAM)
      P2RIVSTO(ISEQ,1)=ConVol(IDAM)
      P2FLDSTO(ISEQ,1)=0._JPRD
    ENDIF
  ENDIF
ENDDO
P2DAMINF(1:NSEQALL,1)=0._JPRD

!*** 4. Suppress bifurcations that intersect currently active reservoirs.
IF(LPTHOUT)THEN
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
ENDIF
WRITE(LOGNAM,*) "CMF::DAMOUT_INIT: END"
END SUBROUTINE CMF_DAMOUT_INIT
!####################################################################





!####################################################################
SUBROUTINE CMF_DAMOUT_READ_PARAMS
! Read the Phase 3 header-first reservoir CSV by column name.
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
WRITE(LOGNAM,*) "CMF::DAMOUT_READ_PARAMS: START ",TRIM(CDAMFILE)
NDAMFILE=INQUIRE_FID()
OPEN(NDAMFILE,FILE=TRIM(CDAMFILE),STATUS="OLD",ACTION="READ",IOSTAT=IOS)
IF(IOS/=0)THEN
  WRITE(LOGNAM,*) "ERROR [CMF_DAMOUT_READ_PARAMS]: cannot open ",TRIM(CDAMFILE)
  STOP 1
ENDIF

READ(NDAMFILE,'(A)',IOSTAT=IOS) LINE
IF(IOS/=0) CALL DAMOUT_PARAM_ERROR(0,"header","missing CSV header")
CALL DAMOUT_UTIL_PARSE_CSV(LINE,FIELDS,NFIELD,OK)
IF(.NOT.OK) CALL DAMOUT_PARAM_ERROR(0,"header","malformed CSV header")
COL_ID=0; COL_NAME=0; COL_LAT=0; COL_LON=0; COL_AREA=0
COL_IX=0; COL_IY=0; COL_FLOOD=0; COL_CONS=0; COL_TOTAL=0
COL_QN=0; COL_QF=0; COL_YEAR=0
DO I=1,NFIELD
  CALL DAMOUT_UTIL_NORMALIZE_HEADER(FIELDS(I),HEADER)
  SELECT CASE(TRIM(HEADER))
  CASE("GRAND_ID"); COL_ID=I
  CASE("DAMNAME"); COL_NAME=I
  CASE("DAMLAT_DEG"); COL_LAT=I
  CASE("DAMLON_DEG"); COL_LON=I
  CASE("UPAREA_KM2"); COL_AREA=I
  CASE("DAMIX"); COL_IX=I
  CASE("DAMIY"); COL_IY=I
  CASE("FLOODSTORAGE_MCM"); COL_FLOOD=I
  CASE("CONSERVATIONSTORAGE_MCM"); COL_CONS=I
  CASE("TOTALSTORAGE_MCM"); COL_TOTAL=I
  CASE("QN_M3S"); COL_QN=I
  CASE("QF_M3S"); COL_QF=I
  CASE("CONSTRUCTIONYEAR"); COL_YEAR=I
  END SELECT
ENDDO
IF(MIN(COL_ID,COL_NAME,COL_LAT,COL_LON,COL_AREA,COL_IX,COL_IY,COL_FLOOD, &
  COL_CONS,COL_TOTAL,COL_QN,COL_QF,COL_YEAR)==0) &
  CALL DAMOUT_PARAM_ERROR(0,"header","required column missing")

NDAM=0
DO
  READ(NDAMFILE,'(A)',IOSTAT=IOS) LINE
  IF(IOS<0) EXIT
  IF(IOS>0) CALL DAMOUT_PARAM_ERROR(NDAM+1,"record","read failure")
  IF(LEN_TRIM(LINE)==0) CYCLE
  NDAM=NDAM+1
ENDDO
IF(NDAM<=0) CALL DAMOUT_PARAM_ERROR(0,"records","no reservoir records")
REWIND(NDAMFILE)
READ(NDAMFILE,'(A)',IOSTAT=IOS) LINE

ALLOCATE(DamID(NDAM),DamName(NDAM),DamIX(NDAM),DamIY(NDAM),DamLon(NDAM),DamLat(NDAM))
ALLOCATE(upreal(NDAM),DamTotalVol(NDAM),DamInputQn(NDAM),Qn(NDAM),Qf(NDAM))
ALLOCATE(DamYear(NDAM),DamStat(NDAM),FldVol(NDAM),ConVol(NDAM))
NRECORD=0
DO
  READ(NDAMFILE,'(A)',IOSTAT=IOS) LINE
  IF(IOS<0) EXIT
  IF(IOS>0) CALL DAMOUT_PARAM_ERROR(NRECORD+1,"record","read failure")
  IF(LEN_TRIM(LINE)==0) CYCLE
  NRECORD=NRECORD+1
  CALL DAMOUT_UTIL_PARSE_CSV(LINE,FIELDS,NFIELD,OK)
  IF(.NOT.OK .OR. NFIELD<MAX(COL_ID,COL_NAME,COL_LAT,COL_LON,COL_AREA, &
    COL_IX,COL_IY,COL_FLOOD,COL_CONS,COL_TOTAL,COL_QN,COL_QF,COL_YEAR)) &
    CALL DAMOUT_PARAM_ERROR(NRECORD,"record","malformed or incomplete CSV row")
  READ(FIELDS(COL_ID),*,IOSTAT=IOS) IDVALUE
  IF(IOS/=0) CALL DAMOUT_PARAM_ERROR(NRECORD,"GRAND_ID","expected integer")
  READ(FIELDS(COL_IX),*,IOSTAT=IOS) IXVALUE
  IF(IOS/=0) CALL DAMOUT_PARAM_ERROR(IDVALUE,"DamIX","expected integer")
  READ(FIELDS(COL_IY),*,IOSTAT=IOS) IYVALUE
  IF(IOS/=0) CALL DAMOUT_PARAM_ERROR(IDVALUE,"DamIY","expected integer")
  READ(FIELDS(COL_YEAR),*,IOSTAT=IOS) YEARVALUE
  IF(IOS/=0) CALL DAMOUT_PARAM_ERROR(IDVALUE,"ConstructionYear","expected integer or -99")
  READ(FIELDS(COL_LAT),*,IOSTAT=IOS) LATVALUE
  IF(IOS/=0) CALL DAMOUT_PARAM_ERROR(IDVALUE,"DamLat_deg","expected number")
  READ(FIELDS(COL_LON),*,IOSTAT=IOS) LONVALUE
  IF(IOS/=0) CALL DAMOUT_PARAM_ERROR(IDVALUE,"DamLon_deg","expected number")
  READ(FIELDS(COL_AREA),*,IOSTAT=IOS) AREAVALUE
  IF(IOS/=0) CALL DAMOUT_PARAM_ERROR(IDVALUE,"UpArea_km2","expected number")
  READ(FIELDS(COL_FLOOD),*,IOSTAT=IOS) FLOODVALUE
  IF(IOS/=0) CALL DAMOUT_PARAM_ERROR(IDVALUE,"FloodStorage_mcm","expected number")
  READ(FIELDS(COL_CONS),*,IOSTAT=IOS) CONSVALUE
  IF(IOS/=0) CALL DAMOUT_PARAM_ERROR(IDVALUE,"ConservationStorage_mcm","expected number")
  READ(FIELDS(COL_TOTAL),*,IOSTAT=IOS) TOTALVALUE
  IF(IOS/=0) CALL DAMOUT_PARAM_ERROR(IDVALUE,"TotalStorage_mcm","expected number")
  READ(FIELDS(COL_QN),*,IOSTAT=IOS) QNVALUE
  IF(IOS/=0) CALL DAMOUT_PARAM_ERROR(IDVALUE,"Qn_m3s","expected number")
  READ(FIELDS(COL_QF),*,IOSTAT=IOS) QFVALUE
  IF(IOS/=0) CALL DAMOUT_PARAM_ERROR(IDVALUE,"Qf_m3s","expected number")

  IF(LEN_TRIM(FIELDS(COL_NAME))==0) CALL DAMOUT_PARAM_ERROR(IDVALUE,"DamName","must not be empty")
  IF(IDVALUE<=0) CALL DAMOUT_PARAM_ERROR(IDVALUE,"GRAND_ID","must be positive")
  IF(IXVALUE<1 .OR. IXVALUE>NX) CALL DAMOUT_PARAM_ERROR(IDVALUE,"DamIX","outside map bounds")
  IF(IYVALUE<1 .OR. IYVALUE>NY) CALL DAMOUT_PARAM_ERROR(IDVALUE,"DamIY","outside map bounds")
  IF(.NOT.IEEE_IS_FINITE(LATVALUE) .OR. LATVALUE< -90._JPRB .OR. LATVALUE>90._JPRB) &
    CALL DAMOUT_PARAM_ERROR(IDVALUE,"DamLat_deg","outside valid latitude range")
  IF(.NOT.IEEE_IS_FINITE(LONVALUE) .OR. LONVALUE< -180._JPRB .OR. LONVALUE>360._JPRB) &
    CALL DAMOUT_PARAM_ERROR(IDVALUE,"DamLon_deg","outside valid longitude range")
  IF(.NOT.IEEE_IS_FINITE(AREAVALUE) .OR. AREAVALUE<=0._JPRB) &
    CALL DAMOUT_PARAM_ERROR(IDVALUE,"UpArea_km2","must be finite and positive")
  IF(.NOT.IEEE_IS_FINITE(FLOODVALUE) .OR. FLOODVALUE<0._JPRB) &
    CALL DAMOUT_PARAM_ERROR(IDVALUE,"FloodStorage_mcm","must be finite and nonnegative")
  IF(.NOT.IEEE_IS_FINITE(CONSVALUE) .OR. CONSVALUE<=0._JPRB) &
    CALL DAMOUT_PARAM_ERROR(IDVALUE,"ConservationStorage_mcm","must be finite and positive")
  IF(.NOT.IEEE_IS_FINITE(TOTALVALUE) .OR. TOTALVALUE<=0._JPRB) &
    CALL DAMOUT_PARAM_ERROR(IDVALUE,"TotalStorage_mcm","must be finite and positive")
  TOL=1.E-6_JPRB*MAX(TOTALVALUE,1._JPRB)
  IF(ABS(FLOODVALUE+CONSVALUE-TOTALVALUE)>TOL) &
    CALL DAMOUT_PARAM_ERROR(IDVALUE,"TotalStorage_mcm","must equal flood plus conservation storage")
  IF(.NOT.IEEE_IS_FINITE(QNVALUE) .OR. QNVALUE<=0._JPRB) &
    CALL DAMOUT_PARAM_ERROR(IDVALUE,"Qn_m3s","must be finite and positive")
  IF(.NOT.IEEE_IS_FINITE(QFVALUE) .OR. QFVALUE<QNVALUE) &
    CALL DAMOUT_PARAM_ERROR(IDVALUE,"Qf_m3s","must be at least Qn_m3s")
  IF(YEARVALUE/=-99 .AND. YEARVALUE<0) &
    CALL DAMOUT_PARAM_ERROR(IDVALUE,"ConstructionYear","expected year or -99")

  DO J=1,NRECORD-1
    IF(DamID(J)==IDVALUE) CALL DAMOUT_PARAM_ERROR(IDVALUE,"GRAND_ID","duplicate identifier")
  ENDDO
  DamID(NRECORD)=IDVALUE
  DamName(NRECORD)=TRIM(FIELDS(COL_NAME))
  DamLat(NRECORD)=LATVALUE; DamLon(NRECORD)=LONVALUE
  upreal(NRECORD)=AREAVALUE
  DamIX(NRECORD)=IXVALUE; DamIY(NRECORD)=IYVALUE
  FldVol(NRECORD)=FLOODVALUE*1.E6_JPRB
  ConVol(NRECORD)=CONSVALUE*1.E6_JPRB
  DamTotalVol(NRECORD)=TOTALVALUE*1.E6_JPRB
  DamInputQn(NRECORD)=QNVALUE; Qn(NRECORD)=QNVALUE; Qf(NRECORD)=QFVALUE
  DamYear(NRECORD)=YEARVALUE
  DamStat(NRECORD)=IMIS
ENDDO
CLOSE(NDAMFILE)
WRITE(LOGNAM,*) "CMF::DAMOUT_READ_PARAMS: read valid records:",NDAM
WRITE(LOGNAM,*) "CMF::DAMOUT_READ_PARAMS: END"
END SUBROUTINE CMF_DAMOUT_READ_PARAMS

SUBROUTINE DAMOUT_UTIL_PARSE_CSV(LINE,FIELDS,NFIELD,OK)
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: LINE
CHARACTER(LEN=*),INTENT(OUT) :: FIELDS(:)
INTEGER(KIND=JPIM),INTENT(OUT) :: NFIELD
LOGICAL,INTENT(OUT) :: OK
INTEGER(KIND=JPIM) :: I,POS,LINE_LENGTH
LOGICAL :: IN_QUOTE
CHARACTER(LEN=1) :: CH
FIELDS=''
NFIELD=1; POS=0; IN_QUOTE=.FALSE.; OK=.TRUE.
LINE_LENGTH=LEN_TRIM(LINE)
I=1
DO WHILE(I<=LINE_LENGTH)
  CH=LINE(I:I)
  IF(CH==ACHAR(34))THEN
    IF(IN_QUOTE .AND. I<LINE_LENGTH .AND. LINE(I+1:I+1)==ACHAR(34))THEN
      POS=POS+1
      IF(POS>LEN(FIELDS(1)))THEN
        OK=.FALSE.; RETURN
      ENDIF
      FIELDS(NFIELD)(POS:POS)=ACHAR(34)
      I=I+1
    ELSE
      IN_QUOTE=.NOT.IN_QUOTE
    ENDIF
  ELSEIF(CH==',' .AND. .NOT.IN_QUOTE)THEN
    NFIELD=NFIELD+1
    IF(NFIELD>SIZE(FIELDS))THEN
      OK=.FALSE.; RETURN
    ENDIF
    POS=0
  ELSEIF(CH/=ACHAR(13))THEN
    POS=POS+1
    IF(POS>LEN(FIELDS(NFIELD)))THEN
      OK=.FALSE.; RETURN
    ENDIF
    FIELDS(NFIELD)(POS:POS)=CH
  ENDIF
  I=I+1
ENDDO
IF(IN_QUOTE) OK=.FALSE.
END SUBROUTINE DAMOUT_UTIL_PARSE_CSV

SUBROUTINE DAMOUT_UTIL_NORMALIZE_HEADER(FIELD,HEADER)
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: FIELD
CHARACTER(LEN=*),INTENT(OUT) :: HEADER
INTEGER(KIND=JPIM) :: I,C
HEADER=TRIM(ADJUSTL(FIELD))
DO I=1,LEN_TRIM(HEADER)
  C=IACHAR(HEADER(I:I))
  IF(C>=97 .AND. C<=122) HEADER(I:I)=ACHAR(C-32)
ENDDO
END SUBROUTINE DAMOUT_UTIL_NORMALIZE_HEADER

SUBROUTINE DAMOUT_PARAM_ERROR(RECORD_ID,FIELD,MESSAGE)
IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: RECORD_ID
CHARACTER(LEN=*),INTENT(IN) :: FIELD,MESSAGE
WRITE(LOGNAM,*) "ERROR [CMF_DAMOUT_READ_PARAMS]: record/ID ",RECORD_ID, &
  " field ",TRIM(FIELD),": ",TRIM(MESSAGE)
STOP 1
END SUBROUTINE DAMOUT_PARAM_ERROR

SUBROUTINE CMF_DAMOUT_CALC
! local
IMPLICIT NONE
! SAVE for OMP
INTEGER(KIND=JPIM),SAVE    :: ISEQD
!** dam variables
REAL(KIND=JPRB),SAVE       :: DamVol
REAL(KIND=JPRB),SAVE       :: DamInflow
REAL(KIND=JPRB),SAVE       :: DamOutflw           !! Total outflw 
REAL(KIND=JPRB),SAVE       :: DamOutTmp           !! Total outflw 
!$OMP THREADPRIVATE    (ISEQD,DamVol,DamInflow,DamOutflw,DamOutTmp)
!====================
!CONTAINS
!+ UPDATE_INFLOW: replace dam upstream with kinamatic wave, calculate inflow to dam
!+ MODIFY_OUTFLW: modify outflw to avoid negative storage
!+
!==========================================================

!* (1) Replace discharge in upstream grids with kinematic outflow
!     to avoid storage buffer effect (Shin et al., 2019, WRR)
! ------  rivout at upstream grids of dam, rivinf to dam grids are updated.
CALL UPDATE_INFLOW


!* (2) Reservoir Operation
!====================================
!     -- compare DamVol against storage level (NorVol, ConVol, EmeVol) & DamInflow against Qf
!$OMP PARALLEL DO
DO IDAM=1, NDAM
  IF( DamStat(IDAM)<=0 ) CYCLE  !! no calculation for dams not activated

  !! *** 2a update dam volume and inflow -----------------------------------
  ISEQD=DamSeq(IDAM)
  DamVol    = REAL(P2DAMSTO(ISEQD,1),KIND=JPRB)    
  DamInflow = REAL(P2DAMINF(ISEQD,1),KIND=JPRB)

  !! *** 2b Reservoir Operation          ------------------------------
  !===========================
  IF( LDAMH22 )THEN !! Hanazaki 2022 scheme
    !! case1: Water
    IF( DamVol <= NorVol(IDAM) )THEN
      DamOutflw = Qn(IDAM) * (DamVol / ConVol(IDAM) )
    !! case2: water supply
    ELSEIF( NorVol(IDAM)<DamVol .and. DamVol<=ConVol(IDAM) )THEN
      IF( Qf(IDAM)<=DamInflow )THEN
        DamOutflw = Qn(IDAM)*0.5 +   (DamVol-NorVol(IDAM))/( ConVol(IDAM)-NorVol(IDAM))      * (Qf(IDAM) - Qn(IDAM))
      ELSE
        DamOutflw = Qn(IDAM)*0.5 + (((DamVol-NorVol(IDAM))/( EmeVol(IDAM)-NorVol(IDAM)))**2) * (Qf(IDAM) - Qn(IDAM))
      ENDIF  
    !! case3: flood control
    ELSEIF( ConVol(IDAM)<DamVol .and. DamVol<EmeVol(IDAM) ) THEN
      IF( Qf(IDAM) <= DamInflow ) THEN
        DamOutflw = Qf(IDAM) + max((1. - R_VolUpa(IDAM)/0.2),0._JPRB) &
          * (DamVol-ConVol(IDAM))/(EmeVol(IDAM)-ConVol(IDAM)) * (DamInflow-Qf(IDAM))
      !! pre- and after flood control
      ELSE
        DamOutflw = Qn(IDAM)*0.5 + (((DamVol-NorVol(IDAM))/(EmeVol(IDAM)-NorVol(IDAM)))**2)* (Qf(IDAM) - Qn(IDAM))
      ENDIF
    !! case4: emergency operation
    ELSE
      DamOutflw = max(DamInflow, Qf(IDAM))
    ENDIF

  !===========================
  ELSE  !! (not LDAMH22) improved reservoir operation 'Yamazaki & Funato'

    !! Case 1: water use
    IF( DamVol<=ConVol(IDAM) )THEN
      DamOutflw = Qn(IDAM) * (DamVol/ConVol(IDAM))**0.5
    !! case 2: water excess (just avobe ConVol, for outflow stability)
    ELSEIF( DamVol>ConVol(IDAM) .and. DamVol<=AdjVol(IDAM) ) THEN
      DamOutflw = Qn(IDAM) + ( (DamVol-ConVol(IDAM)) / (AdjVol(IDAM)-ConVol(IDAM)) )**3.0 * (Qa(IDAM) - Qn(IDAM))
    !! case 3: water excess
    ELSEIF( DamVol>AdjVol(IDAM) .and. DamVol<=EmeVol(IDAM) ) THEN
      !! (flood period)
      IF( DamInflow >= Qf(IDAM) ) THEN
        !!figure left side No.2
        DamOutflw = Qn(IDAM) + ( (DamVol-ConVol(IDAM)) / (EmeVol(IDAM)-ConVol(IDAM)) )**1.0 * (DamInflow- Qn(IDAM))
        DamOutTmp = Qa(IDAM) + ( (DamVol-AdjVol(IDAM)) / (EmeVol(IDAM)-AdjVol(IDAM)) )**0.1 * (Qf(IDAM) - Qa(IDAM))
        DamOutflw = max( DamOutflw,DamOutTmp )
      !! (non-flood period)
      ELSE
        DamOutflw = Qa(IDAM) + ( (DamVol-AdjVol(IDAM)) / (EmeVol(IDAM)-AdjVol(IDAM)) )**0.1 * (Qf(IDAM) - Qa(IDAM))
      ENDIF
    !! case 4: emergency operation(no.1)
    ELSEIF( DamVol>EmeVol(IDAM) )THEN
      !! (flood period)
      IF( DamInflow >= Qf(IDAM) ) THEN
        DamOutflw = DamInflow
      !! (non-flood period)
      ELSE
        DamOutflw = Qf(IDAM)
      ENDIF
    ENDIF
  ENDIF

  !! *** 2c flow limitter
  DamOutflw = min( DamOutflw, DamVol/DT, real(P2RIVSTO(ISEQD,1)+P2FLDSTO(ISEQD,1),JPRB)/DT )
  DamOutflw = max( DamOutflw, 0._JPRB )

  !! update CaMa variables  (treat all outflow as RIVOUT in dam grid, no fldout)
  D2RIVOUT(ISEQD,1) = DamOutflw
  D2FLDOUT(ISEQD,1) = 0._JPRB
END DO
!$OMP END PARALLEL DO
!====================================

CONTAINS
!==========================================================
!+ UPDATE_INFLOW: replace dam upstream with kinamatic wave, calculate inflow to dam
!+ MODIFY_OUTFLW: modify outflw to avoid negative storage
!+
!==========================================================
SUBROUTINE UPDATE_INFLOW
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

!*** 1a. reset outflw & dam inflow
!$OMP PARALLEL DO SIMD
DO ISEQ=1, NSEQALL
  IF( I1DAM(ISEQ)>0 )THEN  !! if dam grid or upstream of dam, reset variables
    D2RIVOUT(ISEQ,1) = 0._JPRB
    D2FLDOUT(ISEQ,1) = 0._JPRB
    P2DAMINF(ISEQ,1) = D2RUNOFF(ISEQ,1)  !! consider local runoff as inflow to dam
  ENDIF
END DO
!$OMP END PARALLEL DO SIMD

!*** 1b. calculate dam inflow, using previous tstep discharge
#ifndef NoAtom_CMF
!$OMP PARALLEL DO  !! No OMP Atomic for bit-identical simulation (set in Mkinclude)
#endif
DO ISEQ=1, NSEQALL
  IF( I1DAM(ISEQ)==10 .or. I1DAM(ISEQ)==11 )THEN  !! if dam grid or upstream of dam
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

!*** 1c. discharge for upstream grids of dams
!$OMP PARALLEL DO  !! No OMP Atomic for bit-identical simulation (set in Mkinclude)
DO ISEQ=1, NSEQRIV
  IF( I1DAM(ISEQ)==10 )THEN  !! if downstream is DAM
    JSEQ   = I1NEXT(ISEQ)
    ! === river flow
    DSLOPE = (D2ELEVTN(ISEQ,1)-D2ELEVTN(JSEQ,1)) * D2NXTDST(ISEQ,1)**(-1.)
    DSLOPE = max(DSLOPE,PMINSLP)

    DVEL   = D2RIVMAN(ISEQ,1)**(-1.) * DSLOPE**0.5 * D2RIVDPH(ISEQ,1)**(2./3.)
    DAREA  = D2RIVWTH(ISEQ,1) * D2RIVDPH(ISEQ,1)

    D2RIVVEL(ISEQ,1) = DVEL
    D2RIVOUT(ISEQ,1) = DAREA * DVEL
    D2RIVOUT(ISEQ,1) = MIN( D2RIVOUT(ISEQ,1), real(P2RIVSTO(ISEQ,1),JPRB)/DT )
    !=== floodplain flow
    DSLOPE_F = min( 0.005_JPRB,DSLOPE )    !! set min [instead of using weirequation for efficiency]
    DVEL_F   = PMANFLD**(-1.) * DSLOPE_F**0.5 * D2FLDDPH(ISEQ,1)**(2./3.)
    DARE_F   = REAL(P2FLDSTO(ISEQ,1),KIND=JPRB) * D2RIVLEN(ISEQ,1)**(-1.)
    DARE_F   = MAX( DARE_F - D2FLDDPH(ISEQ,1)*D2RIVWTH(ISEQ,1), 0._JPRB )   !!remove above river channel     area

    D2FLDOUT(ISEQ,1) = DARE_F * DVEL_F
    D2FLDOUT(ISEQ,1) = MIN(  D2FLDOUT(ISEQ,1), REAL(P2FLDSTO(ISEQ,1),KIND=JPRB)/DT )
  ENDIF
END DO
!$OMP END PARALLEL DO

END SUBROUTINE UPDATE_INFLOW
!==========================================================
END SUBROUTINE CMF_DAMOUT_CALC
!####################################################################
!
!
!
!####################################################################
SUBROUTINE CMF_DAMOUT_WATBAL
IMPLICIT NONE
! SAVE for OMP
INTEGER(KIND=JPIM),SAVE    :: ISEQD
!*** water balance
REAL(KIND=JPRB),SAVE       :: DamInflow
REAL(KIND=JPRB),SAVE       :: DamOutflw           !! Total outflw 
REAL(KIND=JPRD),SAVE       :: GlbDAMSTO, GlbDAMSTONXT, GlbDAMINF, GlbDAMOUT, DamMiss
!$OMP THREADPRIVATE    (ISEQD,DamInflow,DamOutflw)
! ==========================================
!* 4) update reservoir storage and check water DamMiss --------------------------
GlbDAMSTO    = 0._JPRB
GlbDAMSTONXT = 0._JPRB
GlbDAMINF    = 0._JPRB
GlbDAMOUT    = 0._JPRB

!$OMP PARALLEL DO REDUCTION(+:GlbDAMSTO, GlbDAMSTONXT, GlbDAMINF, GlbDAMOUT)
DO IDAM=1, NDAM
  IF( DamStat(IDAM)==IMIS ) CYCLE  !! do not calculate for dams outside of calculation domain
  ISEQD = DamSeq(IDAM)

  DamInflow = D2RIVINF(ISEQD,1) + D2FLDINF(ISEQD,1) + D2RUNOFF(ISEQD,1)
  DamOutflw = D2RIVOUT(ISEQD,1) + D2FLDOUT(ISEQD,1)
!!P2DAMINF(ISEQD,1)=DamInflow   !! if water balance needs to be checked in the output file, P2DAMINF should be updated.

  GlbDAMSTO = GlbDAMSTO + P2DAMSTO(ISEQD,1)
  GlbDAMINF = GlbDAMINF + DamInflow*DT
  GlbDAMOUT = GlbDAMOUT + DamOutflw*DT

  P2DAMSTO(ISEQD,1) = P2DAMSTO(ISEQD,1) + DamInflow * DT - DamOutflw * DT

  GlbDAMSTONXT = GlbDAMSTONXT + P2DAMSTO(ISEQD,1)
END DO
!$OMP END PARALLEL DO

DamMiss = GlbDAMSTO-GlbDAMSTONXT+GlbDAMINF-GlbDAMOUT
WRITE(LOGNAM,*) "CMF::DAM_CALC: DamMiss at all dams:", DamMiss*1.D-9

END SUBROUTINE CMF_DAMOUT_WATBAL
!####################################################################
!
!
!
!####################################################################
SUBROUTINE CMF_DAMOUT_WRTE
! local
CHARACTER(len=36)          :: WriteTXT(NDAMX), WriteTXT2(NDAMX)
REAL(KIND=JPRB)            :: DDamInf, DDamOut
! File IO
INTEGER(KIND=JPIM),SAVE    :: ISEQD, JDAM
INTEGER(KIND=JPIM),SAVE    :: LOGDAM
CHARACTER(len=4),SAVE      :: cYYYY
CHARACTER(len=256),SAVE    :: CLEN, CFMT
CHARACTER(len=256),SAVE    :: DAMTXT
LOGICAL,SAVE               :: IsOpen
DATA IsOpen       /.FALSE./
! ==========================================

IF( LDAMTXT )THEN

  IF( .not. IsOpen )THEN
    IsOpen=.TRUE.
    WRITE(CYYYY,'(i4.4)') ISYYYY
    DAMTXT='./damtxt-'//trim(cYYYY)//'.txt'

    LOGDAM=INQUIRE_FID()
    OPEN(LOGDAM,FILE=DAMTXT,FORM='formatted')

    WRITE(CLEN,'(i0)') NDAMX
    CFMT="(i10,"//TRIM(CLEN)//"(a36))"

    JDAM=0
    DO IDAM=1, NDAM
      IF( DamStat(IDAM)==IMIS )CYCLE
      JDAM=JDAM+1
      IF( DamStat(IDAM)==-1 ) THEN   !! dam not activated yet
        WRITE(WriteTxt(JDAM), '(i12,2f12.2)') DamID(IDAM), -9., -9.
        WRITE(WriteTxt2(JDAM),'(3f12.2)') upreal(IDAM),   Qf(IDAM), Qn(IDAM)
      ELSE
        WRITE(WriteTxt(JDAM), '(i12,2f12.2)') DamID(IDAM), (FldVol(IDAM)+ConVol(IDAM))*1.E-9, ConVol(IDAM)*1.E-9
        WRITE(WriteTxt2(JDAM),'(3f12.2)') upreal(IDAM),   Qf(IDAM), Qn(IDAM)
      ENDIF
    END DO

    WRITE(LOGDAM,CFMT) NDAMX, (WriteTXT(JDAM) ,JDAM=1, NDAMX)

    CFMT="(a10,"//TRIM(CLEN)//"(a36))"
    WRITE(LOGDAM,CFMT)  "Date", (WriteTXT2(JDAM),JDAM=1, NDAMX)
  ENDIF

  JDAM=0
  DO IDAM=1, NDAM
    IF( DamStat(IDAM)==IMIS ) CYCLE
    JDAM=JDAM+1
    ISEQD=DamSeq(IDAM)
    DDamInf=REAL( P2DAMINF(ISEQD,1),KIND=JPRB)
    DDamOut=D2RIVOUT(ISEQD,1) + D2FLDOUT(ISEQD,1)
    WRITE(WriteTxt(JDAM), '(3f12.2)') P2DAMSTO(ISEQD,1)*1.E-9, DDamInf, DDamOut
  END DO

  CFMT="(i10,"//TRIM(CLEN)//"(a36))"  
  WRITE(LOGDAM,CFMT) IYYYYMMDD, (WriteTXT(JDAM),JDAM=1, NDAMX)

ENDIF

END SUBROUTINE CMF_DAMOUT_WRTE
!####################################################################


END MODULE CMF_CTRL_DAMOUT_MOD
