MODULE CMF_CTRL_MAPS_MOD
!==========================================================
!* PURPOSE: Control CaMa-Flood map/topography data
!
!* CONTAINS:
! -- CMF_MAPS_NMLIST   : configuration from namelist
! -- CMF_RIVMAP_INIT  : read & set river network map 
! -- CMF_TOPO_INIT    : read & set topography
!
! (C) D.Yamazaki & E. Dutra  (U-Tokyo/FCUL)  Nov 2026
!
! Licensed under the Apache License, Version 2.0 (the "License");
!   You may not use this file except in compliance with the License.
!   You may obtain a copy of the License at: http://www.apache.org/licenses/LICENSE-2.0
!
! Unless required by applicable law or agreed to in writing, software distributed under the License is 
!  distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. 
! See the License for the specific language governing permissions and limitations under the License.
!==========================================================
! shared variables in module
USE PARKIND1,                ONLY: JPIM, JPRB, JPRD, JPRM
USE YOS_CMF_INPUT,           ONLY: LOGNAM,CMF_BASE

IMPLICIT NONE

SAVE
!*** Map input settings (registered in NAMELIST/NMAP/)
!*** NAMELIST/NMAP/: Individual map files (Binary or NetCDF)
CHARACTER(LEN=256)              :: CNEXTXY         !! downstream grid-cell indices (1-based nextx, nexty)
CHARACTER(LEN=256)              :: CGRAREA         !! unit-catchment area used in floodplain calculations [m2]
CHARACTER(LEN=256)              :: CELEVTN         !! unit-catchment channel-top elevation [m]
CHARACTER(LEN=256)              :: CNXTDST         !! distance to downstream unit catchment [m]
CHARACTER(LEN=256)              :: CRIVLEN         !! channel length within each unit catchment [m]
CHARACTER(LEN=256)              :: CFLDHGT         !! floodplain elevation thresholds by layer [m]
!* River channel parameters
CHARACTER(LEN=256)              :: CRIVWTH         !! river-channel width [m]
CHARACTER(LEN=256)              :: CRIVHGT         !! river-channel depth [m]
CHARACTER(LEN=256)              :: CRIVMAN         !! Manning roughness coefficient [s m-1/3]
!* Optional map inputs
CHARACTER(LEN=256)              :: CPTHOUT         !! bifurcation table: .csv, .nc, or legacy .txt
CHARACTER(LEN=256)              :: CGDWDLY         !! groundwater-delay raster; set when LGDWDLY is TRUE (default NONE)
CHARACTER(LEN=256)              :: CMEANSL         !! mean sea-level elevation raster [m]; set for LMEANSL (default NONE)
!* MPI domain decomposition
CHARACTER(LEN=256)              :: CMPIREG         !! MPI region-ID map for domain decomposition (default NONE)
!* Legacy consolidated NetCDF map inputs
LOGICAL                         :: LMAPCDF         !! TRUE: consolidated NetCDF maps; FALSE: individual files (default FALSE)
CHARACTER(LEN=256)              :: CRIVCLINC       !! legacy NetCDF river-network/topography file (default NONE)
CHARACTER(LEN=256)              :: CRIVPARNC       !! legacy NetCDF channel/optional-parameter file (default NONE)
CHARACTER(LEN=256)              :: CMEANSLNC       !! legacy sea-level NetCDF file used with LMEANSL (default NONE)
CHARACTER(LEN=256)              :: CMPIREGNC       !! legacy MPI region NetCDF file (default NONE)

!*** Register map input variables to NAMELIST/NMAP/
NAMELIST/NMAP/     CNEXTXY,  CGRAREA,  CELEVTN,  CNXTDST, CRIVLEN, CFLDHGT, &
                   CRIVWTH,  CRIVHGT,  CRIVMAN,  CPTHOUT, CGDWDLY, CMEANSL, &
                   CMPIREG,  LMAPCDF,  CRIVCLINC,CRIVPARNC,CMEANSLNC,CMPIREGNC


CONTAINS
SUBROUTINE MAP_UTIL_RESOLVE_VARID(NCID,PRODUCT,VARNAME,VARID,OPTIONAL_VAR)
! Resolve a map variable by exact standard name, normalized standard name,
! then normalized aliases from variable_table/map_variables.csv.
USE CMF_UTILS_MOD, ONLY: SPLIT_CSV_RECORD,CSV_COLUMN
#ifdef UseCDF_CMF
USE NETCDF
#endif
IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: NCID
CHARACTER(LEN=*),INTENT(IN) :: PRODUCT,VARNAME
INTEGER(KIND=JPIM),INTENT(OUT) :: VARID
LOGICAL,INTENT(IN),OPTIONAL :: OPTIONAL_VAR
LOGICAL :: IS_OPTIONAL
#ifdef UseCDF_CMF
INTEGER(KIND=JPIM),PARAMETER :: MAX_REGISTRY_ROWS=1024,MAX_FIELDS=64
CHARACTER(LEN=1024),SAVE :: REG_PRODUCT(MAX_REGISTRY_ROWS),REG_NAME(MAX_REGISTRY_ROWS),REG_ALIAS(MAX_REGISTRY_ROWS)
INTEGER(KIND=JPIM),SAVE :: NREG=-1,IDX_FILE=0,IDX_NAME=0,IDX_ALIAS=0
CHARACTER(LEN=8192) :: LINE
CHARACTER(LEN=1024) :: FIELDS(MAX_FIELDS),HEADER(MAX_FIELDS),REGISTRY,ENV_ROOT
CHARACTER(LEN=1024) :: ACTUAL,STANDARD_NORM,ALIAS,ALIAS_NORM,PRODUCT_BASE,ALIAS_LIST
INTEGER(KIND=JPIM) :: UNIT,IOS,NFIELDS,STATUS,NVARS,I,J,CANDIDATES,MATCHES,ROW,POS,START
INTEGER(KIND=JPIM) :: STANDARD_ID,SELECTED_ID
LOGICAL :: EXISTS
#endif
VARID=-1
#ifdef UseCDF_CMF
IS_OPTIONAL=.FALSE.
IF (PRESENT(OPTIONAL_VAR)) IS_OPTIONAL=OPTIONAL_VAR
! Load the registry once per process. CMF_V50_ROOT is preferred; CMF_BASE
! supports established namelist launches and the current working directory.
IF (NREG<0) THEN
  NREG=0
  ENV_ROOT=''
  CALL GET_ENVIRONMENT_VARIABLE('CMF_V50_ROOT',ENV_ROOT,STATUS=STATUS)
  IF (STATUS/=0 .OR. LEN_TRIM(ENV_ROOT)==0) ENV_ROOT=TRIM(CMF_BASE)
  IF (LEN_TRIM(ENV_ROOT)==0) ENV_ROOT='.'
  REGISTRY=TRIM(ENV_ROOT)//'/variable_table/map_variables.csv'
  INQUIRE(FILE=TRIM(REGISTRY),EXIST=EXISTS)
  IF (.NOT.EXISTS) THEN
    REGISTRY=TRIM(CMF_BASE)//'/variable_table/map_variables.csv'
    INQUIRE(FILE=TRIM(REGISTRY),EXIST=EXISTS)
  ENDIF
  IF (.NOT.EXISTS) THEN
    REGISTRY='./variable_table/map_variables.csv'
    INQUIRE(FILE=TRIM(REGISTRY),EXIST=EXISTS)
  ENDIF
  IF (.NOT.EXISTS) THEN
    REGISTRY='../variable_table/map_variables.csv'
    INQUIRE(FILE=TRIM(REGISTRY),EXIST=EXISTS)
  ENDIF
  IF (.NOT.EXISTS) THEN
    REGISTRY='../../variable_table/map_variables.csv'
    INQUIRE(FILE=TRIM(REGISTRY),EXIST=EXISTS)
  ENDIF
  IF (.NOT.EXISTS) CALL MAP_UTIL_INPUT_ERROR(TRIM(REGISTRY),'cannot locate runtime map variable registry')
  OPEN(NEWUNIT=UNIT,FILE=TRIM(REGISTRY),STATUS='OLD',ACTION='READ',IOSTAT=IOS)
  IF (IOS/=0) CALL MAP_UTIL_INPUT_ERROR(TRIM(REGISTRY),'cannot open runtime map variable registry')
  READ(UNIT,'(A)',IOSTAT=IOS) LINE
  IF (IOS/=0) CALL MAP_UTIL_INPUT_ERROR(TRIM(REGISTRY),'cannot read registry header')
  CALL SPLIT_CSV_RECORD(TRIM(LINE),HEADER,NFIELDS,STATUS)
  IF (STATUS/=0) CALL MAP_UTIL_INPUT_ERROR(TRIM(REGISTRY),'invalid registry header CSV')
  IDX_FILE=CSV_COLUMN(HEADER,NFIELDS,'filename')
  IDX_NAME=CSV_COLUMN(HEADER,NFIELDS,'name')
  IDX_ALIAS=CSV_COLUMN(HEADER,NFIELDS,'alt_name')
  IF (MIN(IDX_FILE,IDX_NAME,IDX_ALIAS)<1) CALL MAP_UTIL_INPUT_ERROR(TRIM(REGISTRY),'registry requires filename, name, and alt_name columns')
  DO
    READ(UNIT,'(A)',IOSTAT=IOS) LINE
    IF (IOS<0) EXIT
    IF (IOS/=0) CALL MAP_UTIL_INPUT_ERROR(TRIM(REGISTRY),'error reading registry row')
    CALL SPLIT_CSV_RECORD(TRIM(LINE),FIELDS,NFIELDS,STATUS)
    IF (STATUS/=0 .OR. NFIELDS<MAX(IDX_FILE,IDX_NAME,IDX_ALIAS)) &
      CALL MAP_UTIL_INPUT_ERROR(TRIM(REGISTRY),'invalid registry row CSV')
    IF (NREG>=MAX_REGISTRY_ROWS) CALL MAP_UTIL_INPUT_ERROR(TRIM(REGISTRY),'too many registry rows')
    NREG=NREG+1
    REG_PRODUCT(NREG)=TRIM(FIELDS(IDX_FILE))
    REG_NAME(NREG)=TRIM(FIELDS(IDX_NAME))
    REG_ALIAS(NREG)=TRIM(FIELDS(IDX_ALIAS))
  ENDDO
  CLOSE(UNIT)
  WRITE(LOGNAM,*) '[Map I/O] Loaded runtime variable registry: ',TRIM(REGISTRY),' (',NREG,' entries)'
ENDIF

! Exact standard name has highest priority.
STATUS=NF90_INQ_VARID(NCID,TRIM(VARNAME),STANDARD_ID)
IF (STATUS==NF90_NOERR) THEN
  VARID=STANDARD_ID
  RETURN
ENDIF

CALL MAP_UTIL_NORMALIZE_NAME(VARNAME,STANDARD_NORM)
STATUS=NF90_INQUIRE(NCID,NVARIABLES=NVARS)
IF (STATUS/=NF90_NOERR) CALL MAP_UTIL_INPUT_ERROR(TRIM(PRODUCT),'cannot enumerate NetCDF variables')
MATCHES=0; SELECTED_ID=-1
DO I=1,NVARS
  STATUS=NF90_INQUIRE_VARIABLE(NCID,I,NAME=ACTUAL)
  IF (STATUS/=NF90_NOERR) CYCLE
  CALL MAP_UTIL_NORMALIZE_NAME(ACTUAL,ALIAS_NORM)
  IF (TRIM(ALIAS_NORM)/=TRIM(STANDARD_NORM)) CYCLE
  MATCHES=MATCHES+1; SELECTED_ID=I
ENDDO
IF (MATCHES>1) CALL MAP_UTIL_INPUT_ERROR(TRIM(PRODUCT),'normalized standard variable '//TRIM(VARNAME)//' is ambiguous')
IF (MATCHES==1) THEN
  VARID=SELECTED_ID
  CALL MAP_UTIL_REPORT_ALIAS(PRODUCT,VARNAME,VARID,NCID)
  RETURN
ENDIF

PRODUCT_BASE=TRIM(PRODUCT)
POS=INDEX(TRIM(PRODUCT_BASE),'/',BACK=.TRUE.)
IF (POS>0) PRODUCT_BASE=PRODUCT_BASE(POS+1:)
DO ROW=1,NREG
  IF (TRIM(REG_NAME(ROW))/=TRIM(VARNAME)) CYCLE
  IF (.NOT.MAP_UTIL_ROW_MATCH(REG_PRODUCT(ROW),PRODUCT_BASE)) CYCLE
  ALIAS_LIST=TRIM(REG_ALIAS(ROW)); START=1
  DO WHILE (START<=LEN_TRIM(ALIAS_LIST))
    POS=INDEX(ALIAS_LIST(START:),';')
    IF (POS==0) THEN
      ALIAS=TRIM(ADJUSTL(ALIAS_LIST(START:)))
      START=LEN_TRIM(ALIAS_LIST)+1
    ELSE
      ALIAS=TRIM(ADJUSTL(ALIAS_LIST(START:START+POS-2)))
      START=START+POS
    ENDIF
    IF (LEN_TRIM(ALIAS)==0) CYCLE
    CALL MAP_UTIL_NORMALIZE_NAME(ALIAS,ALIAS_NORM)
    DO J=1,NREG
      IF (REG_NAME(J)==REG_NAME(ROW)) CYCLE
      IF (.NOT.MAP_UTIL_ROW_MATCH(REG_PRODUCT(J),PRODUCT_BASE)) CYCLE
      IF (MAP_UTIL_ROW_HAS_NAME(REG_NAME(J),REG_ALIAS(J),ALIAS_NORM)) &
        CALL MAP_UTIL_INPUT_ERROR(TRIM(PRODUCT),'registered alias '//TRIM(ALIAS)//' is ambiguous across logical variables')
    ENDDO
    CANDIDATES=0; SELECTED_ID=-1
    DO I=1,NVARS
      STATUS=NF90_INQUIRE_VARIABLE(NCID,I,NAME=ACTUAL)
      IF (STATUS/=NF90_NOERR) CYCLE
      CALL MAP_UTIL_NORMALIZE_NAME(ACTUAL,STANDARD_NORM)
      IF (TRIM(STANDARD_NORM)==TRIM(ALIAS_NORM)) THEN
        CANDIDATES=CANDIDATES+1; SELECTED_ID=I
      ENDIF
    ENDDO
    IF (CANDIDATES>1) CALL MAP_UTIL_INPUT_ERROR(TRIM(PRODUCT),'registered alias '//TRIM(ALIAS)//' is ambiguous for '//TRIM(VARNAME))
    IF (CANDIDATES==1) THEN
      VARID=SELECTED_ID
      CALL MAP_UTIL_REPORT_ALIAS(PRODUCT,VARNAME,VARID,NCID)
      RETURN
    ENDIF
  ENDDO
ENDDO
IF (IS_OPTIONAL) THEN
  VARID=NF90_ENOTVAR
  RETURN
ENDIF
CALL MAP_UTIL_INPUT_ERROR(TRIM(PRODUCT),'required NetCDF variable '//TRIM(VARNAME)//' not found; inspect variable_table/map_variables.csv')
#endif
END SUBROUTINE MAP_UTIL_RESOLVE_VARID

SUBROUTINE MAP_UTIL_NORMALIZE_NAME(INPUT,OUTPUT)
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: INPUT
CHARACTER(LEN=*),INTENT(OUT) :: OUTPUT
INTEGER(KIND=JPIM) :: I,VALUE
OUTPUT=''
VALUE=0
DO I=1,LEN_TRIM(INPUT)
  IF (INPUT(I:I)==' ' .OR. INPUT(I:I)=='-' .OR. INPUT(I:I)=='_' .OR. INPUT(I:I)=='.') CYCLE
  IF (INPUT(I:I)>='A' .AND. INPUT(I:I)<='Z') THEN
    VALUE=IACHAR(INPUT(I:I))+32
    VALUE=MAX(0,VALUE)
    IF (VALUE>0) THEN
      IF (LEN_TRIM(OUTPUT)<LEN(OUTPUT)) OUTPUT(LEN_TRIM(OUTPUT)+1:LEN_TRIM(OUTPUT)+1)=ACHAR(VALUE)
    ENDIF
  ELSE
    IF (LEN_TRIM(OUTPUT)<LEN(OUTPUT)) OUTPUT(LEN_TRIM(OUTPUT)+1:LEN_TRIM(OUTPUT)+1)=INPUT(I:I)
  ENDIF
ENDDO
END SUBROUTINE MAP_UTIL_NORMALIZE_NAME

LOGICAL FUNCTION MAP_UTIL_PRODUCT_MATCH(PATTERN,PRODUCT)
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: PATTERN,PRODUCT
CHARACTER(LEN=1024) :: BASE,PREFIX,SUFFIX
INTEGER(KIND=JPIM) :: POS,START,STOP
BASE=TRIM(PATTERN); POS=INDEX(TRIM(BASE),'/',BACK=.TRUE.)
IF (POS>0) BASE=BASE(POS+1:)
POS=INDEX(TRIM(BASE),'<')
IF (POS==0) THEN
  MAP_UTIL_PRODUCT_MATCH=TRIM(BASE)==TRIM(PRODUCT); RETURN
ENDIF
PREFIX=''; SUFFIX=''; IF (POS>1) PREFIX=BASE(:POS-1)
STOP=INDEX(TRIM(BASE(POS:)),'>')+POS-1
IF (STOP>POS .AND. STOP<LEN_TRIM(BASE)) SUFFIX=BASE(STOP+1:LEN_TRIM(BASE))
MAP_UTIL_PRODUCT_MATCH=.FALSE.
IF (LEN_TRIM(PRODUCT)<LEN_TRIM(PREFIX)+LEN_TRIM(SUFFIX)) RETURN
IF (LEN_TRIM(PREFIX)>0) THEN
  IF (PRODUCT(:LEN_TRIM(PREFIX))/=TRIM(PREFIX)) RETURN
ENDIF
IF (LEN_TRIM(SUFFIX)>0) THEN
  START=LEN_TRIM(PRODUCT)-LEN_TRIM(SUFFIX)+1
  IF (PRODUCT(START:LEN_TRIM(PRODUCT))/=TRIM(SUFFIX)) RETURN
ENDIF
MAP_UTIL_PRODUCT_MATCH=.TRUE.
END FUNCTION MAP_UTIL_PRODUCT_MATCH

LOGICAL FUNCTION MAP_UTIL_ROW_MATCH(PATTERNS,PRODUCT)
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: PATTERNS,PRODUCT
CHARACTER(LEN=1024) :: PATTERN_LIST,ITEM
INTEGER(KIND=JPIM) :: START,POS
PATTERN_LIST=TRIM(PATTERNS); START=1; MAP_UTIL_ROW_MATCH=.FALSE.
DO WHILE (START<=LEN_TRIM(PATTERN_LIST))
  POS=INDEX(PATTERN_LIST(START:),';')
  IF (POS==0) THEN
    ITEM=TRIM(ADJUSTL(PATTERN_LIST(START:))); START=LEN_TRIM(PATTERN_LIST)+1
  ELSE
    ITEM=TRIM(ADJUSTL(PATTERN_LIST(START:START+POS-2))); START=START+POS
  ENDIF
  IF (MAP_UTIL_PRODUCT_MATCH(ITEM,PRODUCT)) THEN
    MAP_UTIL_ROW_MATCH=.TRUE.; RETURN
  ENDIF
ENDDO
END FUNCTION MAP_UTIL_ROW_MATCH

LOGICAL FUNCTION MAP_UTIL_ROW_HAS_NAME(STANDARD,ALIASES,TARGET)
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: STANDARD,ALIASES,TARGET
CHARACTER(LEN=1024) :: ALIAS_LIST,ALIAS_NAME,NORMALIZED
INTEGER(KIND=JPIM) :: START,POS
CALL MAP_UTIL_NORMALIZE_NAME(STANDARD,NORMALIZED)
IF (TRIM(NORMALIZED)==TRIM(TARGET)) THEN
  MAP_UTIL_ROW_HAS_NAME=.TRUE.; RETURN
ENDIF
ALIAS_LIST=TRIM(ALIASES); START=1; MAP_UTIL_ROW_HAS_NAME=.FALSE.
DO WHILE (START<=LEN_TRIM(ALIAS_LIST))
  POS=INDEX(ALIAS_LIST(START:),';')
  IF (POS==0) THEN
    ALIAS_NAME=TRIM(ADJUSTL(ALIAS_LIST(START:))); START=LEN_TRIM(ALIAS_LIST)+1
  ELSE
    ALIAS_NAME=TRIM(ADJUSTL(ALIAS_LIST(START:START+POS-2))); START=START+POS
  ENDIF
  CALL MAP_UTIL_NORMALIZE_NAME(ALIAS_NAME,NORMALIZED)
  IF (TRIM(NORMALIZED)==TRIM(TARGET)) THEN
    MAP_UTIL_ROW_HAS_NAME=.TRUE.; RETURN
  ENDIF
ENDDO
END FUNCTION MAP_UTIL_ROW_HAS_NAME

SUBROUTINE MAP_UTIL_REPORT_ALIAS(PRODUCT,VARNAME,VARID,NCID)
#ifdef UseCDF_CMF
USE NETCDF
#endif
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: PRODUCT,VARNAME
INTEGER(KIND=JPIM),INTENT(IN) :: VARID,NCID
#ifdef UseCDF_CMF
CHARACTER(LEN=1024) :: ACTUAL
INTEGER(KIND=JPIM) :: STATUS
STATUS=NF90_INQUIRE_VARIABLE(NCID,VARID,NAME=ACTUAL)
IF (STATUS==NF90_NOERR) WRITE(LOGNAM,*) '[Map I/O] ',TRIM(PRODUCT),': ',TRIM(VARNAME),' resolved to ',TRIM(ACTUAL)
#endif
END SUBROUTINE MAP_UTIL_REPORT_ALIAS

!####################################################################
! Principal model procedures
! -- CMF_MAPS_NMLIST : Read map input settings from the namelist
! -- CMF_RIVMAP_INIT : Initialize the river network and computation sequence
! -- CMF_TOPO_INIT   : Initialize topography and derived map parameters
!
! Shared module-level utilities
! -- MAP_UTIL_INPUT_ERROR : Report a fatal Map input error
! -- MAP_UTIL_INPUT_KIND  : Identify an individual Map file format
! -- MAP_UTIL_READ_REAL2D : Read an individual real-valued Binary/NetCDF raster
! -- MAP_UTIL_READ_INT2D  : Read an individual integer-valued Binary/NetCDF raster
! -- MAP_UTIL_NCERROR     : Report a contextual NetCDF error and stop (UseCDF_CMF)
! -- MAP_UTIL_RESOLVE_VARID: Resolve a registered standard/alternative NetCDF variable name
!####################################################################
SUBROUTINE CMF_MAPS_NMLIST
! Read Map input settings from the model namelist.
! -- Called from CMF_DRV_NMLIST
USE YOS_CMF_INPUT,      ONLY: CSETFILE,NSETFILE,LMEANSL,LGDWDLY
USE CMF_UTILS_MOD,      ONLY: INQUIRE_FID

IMPLICIT NONE
!================================================
!*** 1. Open the namelist file
WRITE(LOGNAM,*) ""
WRITE(LOGNAM,*) "!---------------------!"
WRITE(LOGNAM,*) 'CMF::MAPS_NMLIST: START read Map input settings'

NSETFILE=INQUIRE_FID()
OPEN(NSETFILE,FILE=CSETFILE,STATUS="OLD")
WRITE(LOGNAM,*) "CMF::MAPS_NMLIST: namelist OPEN in unit: ", TRIM(CSETFILE), NSETFILE

!*** 2. Set default map files and options
CNEXTXY="./nextxy.nc"
CGRAREA="./ctmare.nc"
CELEVTN="./elevtn.nc"
CNXTDST="./nxtdst.nc"
CRIVLEN="./rivlen.nc"
CFLDHGT="./fldhgt.nc"

CRIVWTH="./rivwth.nc"
CRIVHGT="./rivhgt.nc"
CRIVMAN="./rivman.nc"

CPTHOUT="./bifprm.csv"
CGDWDLY="NONE"
CMEANSL="NONE"

CMPIREG="NONE"

LMAPCDF=.FALSE.
CRIVCLINC="NONE"
CRIVPARNC="NONE"
CMEANSLNC="NONE"
CMPIREGNC="NONE"

!*** 3. Read and report user-defined map settings
REWIND(NSETFILE)
READ(NSETFILE,NML=NMAP)

#ifndef UseCDF_CMF
IF ( LMAPCDF ) THEN
  WRITE(LOGNAM,*) 'ERROR [CMF::MAPS_NMLIST]: LMAPCDF=.TRUE. requires a UseCDF_CMF build.'
  STOP 9
ENDIF
#endif

WRITE(LOGNAM,*)     "CMF::MAPS_NMLIST: NMAP settings"
WRITE(LOGNAM,*)     "  LMAPCDF:   ", LMAPCDF
IF( LMAPCDF )THEN
  WRITE(LOGNAM,*)   "  CRIVCLINC: ", TRIM(CRIVCLINC)
  WRITE(LOGNAM,*)   "  CRIVPARNC: ", TRIM(CRIVPARNC)
  IF( LMEANSL ) THEN
    WRITE(LOGNAM,*) "  CMEANSLNC: ", TRIM(CMEANSLNC)
  ENDIF
#ifdef UseMPI_CMF
    WRITE(LOGNAM,*) "  CMPIREGNC:   ", TRIM(CMPIREGNC)
#endif
ELSE
  WRITE(LOGNAM,*)   "  CNEXTXY:   ", TRIM(CNEXTXY)
  WRITE(LOGNAM,*)   "  CGRAREA:   ", TRIM(CGRAREA)
  WRITE(LOGNAM,*)   "  CELEVTN:   ", TRIM(CELEVTN)
  WRITE(LOGNAM,*)   "  CNXTDST:   ", TRIM(CNXTDST)
  WRITE(LOGNAM,*)   "  CRIVLEN:   ", TRIM(CRIVLEN)
  WRITE(LOGNAM,*)   "  CFLDHGT:   ", TRIM(CFLDHGT)

  WRITE(LOGNAM,*)   "  CRIVWTH:   ", TRIM(CRIVWTH)
  WRITE(LOGNAM,*)   "  CRIVHGT:   ", TRIM(CRIVHGT)
  WRITE(LOGNAM,*)   "  CRIVMAN:   ", TRIM(CRIVMAN)

  WRITE(LOGNAM,*)   "  CPTHOUT:   ", TRIM(CPTHOUT)
  IF( LGDWDLY )THEN
    WRITE(LOGNAM,*) "  CGDWDLY:    ",TRIM(CGDWDLY)
  ENDIF
  IF( LMEANSL )THEN
    WRITE(LOGNAM,*) "  CMEANSL:   ", TRIM(CMEANSL)
  ENDIF
#ifdef UseMPI_CMF
    WRITE(LOGNAM,*) "  CMPIREG:   ", TRIM(CMPIREG)
#endif
ENDIF

CLOSE(NSETFILE)

WRITE(LOGNAM,*) 'CMF::MAPS_NMLIST: END'
WRITE(LOGNAM,*) "!---------------------!"

END SUBROUTINE CMF_MAPS_NMLIST
!####################################################################





!####################################################################
SUBROUTINE CMF_RIVMAP_INIT
! Initialize the river network, partition, computation sequence, and bifurcations.
!
! Internal subroutines:
!+ READ_MAP_FILES : Read the individual river-network map and derive coordinates
!+ READ_MAP_CDF   : Read the legacy consolidated NetCDF river-network map
!+ CALC_REGION    : Assign cells to computational regions
!+ CALC_1D_SEQ    : Construct the upstream-to-downstream computation sequence
!+ READ_BIFPARAM  : Read bifurcation pathways and build per-cell pathway lists
USE YOS_CMF_INPUT,      ONLY: TMPNAM, NX,NY,NLFP, LPTHOUT, LDAMOUT
USE YOS_CMF_MAP,        ONLY: I2NEXTX,I2NEXTY, I2REGION, REGIONALL,REGIONTHIS, &
                            & I1SEQX, I1SEQY,  I1NEXT,  I2VECTOR, D1LON,    D1LAT,      &
                            & NSEQRIV,NSEQALL, NSEQMAX, NPTHOUT,  NPTHLEV
USE YOS_CMF_MAP,        ONLY: I1UPST, I1UPN, I1P_OUT, I1P_OUTN, I1P_INF, I1P_INFN
USE CMF_UTILS_MOD,      ONLY: INQUIRE_FID
#ifdef UseMPI_CMF
USE CMF_CTRL_MPI_MOD,    ONLY: CMF_MPI_VALIDATE_VECTOR
#endif

IMPLICIT NONE
!================================================
WRITE(LOGNAM,*) ""
WRITE(LOGNAM,*) "!---------------------!"
WRITE(LOGNAM,*) 'CMF::RIVMAP_INIT: START river network initialization'

!*** 1. Allocate the grid and coordinate arrays
ALLOCATE( I2NEXTX(NX,NY) )
ALLOCATE( I2NEXTY(NX,NY) )
ALLOCATE( I2REGION(NX,NY) )
ALLOCATE( D1LON(NX) )
ALLOCATE( D1LAT(NY) )

!*** 2. Read connectivity and derive cell-center coordinates
WRITE(LOGNAM,*) 'CMF::RIVMAP_INIT: read nextXY & set lat lon'
IF( LMAPCDF )THEN
#ifdef UseCDF_CMF
  CALL READ_MAP_CDF
#else
  WRITE(LOGNAM,*) 'ERROR [CMF::RIVMAP_INIT]: legacy consolidated NetCDF Map input requires a UseCDF_CMF build.'
  STOP 9
#endif
ELSE
  CALL READ_MAP_FILES
ENDIF

!*** 3. Assign computational regions
WRITE(LOGNAM,*) 'CMF::RIVMAP_INIT: calc region'
CALL CALC_REGION

!*** 4. Build the river-cell computation sequence
WRITE(LOGNAM,*) 'CMF::RIVMAP_INIT: calculate 1d river sequence'

CALL CALC_1D_SEQ                                  !! 2D map to 1D vector conversion. for faster calculation
#ifdef UseMPI_CMF
CALL CMF_MPI_VALIDATE_VECTOR(I1SEQX,I1SEQY,I2REGION,I2VECTOR,NSEQRIV,NSEQALL,NSEQMAX)
#endif

WRITE(LOGNAM,*) 'CMF::RIVMAP_INIT: NSEQRIV=',NSEQRIV
WRITE(LOGNAM,*) 'CMF::RIVMAP_INIT: NSEQALL=',NSEQALL
WRITE(LOGNAM,*) 'CMF::RIVMAP_INIT: NSEQMAX=',NSEQMAX

!*** 5. Write map dimensions for distributed-output assembly
IF( REGIONTHIS==1 )THEN
  TMPNAM=INQUIRE_FID()
  OPEN(TMPNAM,FILE='./mapdata.txt',FORM='FORMATTED')
  WRITE(TMPNAM,*) 'NX',        NX
  WRITE(TMPNAM,*) 'NY',        NY
  WRITE(TMPNAM,*) 'NLFP',      NLFP
  WRITE(TMPNAM,*) 'REGIONALL', REGIONALL
  WRITE(TMPNAM,*) 'NSEQMAX',   NSEQMAX
  CLOSE(TMPNAM)
ENDIF

!*** 6. Initialize optional bifurcation pathways
NPTHOUT=1  !! tentative number
NPTHLEV=1
IF( LPTHOUT )THEN
  WRITE(LOGNAM,*) 'CMF::RIVMAP_INIT: read bifurcation channel setting'
  CALL READ_BIFPARAM
ENDIF

IF(LDAMOUT)THEN
  ! Keep map ownership labels until the rank-local reservoir list is built.
  DEALLOCATE(I2NEXTX,I2NEXTY)
ELSE
  DEALLOCATE(I2NEXTX,I2NEXTY,I2REGION)
ENDIF

WRITE(LOGNAM,*) 'CMF::RIVMAP_INIT: END'
WRITE(LOGNAM,*) "!---------------------!"

CONTAINS
!####################################################################

!==========================================================
!+ READ_MAP_FILES : Read the individual river-network map and derive coordinates
!+ READ_MAP_CDF   : Read the legacy consolidated NetCDF river-network map
!+ CALC_REGION    : Assign cells to computational regions
!+ CALC_1D_SEQ    : Construct the upstream-to-downstream computation sequence
!+ READ_BIFPARAM  : Read bifurcation pathways and build per-cell pathway lists
!==========================================================
SUBROUTINE READ_MAP_FILES
! Read river connectivity from an individual Binary or NetCDF file.
USE YOS_CMF_INPUT,      ONLY: WEST,EAST,NORTH,SOUTH

IMPLICIT NONE
!* local variables
INTEGER(KIND=JPIM),SAVE     :: IX,IY
!==========================================================
!*** 1. Read river connectivity
WRITE(LOGNAM,*) '  READ_MAP_FILES: read nextxy from ',TRIM(CNEXTXY)
CALL MAP_UTIL_READ_INT2D(CNEXTXY,'nextxy.nc','nextx',I2NEXTX,1,'CMF::RIVMAP_INIT')
CALL MAP_UTIL_READ_INT2D(CNEXTXY,'nextxy.nc','nexty',I2NEXTY,2,'CMF::RIVMAP_INIT')

!*** 2. Derive cell-center coordinates for regular geographic grids
! Skip non-geographic maps based on their coordinate bounds.
IF( WEST>=-180._JPRB .and. EAST<=360._JPRB .and. &
    SOUTH>=-90._JPRB .and. NORTH<=90._JPRB )THEN
  !$OMP PARALLEL DO
  DO IX=1,NX
    D1LON(IX)=WEST +(REAL(IX,KIND=JPRB)-0.5_JPRB)*(EAST-WEST)  /REAL(NX,KIND=JPRB)
  ENDDO
  !$OMP END PARALLEL DO
  !$OMP PARALLEL DO
  DO IY=1,NY
    D1LAT(IY)=NORTH-(REAL(IY,KIND=JPRB)-0.5_JPRB)*(NORTH-SOUTH)/REAL(NY,KIND=JPRB)
  ENDDO
  !$OMP END PARALLEL DO
ENDIF

END SUBROUTINE READ_MAP_FILES
!==========================================================
!+
!+
!+
!==========================================================
#ifdef UseCDF_CMF
SUBROUTINE READ_MAP_CDF
! Read connectivity and coordinates from the legacy consolidated NetCDF file.
USE NETCDF

IMPLICIT NONE
!* local variables
INTEGER(KIND=JPIM)              :: NCID,VARID
!================================================
WRITE(LOGNAM,*)'  READ_MAP_CDF: read nextxy from ', TRIM(CRIVCLINC)

CALL MAP_UTIL_NCERROR (NF90_OPEN(CRIVCLINC,NF90_NOWRITE,NCID),'opening '//TRIM(CRIVCLINC), &
                       'CMF::RIVMAP_INIT/READ_MAP_CDF')

!*** 1. Read river connectivity
CALL MAP_UTIL_RESOLVE_VARID(NCID,'nextxy.nc','nextx',VARID)
CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,I2NEXTX),'reading nextx', 'CMF::RIVMAP_INIT/READ_MAP_CDF' )

CALL MAP_UTIL_RESOLVE_VARID(NCID,'nextxy.nc','nexty',VARID)
CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,I2NEXTY),'reading nexty', 'CMF::RIVMAP_INIT/READ_MAP_CDF' )

!*** 2. Read cell-center coordinates
CALL MAP_UTIL_NCERROR ( NF90_INQ_VARID(NCID,'lat',VARID),'getting id', 'CMF::RIVMAP_INIT/READ_MAP_CDF' )
CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,D1LAT),'reading lat', 'CMF::RIVMAP_INIT/READ_MAP_CDF' )

CALL MAP_UTIL_NCERROR ( NF90_INQ_VARID(NCID,'lon',VARID),'getting id', 'CMF::RIVMAP_INIT/READ_MAP_CDF' )
CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,D1LON),'reading lon', 'CMF::RIVMAP_INIT/READ_MAP_CDF' )

CALL MAP_UTIL_NCERROR( NF90_CLOSE(NCID),'closing '//TRIM(CRIVCLINC), 'CMF::RIVMAP_INIT/READ_MAP_CDF')

END SUBROUTINE READ_MAP_CDF
#endif
!==========================================================
!+
!+
!+
!==========================================================
SUBROUTINE CALC_REGION
! Assign map cells to the active computational regions and count their sizes.
USE YOS_CMF_INPUT,           ONLY: IMIS
#ifdef UseMPI_CMF
USE CMF_CTRL_MPI_MOD,         ONLY: CMF_MPI_VALIDATE_REGION_MAP
#endif
#ifdef UseCDF_CMF
USE NETCDF
#endif

IMPLICIT NONE
!* local variables
INTEGER(KIND=JPIM),ALLOCATABLE  :: REGIONGRID(:)
!

INTEGER(KIND=JPIM),SAVE         :: IX,IY
INTEGER(KIND=JPIM),SAVE         :: IREGION
INTEGER(KIND=JPIM),SAVE         :: NSEQMAX_MPI

#ifdef UseMPI_CMF
#ifdef UseCDF_CMF
INTEGER(KIND=JPIM)              :: NCID
INTEGER(KIND=JPIM)              :: VARID
#endif
#endif
!$OMP THREADPRIVATE               (IX)
!================================================
WRITE(LOGNAM,*) '  CALC_REGION: assign region codes'

!*** 1. Initialize valid river cells in the default region
! Without an MPI region map, all valid cells remain assigned to region 1.
REGIONALL=1
I2REGION(:,:)=IMIS
!$OMP PARALLEL DO
DO IY=1, NY
  DO IX=1, NX
    IF( I2NEXTX(IX,IY)/=IMIS ) THEN
      I2REGION(IX,IY)=1
    ENDIF
  END DO
END DO
!$OMP END PARALLEL DO

!*** 2. Read the MPI region map when MPI is enabled
! The largest region ID determines the extent of region-indexed arrays.
#ifdef UseMPI_CMF
  IF ( LMAPCDF ) THEN
#ifdef UseCDF_CMF
    CALL MAP_UTIL_NCERROR (NF90_OPEN(CMPIREGNC,NF90_NOWRITE,NCID),'opening '//TRIM(CMPIREGNC), &
                           'CMF::RIVMAP_INIT/CALC_REGION')
    CALL MAP_UTIL_RESOLVE_VARID(NCID,'mpireg.nc','mpireg',VARID)
    CALL MAP_UTIL_NCERROR (NF90_GET_VAR(NCID,VARID,I2REGION),'reading mpireg', &
                           'CMF::RIVMAP_INIT/CALC_REGION')
    CALL MAP_UTIL_NCERROR (NF90_CLOSE(NCID),'closing '//TRIM(CMPIREGNC), 'CMF::RIVMAP_INIT/CALC_REGION')
#else
    WRITE(LOGNAM,*) 'ERROR [CMF::RIVMAP_INIT/CALC_REGION]: legacy consolidated NetCDF MPI map requires a UseCDF_CMF build.'
    STOP 9
#endif
  ELSE
    CALL MAP_UTIL_READ_INT2D(CMPIREG,'mpireg.nc','mpireg',I2REGION,CONTEXT='CMF::RIVMAP_INIT')
  ENDIF

  REGIONALL=1
!$OMP PARALLEL DO REDUCTION(max:REGIONALL)
  DO IY=1, NY
    DO IX=1, NX
      REGIONALL=MAX( REGIONALL, I2REGION(IX,IY) )
    END DO
  END DO
!$OMP END PARALLEL DO
  CALL CMF_MPI_VALIDATE_REGION_MAP(I2REGION,I2NEXTX,REGIONALL,REGIONTHIS)
#endif


!*** 3. Count cells by region and determine per-region sizing
! NSEQMAX is this process's region size; NSEQMAX_MPI records the largest region size.
WRITE(LOGNAM,*)'  CALC_REGION: count cells in each region'
ALLOCATE(REGIONGRID(REGIONALL))
REGIONGRID(:)=0
!! OMP reduction operation for array might not be available in some environment
DO IY=1, NY
  DO IX=1, NX
    IF( I2REGION(IX,IY)>0 ) THEN
      IREGION=I2REGION(IX,IY)
      REGIONGRID(IREGION)=REGIONGRID(IREGION)+1
    ENDIF
  END DO
END DO

NSEQMAX=0
NSEQMAX_MPI=0
DO IREGION=1, REGIONALL
  IF( IREGION==REGIONTHIS ) NSEQMAX=REGIONGRID(IREGION)
  NSEQMAX_MPI=MAX(NSEQMAX,REGIONGRID(IREGION))  !! maximum nseqmax among all MPI region
END DO

WRITE(LOGNAM,*) '  CALC_REGION: REGIONALL= ', REGIONALL
WRITE(LOGNAM,*) '  CALC_REGION: NSEQMAX='   , NSEQMAX
WRITE(LOGNAM,*) '  CALC_REGION: NSEQMAX_MPI=', NSEQMAX_MPI

END SUBROUTINE CALC_REGION
!==========================================================
!+
!+
!+
!==========================================================
SUBROUTINE CALC_1D_SEQ
! Build the river-cell sequence used to process upstream cells before downstream cells.
USE YOS_CMF_INPUT,           ONLY: IMIS

IMPLICIT NONE
!* local variables
INTEGER(KIND=JPIM)              :: IX,IY,JX,JY,ISEQ,JSEQ,ISEQ1,ISEQ2,AGAIN
INTEGER(KIND=JPIM)              :: UPNMAX

INTEGER(KIND=JPIM),ALLOCATABLE  :: NUPST(:,:), UPNOW(:,:)
!================================================
WRITE(LOGNAM,*) '  CALC_1D_SEQ: convert 2D map to 1D sequence'

ALLOCATE( NUPST(NX,NY) )
ALLOCATE( UPNOW(NX,NY) )

ALLOCATE( I1SEQX(NSEQMAX) )
ALLOCATE( I1SEQY(NSEQMAX) )
ALLOCATE( I1NEXT(NSEQMAX) )
ALLOCATE( I2VECTOR(NX,NY) )
I1SEQX(:)=0
I1SEQY(:)=0
I1NEXT(:)=0
I2VECTOR(:,:)=0

!*** 1. Count incoming river links at each downstream cell
NUPST(:,:)=0
UPNOW(:,:)=0
UPNMAX=0
DO IY=1, NY
  DO IX=1, NX
    IF( I2NEXTX(IX,IY).GT.0 .and. I2REGION(IX,IY)==REGIONTHIS )THEN
      JX=I2NEXTX(IX,IY)
      JY=I2NEXTY(IX,IY)
      NUPST(JX,JY)=NUPST(JX,JY)+1
      UPNMAX=max(UPNMAX,NUPST(JX,JY))
    ENDIF
  END DO
END DO

!*** 2. Seed the sequence with cells that have no incoming river links
ISEQ=0
DO IY=1, NY
  DO IX=1, NX
    IF( I2NEXTX(IX,IY).GT.0 .and. I2REGION(IX,IY)==REGIONTHIS )THEN
      IF( NUPST(IX,IY)==UPNOW(IX,IY) )THEN
        ISEQ=ISEQ+1
        I1SEQX(ISEQ)=IX
        I1SEQY(ISEQ)=IY
        I2VECTOR(IX,IY)=ISEQ
      ENDIF
    ENDIF
  END DO
END DO
ISEQ1=1
ISEQ2=ISEQ

AGAIN=1
!*** 3. Extend the sequence downstream
! A downstream cell is appended only after every incoming river link is processed.
DO WHILE( AGAIN==1 )
  AGAIN=0
  JSEQ=ISEQ2
  DO ISEQ=ISEQ1, ISEQ2
    IX=I1SEQX(ISEQ)
    IY=I1SEQY(ISEQ)
    JX=I2NEXTX(IX,IY)
    JY=I2NEXTY(IX,IY)
    UPNOW(JX,JY)=UPNOW(JX,JY)+1
    IF( UPNOW(JX,JY)==NUPST(JX,JY) .and. I2NEXTX(JX,JY)>0 )THEN
      JSEQ=JSEQ+1
      I1SEQX(JSEQ)=JX
      I1SEQY(JSEQ)=JY
      I2VECTOR(JX,JY)=JSEQ
      AGAIN=1
    ENDIF
  END DO
  ISEQ1=ISEQ2+1
  ISEQ2=JSEQ
END DO
NSEQRIV=JSEQ    !! END OF RIVER-LINK GRID

ISEQ=NSEQRIV
!*** 4. Append river-mouth cells after river-link cells
DO IY=1, NY
  DO IX=1, NX
    IF( I2NEXTX(IX,IY).LT.0 .AND. I2NEXTX(IX,IY).NE.IMIS .AND. I2REGION(IX,IY)==REGIONTHIS )THEN
      ISEQ=ISEQ+1
      I1SEQX(ISEQ)=IX
      I1SEQY(ISEQ)=IY
      I2VECTOR(IX,IY)=ISEQ
    ENDIF
  END DO
END DO
NSEQALL=ISEQ    !! END OF RIVER-MOUTH GRID

!*** 5. Convert downstream map coordinates to sequence indices
DO ISEQ=1, NSEQALL
  IX=I1SEQX(ISEQ)
  IY=I1SEQY(ISEQ)
  IF( I2NEXTX(IX,IY)>0 )THEN
    JX=I2NEXTX(IX,IY)
    JY=I2NEXTY(IX,IY)
    I1NEXT(ISEQ)=I2VECTOR(JX,JY)
  ELSE
    I1NEXT(ISEQ)=I2NEXTX(IX,IY)
  ENDIF
END DO

DEALLOCATE(NUPST,UPNOW)

WRITE(LOGNAM,*) '  CALC_1D_SEQ: NSEQRIV='   , NSEQRIV
WRITE(LOGNAM,*) '  CALC_1D_SEQ: NSEQALL='   , NSEQALL

!*** 6. Build the inverse upstream-cell list for each river cell
!!IF( LSPAMAT )THEN
  WRITE(LOGNAM,*) '  CALC_1D_SEQ: upstream matrix size', UPNMAX
  ALLOCATE(I1UPST(NSEQMAX,UPNMAX),I1UPN(NSEQMAX))
  I1UPST(:,:)=-9999
  I1UPN(:)=0
  DO ISEQ=1, NSEQRIV
    JSEQ=I1NEXT(ISEQ)
    I1UPN(JSEQ)=I1UPN(JSEQ)+1
    I1UPST(JSEQ,I1UPN(JSEQ))=ISEQ
  END DO
!!ENDIF

END SUBROUTINE CALC_1D_SEQ
!==========================================================
!+
!+
!+
!==========================================================
SUBROUTINE READ_BIFPARAM
! Read bifurcation pathways and build their per-cell input and output lists.
USE YOS_CMF_INPUT,      ONLY: PMANRIV, PMANFLD
USE YOS_CMF_MAP,        ONLY: NPTHOUT, NPTHLEV, PTH_UPST, PTH_DOWN,&
                            & PTH_DST, PTH_ELV, PTH_WTH,  PTH_MAN, NSEQMAX, &
                            & PTH_ID,PTH_IX,PTH_IY,PTH_JX,PTH_JY,PTH_IBSN,PTH_JBSN, &
                            & PTH_ELEVTN,PTH_DEPTH,PTH_START_LAT,PTH_START_LON,PTH_END_LAT,PTH_END_LON
USE CMF_UTILS_MOD,      ONLY: INQUIRE_FID,SPLIT_CSV_RECORD,CSV_COLUMN

IMPLICIT NONE
!* local variables
INTEGER(KIND=JPIM)          :: IX,IY, JX,JY, ISEQ, JSEQ

INTEGER(KIND=JPIM)          :: IPTH,  ILEV,  NPTHOUT1
REAL(KIND=JPRB)             :: PELV,  PWTH,  PDPH

INTEGER(KIND=JPIM)          :: ONMAX,  INMAX
INTEGER(KIND=JPIM)          :: OCOUNT(NSEQMAX),  ICOUNT(NSEQMAX)
INTEGER(KIND=JPIM)          :: IFORMAT,IOS
CHARACTER(LEN=8)             :: EXTENSION
!================================================
WRITE(LOGNAM,*)"  READ_BIFPARAM: read bifurcation parameters from ", TRIM(CPTHOUT)

!*** 1. Select format from the configured filename suffix.
EXTENSION=''
IF (LEN_TRIM(CPTHOUT)>=4) EXTENSION=CPTHOUT(LEN_TRIM(CPTHOUT)-3:LEN_TRIM(CPTHOUT))
SELECT CASE (TRIM(EXTENSION))
  CASE ('.csv','.CSV'); IFORMAT=2
  CASE ('.txt','.TXT'); IFORMAT=1
  CASE DEFAULT
    IF (LEN_TRIM(CPTHOUT)>=3) THEN
      IF (CPTHOUT(LEN_TRIM(CPTHOUT)-2:LEN_TRIM(CPTHOUT))=='.nc' .OR. &
          CPTHOUT(LEN_TRIM(CPTHOUT)-2:LEN_TRIM(CPTHOUT))=='.NC') THEN
        IFORMAT=3
      ELSE
        WRITE(LOGNAM,*) 'ERROR [READ_BIFPARAM]: unsupported file extension: ',TRIM(CPTHOUT)
        STOP 9
      ENDIF
    ELSE
      WRITE(LOGNAM,*) 'ERROR [READ_BIFPARAM]: unsupported file extension: ',TRIM(CPTHOUT)
      STOP 9
    ENDIF
END SELECT

!*** 2. Read each format into the same table-shaped arrays.
IF (IFORMAT==1) THEN
  TMPNAM=INQUIRE_FID()
  OPEN(TMPNAM,FILE=CPTHOUT,FORM='FORMATTED',STATUS='OLD',IOSTAT=IOS)
  IF (IOS/=0) THEN
    WRITE(LOGNAM,*) 'ERROR [READ_BIFPARAM]: cannot open ',TRIM(CPTHOUT)
    STOP 9
  ENDIF
  NPTHOUT=0; NPTHLEV=0
  READ(TMPNAM,*,IOSTAT=IOS) NPTHOUT,NPTHLEV
  IF (IOS/=0 .OR. NPTHOUT<1 .OR. NPTHLEV<1) THEN
    WRITE(LOGNAM,*) 'ERROR [READ_BIFPARAM]: invalid TXT dimensions in ',TRIM(CPTHOUT)
    STOP 9
  ENDIF
  ALLOCATE(PTH_ID(NPTHOUT),PTH_IX(NPTHOUT),PTH_IY(NPTHOUT),PTH_JX(NPTHOUT),PTH_JY(NPTHOUT))
  ALLOCATE(PTH_IBSN(NPTHOUT),PTH_JBSN(NPTHOUT),PTH_ELEVTN(NPTHOUT),PTH_DEPTH(NPTHOUT))
  ALLOCATE(PTH_START_LAT(NPTHOUT),PTH_START_LON(NPTHOUT),PTH_END_LAT(NPTHOUT),PTH_END_LON(NPTHOUT))
  ALLOCATE(PTH_DST(NPTHOUT),PTH_WTH(NPTHOUT,NPTHLEV))
  DO IPTH=1,NPTHOUT
    READ(TMPNAM,*,IOSTAT=IOS) PTH_IX(IPTH),PTH_IY(IPTH),PTH_JX(IPTH),PTH_JY(IPTH), &
      PTH_DST(IPTH),PTH_ELEVTN(IPTH),PTH_DEPTH(IPTH),(PTH_WTH(IPTH,ILEV),ILEV=1,NPTHLEV), &
      PTH_START_LAT(IPTH),PTH_START_LON(IPTH),PTH_IBSN(IPTH),PTH_JBSN(IPTH)
    IF (IOS/=0) THEN
      WRITE(LOGNAM,*) 'ERROR [READ_BIFPARAM]: malformed TXT row ',IPTH,' in ',TRIM(CPTHOUT)
      STOP 9
    ENDIF
    PTH_ID(IPTH)=IPTH
    ! Legacy TXT does not carry unit-catchment outlet coordinates.
    PTH_END_LAT(IPTH)=-9999._JPRB; PTH_END_LON(IPTH)=-9999._JPRB
  ENDDO
  CALL LOAD_LEGACY_OUTLET_COORDS(PTH_JX,PTH_JY,PTH_END_LON,PTH_END_LAT)
  CLOSE(TMPNAM)
ELSEIF (IFORMAT==2) THEN
  CALL READ_BIFPARAM_CSV
ELSE
#ifdef UseCDF_CMF
  CALL READ_BIFPARAM_NC
#else
  WRITE(LOGNAM,*) 'ERROR [READ_BIFPARAM]: NetCDF input requires a UseCDF_CMF build: ',TRIM(CPTHOUT)
  STOP 9
#endif
ENDIF

WRITE(LOGNAM,*) "  READ_BIFPARAM: channel dimensions", NPTHOUT, NPTHLEV
SELECT CASE (IFORMAT)
  CASE (1); WRITE(LOGNAM,*) '  READ_BIFPARAM: format=legacy TXT'
  CASE (2); WRITE(LOGNAM,*) '  READ_BIFPARAM: format=CSV'
  CASE (3); WRITE(LOGNAM,*) '  READ_BIFPARAM: format=NetCDF'
END SELECT

!*** 3. Allocate the model's numerical pathway arrays.
ALLOCATE( PTH_UPST(NPTHOUT) )
ALLOCATE( PTH_DOWN(NPTHOUT) )
ALLOCATE( PTH_ELV(NPTHOUT,NPTHLEV) )
ALLOCATE( PTH_MAN(NPTHLEV)  )

OCOUNT(:)=0
ICOUNT(:)=0

!*** 4. Map endpoints and derive each layer elevation (same calculation for every format).
NPTHOUT1=0
DO IPTH=1, NPTHOUT
  IX=PTH_IX(IPTH); IY=PTH_IY(IPTH); JX=PTH_JX(IPTH); JY=PTH_JY(IPTH)
  IF (MIN(IX,IY,JX,JY)<1 .OR. IX>NX .OR. JX>NX .OR. IY>NY .OR. JY>NY) THEN
    CALL BIFPARAM_ERROR('path endpoint index is outside the map grid at row '//TRIM(INT_TO_TEXT(IPTH)))
  ENDIF
  PELV=PTH_ELEVTN(IPTH); PDPH=PTH_DEPTH(IPTH)
  PTH_UPST(IPTH)=I2VECTOR(IX,IY)
  PTH_DOWN(IPTH)=I2VECTOR(JX,JY)
  ! Only pathways with both endpoints in the active domain contribute to per-cell counts.
  IF (PTH_UPST(IPTH) > 0 .AND. PTH_DOWN(IPTH) > 0) THEN
    NPTHOUT1=NPTHOUT1+1
    ISEQ=PTH_UPST(IPTH)
    JSEQ=PTH_DOWN(IPTH)
    OCOUNT(ISEQ)=OCOUNT(ISEQ)+1
    ICOUNT(JSEQ)=ICOUNT(JSEQ)+1
  ENDIF

  DO ILEV=1, NPTHLEV
    IF( ILEV==1 )THEN            !!ILEV=1: water channel bifurcation. consider bifurcation channel depth
      PWTH=PTH_WTH(IPTH,ILEV)
      IF( PWTH>0 )then
        PTH_ELV(IPTH,ILEV)=PELV - PDPH
      ELSE
        PTH_ELV(IPTH,ILEV)=1.E20
      ENDIF
    ELSE
      PWTH=PTH_WTH(IPTH,ILEV)
      IF( PWTH>0 )then
        PTH_ELV(IPTH,ILEV)=PELV + ILEV - 2.0    !! ILEV=2: bank top level 
      ELSE
        PTH_ELV(IPTH,ILEV)=1.E20
      ENDIF
    ENDIF
  END DO
END DO

!*** 5. Assign roughness by pathway layer
DO ILEV=1, NPTHLEV
  IF( ILEV==1 )THEN
    PTH_MAN(ILEV)=PMANRIV
  ELSE
    PTH_MAN(ILEV)=PMANFLD
  ENDIF
END DO

IF (NPTHOUT /= NPTHOUT1) THEN
  WRITE(LOGNAM,*) 'WARNING [CMF::RIVMAP_INIT/READ_BIFPARAM]: bifurcation channels outside the active domain. Valid:', NPTHOUT1
ENDIF

!*** 6. Size and populate per-cell pathway index lists
! The first pass counts valid endpoints so each list can be allocated to its local maximum.
!!IF( LSPAMAT )THEN
  ONMAX=0
  INMAX=0
  DO ISEQ=1, NSEQMAX
    ONMAX=max(ONMAX,OCOUNT(ISEQ))
    INMAX=max(INMAX,ICOUNT(ISEQ))
  END DO
  WRITE(LOGNAM,*) "  READ_BIFPARAM: maximum pathways per cell (out, in):", ONMAX, INMAX
  
  ALLOCATE(I1P_OUT(NSEQMAX,ONMAX))
  ALLOCATE(I1P_INF(NSEQMAX,INMAX))
  ALLOCATE(I1P_OUTN(NSEQMAX))
  ALLOCATE(I1P_INFN(NSEQMAX))
  I1P_OUT(:,:)=0
  I1P_INF(:,:)=0
  I1P_OUTN(:)=0
  I1P_INFN(:)=0

  DO IPTH=1, NPTHOUT
    IF (PTH_UPST(IPTH) > 0 .AND. PTH_DOWN(IPTH) > 0) THEN  ! both upst and down grids are within domain
      ISEQ=PTH_UPST(IPTH)
      JSEQ=PTH_DOWN(IPTH)
  
      I1P_OUTN(ISEQ)=I1P_OUTN(ISEQ)+1
      I1P_OUT(ISEQ,I1P_OUTN(ISEQ))=IPTH
  
      I1P_INFN(JSEQ)=I1P_INFN(JSEQ)+1
      I1P_INF(JSEQ,I1P_INFN(JSEQ))=IPTH
    ENDIF
  END DO
!!ENDIF

END SUBROUTINE READ_BIFPARAM
!==========================================================

SUBROUTINE LOAD_LEGACY_OUTLET_COORDS(JX,JY,END_LON,END_LAT)
! Legacy TXT has no outlet coordinates; recover them from its sibling lonlat map when available.
USE YOS_CMF_INPUT, ONLY: NX,NY
IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: JX(:),JY(:)
REAL(KIND=JPRB),INTENT(INOUT) :: END_LON(:),END_LAT(:)
INTEGER(KIND=JPIM) :: IPTH,SLASH
REAL(KIND=JPRM) :: OUTLET_LON(NX,NY),OUTLET_LAT(NX,NY)
CHARACTER(LEN=512) :: LONLAT_FILE
LOGICAL :: EXISTS
SLASH=INDEX(TRIM(CPTHOUT),'/',BACK=.TRUE.)
IF (SLASH>0) THEN
  LONLAT_FILE=CPTHOUT(:SLASH)//'lonlat.bin'
ELSE
  LONLAT_FILE='lonlat.bin'
ENDIF
INQUIRE(FILE=TRIM(LONLAT_FILE),EXIST=EXISTS)
IF (.NOT.EXISTS) THEN
  WRITE(LOGNAM,*) 'WARNING [READ_BIFPARAM]: legacy TXT has no endpoint coordinates and ', &
                  TRIM(LONLAT_FILE),' is unavailable.'
  RETURN
ENDIF
CALL MAP_UTIL_READ_REAL2D(TRIM(LONLAT_FILE),'lonlat.nc','outlon',OUTLET_LON,1,'READ_BIFPARAM')
CALL MAP_UTIL_READ_REAL2D(TRIM(LONLAT_FILE),'lonlat.nc','outlat',OUTLET_LAT,2,'READ_BIFPARAM')
DO IPTH=1,SIZE(JX)
  IF (JX(IPTH)<1 .OR. JX(IPTH)>NX .OR. JY(IPTH)<1 .OR. JY(IPTH)>NY) CYCLE
  END_LON(IPTH)=REAL(OUTLET_LON(JX(IPTH),JY(IPTH)),KIND=JPRB)
  END_LAT(IPTH)=REAL(OUTLET_LAT(JX(IPTH),JY(IPTH)),KIND=JPRB)
ENDDO
END SUBROUTINE LOAD_LEGACY_OUTLET_COORDS

FUNCTION INT_TO_TEXT(VALUE) RESULT(TEXT)
INTEGER(KIND=JPIM),INTENT(IN) :: VALUE
CHARACTER(LEN=16) :: TEXT
WRITE(TEXT,'(I0)') VALUE
END FUNCTION INT_TO_TEXT

SUBROUTINE READ_BIFPARAM_CSV
USE YOS_CMF_MAP, ONLY: NPTHOUT,NPTHLEV,PTH_ID,PTH_IX,PTH_IY,PTH_JX,PTH_JY, &
  PTH_IBSN,PTH_JBSN,PTH_DST,PTH_ELEVTN,PTH_DEPTH,PTH_WTH, &
  PTH_START_LAT,PTH_START_LON,PTH_END_LAT,PTH_END_LON
USE CMF_UTILS_MOD, ONLY: SPLIT_CSV_RECORD,CSV_COLUMN
IMPLICIT NONE
INTEGER(KIND=JPIM),PARAMETER :: NCSV=256,MAX_OVL=100
INTEGER(KIND=JPIM) :: UNIT,IOS,NHEADER,NFIELDS,NROWS,ROW,COL,IWIDTH(MAX_OVL),NOVERLAND,PARSE_STATUS
INTEGER(KIND=JPIM) :: IDX_ID,IDX_IX,IDX_IY,IDX_JX,IDX_JY,IDX_LEN,IDX_ELEV,IDX_DEPTH
INTEGER(KIND=JPIM) :: IDX_SLAT,IDX_SLON,IDX_ELAT,IDX_ELON,IDX_IBSN,IDX_JBSN,ILEV,IDX_RIV,OVL_INDEX
CHARACTER(LEN=8192) :: LINE
CHARACTER(LEN=1024) :: HEADER(NCSV),FIELDS(NCSV),WIDTH_NAME
REAL(KIND=JPRB) :: VALUE
UNIT=INQUIRE_FID()
OPEN(UNIT,FILE=TRIM(CPTHOUT),STATUS='OLD',ACTION='READ',IOSTAT=IOS)
IF (IOS/=0) CALL BIFPARAM_ERROR('cannot open CSV '//TRIM(CPTHOUT))
READ(UNIT,'(A)',IOSTAT=IOS) LINE
IF (IOS/=0) CALL BIFPARAM_ERROR('missing CSV header in '//TRIM(CPTHOUT))
CALL SPLIT_CSV_RECORD(TRIM(LINE),HEADER,NHEADER,PARSE_STATUS)
IF (PARSE_STATUS/=0) CALL BIFPARAM_ERROR('malformed or oversized CSV header')
HEADER=ADJUSTL(HEADER)
DO COL=1,NHEADER
  IF (COUNT(HEADER(1:NHEADER)==HEADER(COL))>1) &
    CALL BIFPARAM_ERROR('duplicate CSV column name: '//TRIM(HEADER(COL)))
ENDDO
IDX_ID=CSV_COLUMN(HEADER,NHEADER,'pth_id'); IDX_IX=CSV_COLUMN(HEADER,NHEADER,'ix')
IDX_IY=CSV_COLUMN(HEADER,NHEADER,'iy'); IDX_JX=CSV_COLUMN(HEADER,NHEADER,'jx')
IDX_JY=CSV_COLUMN(HEADER,NHEADER,'jy'); IDX_LEN=CSV_COLUMN(HEADER,NHEADER,'length')
IDX_ELEV=CSV_COLUMN(HEADER,NHEADER,'elevtn'); IDX_DEPTH=CSV_COLUMN(HEADER,NHEADER,'depth')
IDX_SLAT=CSV_COLUMN(HEADER,NHEADER,'start_lat'); IDX_SLON=CSV_COLUMN(HEADER,NHEADER,'start_lon')
IDX_ELAT=CSV_COLUMN(HEADER,NHEADER,'end_lat'); IDX_ELON=CSV_COLUMN(HEADER,NHEADER,'end_lon')
IDX_IBSN=CSV_COLUMN(HEADER,NHEADER,'ibsn'); IDX_JBSN=CSV_COLUMN(HEADER,NHEADER,'jbsn')
IDX_RIV=CSV_COLUMN(HEADER,NHEADER,'riv_width')
IF (MIN(IDX_ID,IDX_IX,IDX_IY,IDX_JX,IDX_JY,IDX_LEN,IDX_ELEV,IDX_DEPTH,IDX_RIV,IDX_SLAT,IDX_SLON, &
       IDX_ELAT,IDX_ELON,IDX_IBSN,IDX_JBSN)==0) CALL BIFPARAM_ERROR('CSV lacks required named columns')
NOVERLAND=0
IWIDTH=0
DO COL=1,NHEADER
  IF (INDEX(TRIM(HEADER(COL)),'ovl_width_')/=1) CYCLE
  IF (LEN_TRIM(HEADER(COL))<=10) CALL BIFPARAM_ERROR('invalid overland width column name')
  READ(HEADER(COL)(11:),*,IOSTAT=IOS) OVL_INDEX
  IF (IOS/=0 .OR. OVL_INDEX<1 .OR. OVL_INDEX>MAX_OVL) &
    CALL BIFPARAM_ERROR('invalid overland width column name: '//TRIM(HEADER(COL)))
  WRITE(WIDTH_NAME,'("ovl_width_",I0)') OVL_INDEX
  IF (TRIM(HEADER(COL))/=TRIM(WIDTH_NAME)) &
    CALL BIFPARAM_ERROR('noncanonical overland width column name: '//TRIM(HEADER(COL)))
  IF (IWIDTH(OVL_INDEX)/=0) CALL BIFPARAM_ERROR('duplicate overland width column')
  IWIDTH(OVL_INDEX)=COL
  NOVERLAND=MAX(NOVERLAND,OVL_INDEX)
ENDDO
DO ILEV=1,NOVERLAND
  IF (IWIDTH(ILEV)==0) THEN
    WRITE(WIDTH_NAME,'("ovl_width_",I0)') ILEV
    CALL BIFPARAM_ERROR('missing required column '//TRIM(WIDTH_NAME))
  ENDIF
ENDDO
REWIND(UNIT); READ(UNIT,'(A)') LINE
NROWS=0
DO
  READ(UNIT,'(A)',IOSTAT=IOS) LINE
  IF (IOS<0) EXIT
  IF (IOS/=0) CALL BIFPARAM_ERROR('error reading CSV rows')
  IF (LEN_TRIM(LINE)==0) CYCLE
  NROWS=NROWS+1
ENDDO
IF (NROWS<1) CALL BIFPARAM_ERROR('CSV contains no pathway rows')
NPTHOUT=NROWS; NPTHLEV=1+NOVERLAND
ALLOCATE(PTH_ID(NPTHOUT),PTH_IX(NPTHOUT),PTH_IY(NPTHOUT),PTH_JX(NPTHOUT),PTH_JY(NPTHOUT))
ALLOCATE(PTH_IBSN(NPTHOUT),PTH_JBSN(NPTHOUT),PTH_DST(NPTHOUT),PTH_ELEVTN(NPTHOUT),PTH_DEPTH(NPTHOUT))
ALLOCATE(PTH_START_LAT(NPTHOUT),PTH_START_LON(NPTHOUT),PTH_END_LAT(NPTHOUT),PTH_END_LON(NPTHOUT))
ALLOCATE(PTH_WTH(NPTHOUT,NPTHLEV))
REWIND(UNIT); READ(UNIT,'(A)') LINE
DO ROW=1,NPTHOUT
  READ(UNIT,'(A)',IOSTAT=IOS) LINE
  IF (IOS/=0) CALL BIFPARAM_ERROR('truncated CSV data rows')
  CALL SPLIT_CSV_RECORD(TRIM(LINE),FIELDS,NFIELDS,PARSE_STATUS)
  IF (PARSE_STATUS/=0 .OR. NFIELDS/=NHEADER) CALL BIFPARAM_ERROR('malformed CSV row')
  CALL PARSE_CSV_INT(FIELDS(IDX_ID),PTH_ID(ROW)); CALL PARSE_CSV_INT(FIELDS(IDX_IX),PTH_IX(ROW))
  CALL PARSE_CSV_INT(FIELDS(IDX_IY),PTH_IY(ROW)); CALL PARSE_CSV_INT(FIELDS(IDX_JX),PTH_JX(ROW))
  CALL PARSE_CSV_INT(FIELDS(IDX_JY),PTH_JY(ROW)); CALL PARSE_CSV_INT(FIELDS(IDX_IBSN),PTH_IBSN(ROW))
  CALL PARSE_CSV_INT(FIELDS(IDX_JBSN),PTH_JBSN(ROW))
  IF (PTH_ID(ROW)/=ROW) CALL BIFPARAM_ERROR('pth_id must match consecutive one-based row order')
  CALL PARSE_CSV_REAL(FIELDS(IDX_LEN),PTH_DST(ROW)); CALL PARSE_CSV_REAL(FIELDS(IDX_ELEV),PTH_ELEVTN(ROW))
  CALL PARSE_CSV_REAL(FIELDS(IDX_DEPTH),PTH_DEPTH(ROW)); CALL PARSE_CSV_REAL(FIELDS(IDX_SLAT),PTH_START_LAT(ROW))
  CALL PARSE_CSV_REAL(FIELDS(IDX_RIV),PTH_WTH(ROW,1))
  CALL PARSE_CSV_REAL(FIELDS(IDX_SLON),PTH_START_LON(ROW)); CALL PARSE_CSV_REAL(FIELDS(IDX_ELAT),PTH_END_LAT(ROW))
  CALL PARSE_CSV_REAL(FIELDS(IDX_ELON),PTH_END_LON(ROW))
  DO ILEV=1,NOVERLAND
    CALL PARSE_CSV_REAL(FIELDS(IWIDTH(ILEV)),VALUE); PTH_WTH(ROW,ILEV+1)=VALUE
  ENDDO
ENDDO
CLOSE(UNIT)
END SUBROUTINE READ_BIFPARAM_CSV

SUBROUTINE PARSE_CSV_INT(TEXT,RESULT)
CHARACTER(LEN=*),INTENT(IN) :: TEXT
INTEGER(KIND=JPIM),INTENT(OUT) :: RESULT
INTEGER(KIND=JPIM) :: STATUS
READ(TEXT,*,IOSTAT=STATUS) RESULT
IF (STATUS/=0) CALL BIFPARAM_ERROR('invalid integer in CSV: '//TRIM(TEXT))
END SUBROUTINE PARSE_CSV_INT

SUBROUTINE PARSE_CSV_REAL(TEXT,RESULT)
USE, INTRINSIC :: IEEE_ARITHMETIC, ONLY: IEEE_IS_FINITE
CHARACTER(LEN=*),INTENT(IN) :: TEXT
REAL(KIND=JPRB),INTENT(OUT) :: RESULT
INTEGER(KIND=JPIM) :: STATUS
READ(TEXT,*,IOSTAT=STATUS) RESULT
IF (STATUS/=0) CALL BIFPARAM_ERROR('invalid real in CSV: '//TRIM(TEXT))
IF (.NOT.IEEE_IS_FINITE(RESULT)) CALL BIFPARAM_ERROR('non-finite real in CSV: '//TRIM(TEXT))
END SUBROUTINE PARSE_CSV_REAL

SUBROUTINE BIFPARAM_ERROR(MESSAGE)
CHARACTER(LEN=*),INTENT(IN) :: MESSAGE
WRITE(LOGNAM,*) 'ERROR [CMF::RIVMAP_INIT/READ_BIFPARAM]: ',TRIM(MESSAGE)
STOP 9
END SUBROUTINE BIFPARAM_ERROR

#ifdef UseCDF_CMF
SUBROUTINE READ_BIFPARAM_NC
USE NETCDF
USE, INTRINSIC :: IEEE_ARITHMETIC, ONLY: IEEE_IS_FINITE
USE YOS_CMF_MAP, ONLY: NPTHOUT,NPTHLEV,PTH_ID,PTH_IX,PTH_IY,PTH_JX,PTH_JY, &
  PTH_IBSN,PTH_JBSN,PTH_DST,PTH_ELEVTN,PTH_DEPTH,PTH_WTH, &
  PTH_START_LAT,PTH_START_LON,PTH_END_LAT,PTH_END_LON
IMPLICIT NONE
INTEGER(KIND=JPIM) :: NCID,PATHID,LAYERID,NPATH,NLAYER,VARID,NDIMS,XTYPE,DIMIDS(NF90_MAX_VAR_DIMS),I,STATUS
INTEGER(KIND=JPIM),ALLOCATABLE :: IVALUE(:)
REAL(KIND=JPRB),ALLOCATABLE :: RVALUE(:)
REAL(KIND=JPRB),ALLOCATABLE :: WVALUE(:,:)
CHARACTER(LEN=16),PARAMETER :: INAMES(7)=[CHARACTER(LEN=16) :: 'pth_id','ix','iy','jx','jy','ibsn','jbsn']
CHARACTER(LEN=16),PARAMETER :: RNAMES(7)=[CHARACTER(LEN=16) :: 'length','elevtn','depth', &
  'start_lat','start_lon','end_lat','end_lon']
CALL MAP_UTIL_NCERROR(NF90_OPEN(TRIM(CPTHOUT),NF90_NOWRITE,NCID),'opening '//TRIM(CPTHOUT), &
                      'CMF::RIVMAP_INIT/READ_BIFPARAM_NC')
CALL MAP_UTIL_NCERROR(NF90_INQ_DIMID(NCID,'path',PATHID),'finding path dimension','READ_BIFPARAM_NC')
CALL MAP_UTIL_NCERROR(NF90_INQUIRE_DIMENSION(NCID,PATHID,LEN=NPATH),'reading path dimension','READ_BIFPARAM_NC')
STATUS=NF90_INQ_DIMID(NCID,'layer',LAYERID)
IF (STATUS==NF90_NOERR) THEN
  CALL MAP_UTIL_NCERROR(NF90_INQUIRE_DIMENSION(NCID,LAYERID,LEN=NLAYER),'reading layer dimension','READ_BIFPARAM_NC')
  IF (NLAYER<1) CALL BIFPARAM_ERROR('NetCDF overland layer dimension must be positive when present')
ELSE
  IF (STATUS/=NF90_EBADDIM) CALL MAP_UTIL_NCERROR(STATUS,'finding optional overland layer dimension','READ_BIFPARAM_NC')
  NLAYER=0
ENDIF
IF (NPATH<1) CALL BIFPARAM_ERROR('NetCDF path dimension must be positive')
NPTHOUT=NPATH; NPTHLEV=1+NLAYER
ALLOCATE(PTH_ID(NPTHOUT),PTH_IX(NPTHOUT),PTH_IY(NPTHOUT),PTH_JX(NPTHOUT),PTH_JY(NPTHOUT))
ALLOCATE(PTH_IBSN(NPTHOUT),PTH_JBSN(NPTHOUT),PTH_DST(NPTHOUT),PTH_ELEVTN(NPTHOUT),PTH_DEPTH(NPTHOUT))
ALLOCATE(PTH_START_LAT(NPTHOUT),PTH_START_LON(NPTHOUT),PTH_END_LAT(NPTHOUT),PTH_END_LON(NPTHOUT))
ALLOCATE(PTH_WTH(NPTHOUT,NPTHLEV),IVALUE(NPTHOUT),RVALUE(NPTHOUT),WVALUE(NPTHOUT,NLAYER))

DO I=1,SIZE(INAMES)
  CALL MAP_UTIL_RESOLVE_VARID(NCID,'bifprm.nc',TRIM(INAMES(I)),VARID)
  CALL MAP_UTIL_NCERROR(NF90_INQUIRE_VARIABLE(NCID,VARID,XTYPE=XTYPE,NDIMS=NDIMS,DIMIDS=DIMIDS), &
                        'inspecting '//TRIM(INAMES(I)),'READ_BIFPARAM_NC')
  IF (XTYPE/=NF90_INT .OR. NDIMS/=1 .OR. DIMIDS(1)/=PATHID) &
    CALL BIFPARAM_ERROR('NetCDF '//TRIM(INAMES(I))//' must be int32 on dimension path')
  CALL MAP_UTIL_NCERROR(NF90_GET_VAR(NCID,VARID,IVALUE),'reading '//TRIM(INAMES(I)),'READ_BIFPARAM_NC')
  SELECT CASE (TRIM(INAMES(I)))
    CASE ('pth_id'); PTH_ID=IVALUE
    CASE ('ix'); PTH_IX=IVALUE
    CASE ('iy'); PTH_IY=IVALUE
    CASE ('jx'); PTH_JX=IVALUE
    CASE ('jy'); PTH_JY=IVALUE
    CASE ('ibsn'); PTH_IBSN=IVALUE
    CASE ('jbsn'); PTH_JBSN=IVALUE
  END SELECT
ENDDO
DO I=1,SIZE(RNAMES)
  CALL MAP_UTIL_RESOLVE_VARID(NCID,'bifprm.nc',TRIM(RNAMES(I)),VARID)
  CALL MAP_UTIL_NCERROR(NF90_INQUIRE_VARIABLE(NCID,VARID,XTYPE=XTYPE,NDIMS=NDIMS,DIMIDS=DIMIDS), &
                        'inspecting '//TRIM(RNAMES(I)),'READ_BIFPARAM_NC')
  IF (XTYPE/=NF90_FLOAT .OR. NDIMS/=1 .OR. DIMIDS(1)/=PATHID) &
    CALL BIFPARAM_ERROR('NetCDF '//TRIM(RNAMES(I))//' must be float32 on dimension path')
  CALL MAP_UTIL_NCERROR(NF90_GET_VAR(NCID,VARID,RVALUE),'reading '//TRIM(RNAMES(I)),'READ_BIFPARAM_NC')
  IF (.NOT.ALL(IEEE_IS_FINITE(RVALUE))) CALL BIFPARAM_ERROR('NetCDF '//TRIM(RNAMES(I))//' contains non-finite values')
  SELECT CASE (TRIM(RNAMES(I)))
    CASE ('length'); PTH_DST=RVALUE
    CASE ('elevtn'); PTH_ELEVTN=RVALUE
    CASE ('depth'); PTH_DEPTH=RVALUE
    CASE ('start_lat'); PTH_START_LAT=RVALUE
    CASE ('start_lon'); PTH_START_LON=RVALUE
    CASE ('end_lat'); PTH_END_LAT=RVALUE
    CASE ('end_lon'); PTH_END_LON=RVALUE
  END SELECT
ENDDO
CALL MAP_UTIL_RESOLVE_VARID(NCID,'bifprm.nc','riv_width',VARID)
CALL MAP_UTIL_NCERROR(NF90_INQUIRE_VARIABLE(NCID,VARID,XTYPE=XTYPE,NDIMS=NDIMS,DIMIDS=DIMIDS), &
                      'inspecting riv_width','READ_BIFPARAM_NC')
IF (XTYPE/=NF90_FLOAT .OR. NDIMS/=1 .OR. DIMIDS(1)/=PATHID) &
  CALL BIFPARAM_ERROR('NetCDF riv_width must be float32 on dimension path')
CALL MAP_UTIL_NCERROR(NF90_GET_VAR(NCID,VARID,RVALUE),'reading riv_width','READ_BIFPARAM_NC')
IF (.NOT.ALL(IEEE_IS_FINITE(RVALUE))) CALL BIFPARAM_ERROR('NetCDF riv_width contains non-finite values')
PTH_WTH(:,1)=RVALUE
CALL MAP_UTIL_RESOLVE_VARID(NCID,'bifprm.nc','ovl_width',VARID,.TRUE.)
IF (NLAYER>0) THEN
  IF (VARID==NF90_ENOTVAR) CALL BIFPARAM_ERROR('NetCDF layer dimension requires ovl_width')
  CALL MAP_UTIL_NCERROR(NF90_INQUIRE_VARIABLE(NCID,VARID,XTYPE=XTYPE,NDIMS=NDIMS,DIMIDS=DIMIDS), &
                        'inspecting ovl_width','READ_BIFPARAM_NC')
  IF (XTYPE/=NF90_FLOAT .OR. NDIMS/=2 .OR. DIMIDS(1)/=PATHID .OR. DIMIDS(2)/=LAYERID) &
    CALL BIFPARAM_ERROR('NetCDF ovl_width must be float32 with Fortran dimensions (path,layer)')
  CALL MAP_UTIL_NCERROR(NF90_GET_VAR(NCID,VARID,WVALUE),'reading ovl_width','READ_BIFPARAM_NC')
  IF (.NOT.ALL(IEEE_IS_FINITE(WVALUE))) CALL BIFPARAM_ERROR('NetCDF ovl_width contains non-finite values')
  PTH_WTH(:,2:NPTHLEV)=WVALUE
ELSEIF (VARID/=NF90_ENOTVAR) THEN
  CALL BIFPARAM_ERROR('NetCDF ovl_width requires the layer dimension')
ENDIF
IF (ANY(PTH_ID/=[(I,I=1,NPTHOUT)])) CALL BIFPARAM_ERROR('NetCDF pth_id must be consecutive and preserve row order')
CALL MAP_UTIL_NCERROR(NF90_CLOSE(NCID),'closing '//TRIM(CPTHOUT),'READ_BIFPARAM_NC')
END SUBROUTINE READ_BIFPARAM_NC
#endif

END SUBROUTINE CMF_RIVMAP_INIT
!####################################################################





!####################################################################
SUBROUTINE CMF_TOPO_INIT
! Read topography and initialize derived channel and floodplain parameters.
!
! Internal subroutines:
!+ READ_TOPO_BIN : Read individual Binary/NetCDF maps and vectorize their values
!+ READ_TOPO_CDF : Read maps from the legacy consolidated NetCDF files
!+ SET_FLDSTG    : Calculate floodplain storage and geometry by layer
!+ SET_SLOPEMIX  : Read and apply the legacy slope-mixing mask
USE YOS_CMF_INPUT,  ONLY: NX,NY,NLFP,  &
                        & LFPLAIN,  LMEANSL,  LGDWDLY,  LSLPMIX, LSLOPEMOUTH
USE YOS_CMF_MAP,    ONLY: D2NXTDST, D2GRAREA, D2ELEVTN, D2RIVLEN, &
                        & D2RIVWTH, D2RIVHGT, D2FLDHGT, D2RIVELV, &
                        & D2FLDGRD, D2RIVMAN, D2RIVSTOMAX, D2FLDSTOMAX,  &
                        & DFRCINC,  NSEQMAX,  D2MEANSL, D2DWNELV, &
                        & D2GDWDLY, I2MASK

IMPLICIT NONE
!================================================
WRITE(LOGNAM,*) ""
WRITE(LOGNAM,*) "!---------------------!"

WRITE(LOGNAM,*) 'CMF::TOPO_INIT: START topography map initialization'

!*** 1. Allocate and initialize river-vector map arrays
ALLOCATE( D2GRAREA(NSEQMAX,1) )
ALLOCATE( D2ELEVTN(NSEQMAX,1) )
ALLOCATE( D2NXTDST(NSEQMAX,1) )
ALLOCATE( D2RIVLEN(NSEQMAX,1) )
ALLOCATE( D2RIVWTH(NSEQMAX,1) )
ALLOCATE( D2RIVHGT(NSEQMAX,1) )
ALLOCATE( D2FLDHGT(NSEQMAX,1,NLFP) )
ALLOCATE( D2RIVMAN(NSEQMAX,1) )
ALLOCATE( D2MEANSL(NSEQMAX,1) )
ALLOCATE( D2DWNELV(NSEQMAX,1) )
ALLOCATE( D2GDWDLY(NSEQMAX,1) )
ALLOCATE( I2MASK(NSEQMAX,1) )

D2GRAREA(:,:)  =0._JPRB
D2ELEVTN(:,:)  =0._JPRB
D2NXTDST(:,:)  =0._JPRB
D2RIVLEN(:,:)  =0._JPRB
D2RIVWTH(:,:)  =0._JPRB
D2RIVHGT(:,:)  =0._JPRB
D2FLDHGT(:,:,:)=0._JPRB
D2RIVMAN(:,:)  =0._JPRB
D2MEANSL(:,:)  =0._JPRB
D2DWNELV(:,:)  =0._JPRB
D2GDWDLY(:,:)  =0._JPRB
I2MASK(:,:)    =0._JPIM     !! mask for calculation (IFS slopemix: Kinemacti Wave for Mask=1; Reservoir: dam=2, dam upstream=1)

!*** 2. Read topography and channel parameter maps
WRITE(LOGNAM,*) 'CMF::TOPO_INIT: read topography maps'
! These ECMWF-specific options require the legacy consolidated NetCDF path.
IF ( .NOT. LMAPCDF .AND. LSLOPEMOUTH ) THEN
  CALL MAP_UTIL_INPUT_ERROR('LMAPCDF', &
                            'LSLOPEMOUTH requires consolidated NetCDF; individual files are unsupported', &
                            'CMF::TOPO_INIT')
ENDIF
IF ( .NOT. LMAPCDF .AND. LSLPMIX ) THEN
  CALL MAP_UTIL_INPUT_ERROR('LMAPCDF', &
                            'LSLPMIX requires consolidated NetCDF; individual files are unsupported', &
                            'CMF::TOPO_INIT')
ENDIF
IF ( .not. LMAPCDF ) THEN
  CALL READ_TOPO_BIN
ELSE
  CALL READ_TOPO_CDF
ENDIF

I2MASK(:,:)=0_JPIM
IF ( LSLPMIX ) THEN
  CALL SET_SLOPEMIX
ENDIF

!*** 3. Derive channel storage capacity and bed elevation
WRITE(LOGNAM,*) 'CMF::TOPO_INIT: calc river channel parameters'

ALLOCATE(D2RIVSTOMAX(NSEQMAX,1))
ALLOCATE(D2RIVELV(NSEQMAX,1))

IF ( LFPLAIN ) THEN
  D2RIVSTOMAX(:,:) = D2RIVLEN(:,:) * D2RIVWTH(:,:) * D2RIVHGT(:,:)
ELSE
  WRITE(LOGNAM,*) 'CMF::TOPO_INIT: no floodplain (rivstomax=1.D18)'
  D2RIVSTOMAX(:,:) = 1.E18
ENDIF
D2RIVELV(:,:) = D2ELEVTN(:,:) - D2RIVHGT(:,:)

!*** 4. Derive floodplain storage and geometry by layer
WRITE(LOGNAM,*) 'CMF::TOPO_INIT: calc floodplain parameters'

ALLOCATE(D2FLDSTOMAX(NSEQMAX,1,NLFP))
ALLOCATE(D2FLDGRD(NSEQMAX,1,NLFP))
CALL SET_FLDSTG

!*** 5. Set the downstream boundary elevation
WRITE(LOGNAM,*) 'CMF::TOPO_INIT: calc downstream boundary elevation'
D2DWNELV(:,:)=D2ELEVTN(:,:)
IF( LMEANSL ) THEN
  D2DWNELV(:,:)=D2ELEVTN(:,:)+D2MEANSL(:,:)
ENDIF

WRITE(LOGNAM,*) 'CMF::TOPO_INIT: END'
WRITE(LOGNAM,*) "!---------------------!"

CONTAINS
!==========================================================
!+ READ_TOPO_BIN : Read individual Binary/NetCDF maps and vectorize their values
!+ READ_TOPO_CDF : Read maps from the legacy consolidated NetCDF files
!+ SET_FLDSTG    : Calculate floodplain storage and geometry by layer
!+ SET_SLOPEMIX  : Read and apply the legacy slope-mixing mask
!==========================================================
SUBROUTINE READ_TOPO_BIN
! Read individual map rasters and convert them to the model river-cell order.
USE CMF_UTILS_MOD,       ONLY: mapR2vecD

IMPLICIT NONE
!* local variables
INTEGER(KIND=JPIM)          :: ILFP

REAL(KIND=JPRM),ALLOCATABLE :: R2TEMP(:,:)
REAL(KIND=JPRB),ALLOCATABLE :: D2TEMP(:,:)
!================================================
ALLOCATE(R2TEMP(NX,NY))
ALLOCATE(D2TEMP(NSEQMAX,1))

!*** 1. Read base geometry and floodplain elevation on the map grid
! Each raster is read on the geographic grid, then mapped to model river-cell order.
WRITE(LOGNAM,*)'  READ_TOPO_BIN: unit-catchment area: ',TRIM(CGRAREA)
CALL MAP_UTIL_READ_REAL2D(CGRAREA,'ctmare.nc','ctmare',R2TEMP,CONTEXT='CMF::TOPO_INIT')
CALL mapR2vecD(R2TEMP,D2GRAREA)

WRITE(LOGNAM,*)'  READ_TOPO_BIN: ground elevation: ',TRIM(CELEVTN)
CALL MAP_UTIL_READ_REAL2D(CELEVTN,'elevtn.nc','elevtn',R2TEMP,CONTEXT='CMF::TOPO_INIT')
CALL mapR2vecD(R2TEMP,D2ELEVTN)

WRITE(LOGNAM,*)'  READ_TOPO_BIN: downstream distance: ',TRIM(CNXTDST)
CALL MAP_UTIL_READ_REAL2D(CNXTDST,'nxtdst.nc','nxtdst',R2TEMP,CONTEXT='CMF::TOPO_INIT')
CALL mapR2vecD(R2TEMP,D2NXTDST)

WRITE(LOGNAM,*)'  READ_TOPO_BIN: river channel length: ',TRIM(CRIVLEN)
CALL MAP_UTIL_READ_REAL2D(CRIVLEN,'rivlen.nc','rivlen',R2TEMP,CONTEXT='CMF::TOPO_INIT')
CALL mapR2vecD(R2TEMP,D2RIVLEN)

WRITE(LOGNAM,*)'  READ_TOPO_BIN: floodplain elevation profile: ',TRIM(CFLDHGT)
DO ILFP=1,NLFP
  CALL MAP_UTIL_READ_REAL2D(CFLDHGT,'fldhgt.nc','fldhgt',R2TEMP,ILFP,'CMF::TOPO_INIT')
  CALL mapR2vecD(R2TEMP,D2TEMP)
  D2FLDHGT(:,:,ILFP)= D2TEMP(:,:)
ENDDO

!*** 2. Read channel parameters and optional groundwater delay

WRITE(LOGNAM,*)'  READ_TOPO_BIN: river channel depth: ',TRIM(CRIVHGT)
CALL MAP_UTIL_READ_REAL2D(CRIVHGT,'rivhgt.nc','rivhgt',R2TEMP,CONTEXT='CMF::TOPO_INIT')
CALL mapR2vecD(R2TEMP,D2RIVHGT)

WRITE(LOGNAM,*)'  READ_TOPO_BIN: river channel width: ',TRIM(CRIVWTH)
CALL MAP_UTIL_READ_REAL2D(CRIVWTH,'rivwth.nc','rivwth',R2TEMP,CONTEXT='CMF::TOPO_INIT')
CALL mapR2vecD(R2TEMP,D2RIVWTH)

WRITE(LOGNAM,*)'  READ_TOPO_BIN: river Manning coefficient: ',TRIM(CRIVMAN)
CALL MAP_UTIL_READ_REAL2D(CRIVMAN,'rivman.nc','rivman',R2TEMP,CONTEXT='CMF::TOPO_INIT')
CALL mapR2vecD(R2TEMP,D2RIVMAN)

IF( LGDWDLY )THEN
  WRITE(LOGNAM,*)'  READ_TOPO_BIN: groundwater delay parameter: ',TRIM(CGDWDLY)
  CALL MAP_UTIL_READ_REAL2D(CGDWDLY,'gdwdly.nc','gdwdly',R2TEMP,CONTEXT='CMF::TOPO_INIT')
  CALL mapR2vecD(R2TEMP,D2GDWDLY)
ENDIF

!*** 3. Read optional mean sea level
IF( LMEANSL ) THEN
  WRITE(LOGNAM, *)'  READ_TOPO_BIN: mean sea level: ', TRIM(CMEANSL)
  CALL MAP_UTIL_READ_REAL2D(CMEANSL,'meansl.nc','meansl',R2TEMP,CONTEXT='CMF::TOPO_INIT')
  CALL mapR2vecD(R2TEMP, D2MEANSL)
ENDIF

DEALLOCATE(R2TEMP)
DEALLOCATE(D2TEMP)

END SUBROUTINE READ_TOPO_BIN
!==========================================================
!+
!+
!+
!==========================================================
SUBROUTINE READ_TOPO_CDF
! Read topography and channel parameters from legacy consolidated NetCDF files.
#ifdef UseCDF_CMF
USE NETCDF 
USE CMF_UTILS_MOD,            ONLY: mapR2vecD
USE YOS_CMF_MAP,              ONLY: D2ELEVSLOPE     !! only used in ECMWF

IMPLICIT NONE
!* local variables
INTEGER(KIND=JPIM)               :: NCID,VARID
INTEGER(KIND=JPIM)               :: ILEV

REAL(KIND=JPRM),ALLOCATABLE      :: R2TEMP(:,:)
REAL(KIND=JPRB),ALLOCATABLE      :: D2TEMP(:,:)
!================================================
ALLOCATE(R2TEMP(NX,NY))
ALLOCATE(D2TEMP(NSEQMAX,1))

!*** 1. Read base geometry and floodplain profile from the legacy map file
! The legacy consolidated files are opened separately by variable group.
CALL MAP_UTIL_NCERROR (NF90_OPEN(CRIVCLINC,NF90_NOWRITE,NCID),'opening '//TRIM(CRIVCLINC), &
                       'CMF::TOPO_INIT/READ_TOPO_CDF')

WRITE(LOGNAM,*)'  READ_TOPO_CDF: ctmare: ',TRIM(CRIVCLINC)
CALL MAP_UTIL_RESOLVE_VARID(NCID,'ctmare.nc','ctmare',VARID)
CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,R2TEMP),'reading ctmare', 'CMF::TOPO_INIT/READ_TOPO_CDF' )
CALL mapR2vecD(R2TEMP,D2GRAREA)

WRITE(LOGNAM,*)'  READ_TOPO_CDF: elevtn: ',TRIM(CRIVCLINC)
CALL MAP_UTIL_RESOLVE_VARID(NCID,'elevtn.nc','elevtn',VARID)
CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,R2TEMP),'reading elevtn', 'CMF::TOPO_INIT/READ_TOPO_CDF' )
CALL mapR2vecD(R2TEMP,D2ELEVTN)

WRITE(LOGNAM,*)'  READ_TOPO_CDF: nxtdst: ',TRIM(CRIVCLINC)
CALL MAP_UTIL_RESOLVE_VARID(NCID,'nxtdst.nc','nxtdst',VARID)
CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,R2TEMP),'reading nxtdst', 'CMF::TOPO_INIT/READ_TOPO_CDF' )
CALL mapR2vecD(R2TEMP,D2NXTDST)

WRITE(LOGNAM,*)'  READ_TOPO_CDF: rivlen: ',TRIM(CRIVCLINC)
CALL MAP_UTIL_RESOLVE_VARID(NCID,'rivlen.nc','rivlen',VARID)
CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,R2TEMP),'reading rivlen', 'CMF::TOPO_INIT/READ_TOPO_CDF' )
CALL mapR2vecD(R2TEMP,D2RIVLEN)

WRITE(LOGNAM,*)'  READ_TOPO_CDF: fldhgt: ',TRIM(CRIVCLINC)
CALL MAP_UTIL_RESOLVE_VARID(NCID,'fldhgt.nc','fldhgt',VARID)
DO ILEV=1,NLFP
  CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,R2TEMP,(/1,1,ILEV/),(/NX,NY,1/)), &
                          'reading fldhgt layer', 'CMF::TOPO_INIT/READ_TOPO_CDF' )
  CALL mapR2vecD(R2TEMP,D2TEMP)
  D2FLDHGT(:,:,ILEV)=D2TEMP(:,:)
ENDDO

CALL MAP_UTIL_NCERROR( NF90_CLOSE(NCID),'closing '//TRIM(CRIVCLINC), 'CMF::TOPO_INIT/READ_TOPO_CDF')

!*** 2. Read channel parameters and legacy-only slope data
CALL MAP_UTIL_NCERROR (NF90_OPEN(CRIVPARNC,NF90_NOWRITE,NCID),'opening '//TRIM(CRIVPARNC), &
                       'CMF::TOPO_INIT/READ_TOPO_CDF')

WRITE(LOGNAM,*)'  READ_TOPO_CDF: rivwth: ',TRIM(CRIVPARNC)
CALL MAP_UTIL_RESOLVE_VARID(NCID,'rivwth.nc','rivwth',VARID)
CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,R2TEMP),'reading rivwth', 'CMF::TOPO_INIT/READ_TOPO_CDF' )
CALL mapR2vecD(R2TEMP,D2RIVWTH)

WRITE(LOGNAM,*)'  READ_TOPO_CDF: rivhgt: ',TRIM(CRIVPARNC)
CALL MAP_UTIL_RESOLVE_VARID(NCID,'rivhgt.nc','rivhgt',VARID)
CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,R2TEMP),'reading rivhgt', 'CMF::TOPO_INIT/READ_TOPO_CDF' )
CALL mapR2vecD(R2TEMP,D2RIVHGT)

WRITE(LOGNAM,*)'  READ_TOPO_CDF: rivman: ',TRIM(CRIVPARNC)
CALL MAP_UTIL_RESOLVE_VARID(NCID,'rivman.nc','rivman',VARID)
CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,R2TEMP),'reading rivman', 'CMF::TOPO_INIT/READ_TOPO_CDF' )
CALL mapR2vecD(R2TEMP,D2RIVMAN)

IF ( LGDWDLY ) THEN
  WRITE(LOGNAM,*)'  READ_TOPO_CDF: gdwdly: ',TRIM(CRIVPARNC)
  CALL MAP_UTIL_RESOLVE_VARID(NCID,'gdwdly.nc','gdwdly',VARID,.TRUE.)
  IF (VARID==NF90_ENOTVAR) THEN
    WRITE(LOGNAM,*)'WARNING [CMF::TOPO_INIT/READ_TOPO_CDF]: gdwdly is not present; setting to zero'
    R2TEMP(:,:) = 0._JPRB
  ELSE
    CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,R2TEMP),'reading gdwdly', 'CMF::TOPO_INIT/READ_TOPO_CDF' )
  ENDIF 
  CALL mapR2vecD(R2TEMP,D2GDWDLY)
ENDIF

IF ( LSLOPEMOUTH ) THEN
  ALLOCATE( D2ELEVSLOPE(NSEQMAX,1) )
  WRITE(LOGNAM,*)'  READ_TOPO_CDF: elevslope: ',TRIM(CRIVPARNC)
  CALL MAP_UTIL_RESOLVE_VARID(NCID,'elevslope.nc','elevslope',VARID,.TRUE.)
  IF (VARID==NF90_ENOTVAR) THEN
    WRITE(LOGNAM,*)'ERROR [CMF::TOPO_INIT/READ_TOPO_CDF]: elevslope is not present; stopping'
    STOP 9
  ELSE
    CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,R2TEMP),'reading elevslope', 'CMF::TOPO_INIT/READ_TOPO_CDF' )
  ENDIF
  CALL mapR2vecD(R2TEMP,D2ELEVSLOPE)
ENDIF

CALL MAP_UTIL_NCERROR( NF90_CLOSE(NCID),'closing '//TRIM(CRIVPARNC), 'CMF::TOPO_INIT/READ_TOPO_CDF')

!*** 3. Read optional mean sea level
IF( LMEANSL ) THEN
  CALL MAP_UTIL_NCERROR (NF90_OPEN(CMEANSLNC,NF90_NOWRITE,NCID),'opening '//TRIM(CMEANSLNC), &
                         'CMF::TOPO_INIT/READ_TOPO_CDF')
  WRITE(LOGNAM,*)'  READ_TOPO_CDF: meansl: ',TRIM(CMEANSLNC)
  CALL MAP_UTIL_RESOLVE_VARID(NCID,'meansl.nc','meansl',VARID)
  CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,R2TEMP),'reading meansl', 'CMF::TOPO_INIT/READ_TOPO_CDF' )
  CALL mapR2vecD ( R2TEMP,D2MEANSL  )
  CALL MAP_UTIL_NCERROR ( NF90_CLOSE(NCID),'closing '//TRIM(CMEANSLNC), 'CMF::TOPO_INIT/READ_TOPO_CDF' )
ENDIF 

DEALLOCATE(R2TEMP)
DEALLOCATE(D2TEMP)
#endif
END SUBROUTINE READ_TOPO_CDF
!==========================================================
!+
!+
!+
!==========================================================
SUBROUTINE SET_FLDSTG
! Set layerwise floodplain storage and geometry values.
IMPLICIT NONE
!* local variables
INTEGER(KIND=JPIM),SAVE  ::  ISEQ, I

REAL(KIND=JPRB),SAVE     ::  DSTONOW
REAL(KIND=JPRB),SAVE     ::  DSTOPRE
REAL(KIND=JPRB),SAVE     ::  DHGTPRE
REAL(KIND=JPRB),SAVE     ::  DWTHINC
!$OMP THREADPRIVATE               (I,DSTONOW,DSTOPRE,DHGTPRE,DWTHINC)
!================================================
D2FLDSTOMAX(:,:,:) = 0._JPRD
D2FLDGRD(:,:,:)    = 0._JPRB
DFRCINC=REAL(NLFP,KIND=JPRB)**(-1.)

!*** 1. Build cumulative storage and grid-width values across floodplain layers
! The catchment-area width increment is divided across NLFP layers; each layer
! adds storage between its elevation and the preceding layer elevation.
!$OMP PARALLEL DO
DO ISEQ=1, NSEQMAX
  DSTOPRE = D2RIVSTOMAX(ISEQ,1)
  DHGTPRE = 0._JPRB
  DWTHINC = D2GRAREA(ISEQ,1) * D2RIVLEN(ISEQ,1)**(-1.) * DFRCINC
  DO I=1, NLFP
    DSTONOW = D2RIVLEN(ISEQ,1) * ( D2RIVWTH(ISEQ,1) + DWTHINC*(REAL(I,KIND=JPRB)-0.5) ) * (D2FLDHGT(ISEQ,1,I)-DHGTPRE)
    D2FLDSTOMAX(ISEQ,1,I) = DSTOPRE + DSTONOW
    D2FLDGRD(ISEQ,1,I) = (D2FLDHGT(ISEQ,1,I)-DHGTPRE) * DWTHINC**(-1.)
    DSTOPRE = D2FLDSTOMAX(ISEQ,1,I)
    DHGTPRE = D2FLDHGT(ISEQ,1,I)
  END DO
END DO
!$OMP END PARALLEL DO

END SUBROUTINE SET_FLDSTG
!==========================================================
!+
!+
!+
!==========================================================
SUBROUTINE SET_SLOPEMIX    !! only used in IFS0
! Read the legacy slope-mixing mask and map it to river-cell order.
#ifdef UseCDF_CMF
USE NETCDF 
USE CMF_UTILS_MOD,           ONLY: mapI2vecI

IMPLICIT NONE
INTEGER(KIND=JPIM),ALLOCATABLE :: I2TEMP(:,:)

INTEGER(KIND=JPIM)             :: ISEQ, I0, I1

INTEGER(KIND=JPIM)             :: NCID,VARID
!================================================

  !*** 1. Read the legacy slope-mixing mask and map it to river-cell order
  ! mask_slope is available only in the legacy consolidated parameter file.
  ALLOCATE(I2TEMP(NX,NY))
  CALL MAP_UTIL_NCERROR (NF90_OPEN(CRIVPARNC,NF90_NOWRITE,NCID),'opening '//TRIM(CRIVPARNC), &
                         'CMF::TOPO_INIT/SET_SLOPEMIX')
  WRITE(LOGNAM,*)'  SET_SLOPEMIX: mask_slope: ',TRIM(CRIVPARNC)
  CALL MAP_UTIL_RESOLVE_VARID(NCID,'mask_slope.nc','mask_slope',VARID,.TRUE.)
  IF (VARID==NF90_ENOTVAR) THEN
    WRITE(LOGNAM,*)'ERROR [CMF::TOPO_INIT/SET_SLOPEMIX]: mask_slope is missing; LSLPMIX must be FALSE'
    CALL MAP_UTIL_NCERROR (NF90_CLOSE(NCID),'closing '//TRIM(CRIVPARNC), 'CMF::TOPO_INIT/SET_SLOPEMIX')
    STOP 9
  ENDIF 
  CALL MAP_UTIL_NCERROR ( NF90_GET_VAR(NCID,VARID,I2TEMP),'reading mask_slope', 'CMF::TOPO_INIT/SET_SLOPEMIX' )
  CALL MAP_UTIL_NCERROR (NF90_CLOSE(NCID),'closing '//TRIM(CRIVPARNC), 'CMF::TOPO_INIT/SET_SLOPEMIX')
  CALL mapI2vecI(I2TEMP,I2MASK)

  !*** 2. Count supported mask values and verify full cell coverage
  I0=0
  I1=0
  DO ISEQ=1,NSEQMAX
    IF (I2MASK(ISEQ,1) == 1 ) THEN  !! kinematic wave applied
      I1=I1+1
    ENDIF
    IF (I2MASK(ISEQ,1) == 0 ) THEN 
      I0=I0+1
    ENDIF
  ENDDO
  WRITE(LOGNAM,*)'  SET_SLOPEMIX: sum(mask==0), sum(mask==1)',I0,I1
  IF ( I0+I1 .NE. NSEQMAX ) THEN 
     WRITE(LOGNAM,*)'ERROR [CMF::TOPO_INIT/SET_SLOPEMIX]: mask==0 + mask==1 does not match NSEQMAX'
     STOP 9
  ENDIF 

  DEALLOCATE(I2TEMP)
#endif
END SUBROUTINE SET_SLOPEMIX

END SUBROUTINE CMF_TOPO_INIT
!####################################################################


!####################################################################
SUBROUTINE MAP_UTIL_INPUT_ERROR(CFILE, MESSAGE, CONTEXT)
! Write a Map input diagnostic with its caller context and stop execution.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN)          :: CFILE
CHARACTER(LEN=*),INTENT(IN)          :: MESSAGE
CHARACTER(LEN=*),INTENT(IN),OPTIONAL :: CONTEXT

CHARACTER(LEN=256)                   :: CWHERE
!================================================

CWHERE='CMF_CTRL_MAPS_MOD/MAP_UTIL_INPUT_ERROR'
IF (PRESENT(CONTEXT)) CWHERE=CONTEXT

WRITE(LOGNAM,*) 'ERROR ['//TRIM(CWHERE)//']: Map input '//TRIM(CFILE)//': '//TRIM(MESSAGE)
STOP 9
END SUBROUTINE MAP_UTIL_INPUT_ERROR
!####################################################################

#ifdef UseCDF_CMF
!####################################################################
SUBROUTINE MAP_UTIL_NCERROR(STATUS, MESSAGE, CONTEXT)
! Write a contextual NetCDF diagnostic and preserve the NCERROR stop status.
USE NETCDF, ONLY: NF90_NOERR,NF90_STRERROR

IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN)   :: STATUS
CHARACTER(LEN=*),INTENT(IN)     :: MESSAGE,CONTEXT
!================================================

IF (STATUS /= NF90_NOERR) THEN
  WRITE(LOGNAM,*) 'ERROR ['//TRIM(CONTEXT)//']: '//TRIM(NF90_STRERROR(STATUS))//' '//TRIM(MESSAGE)
  STOP 10
ENDIF
END SUBROUTINE MAP_UTIL_NCERROR
#endif
!####################################################################


!####################################################################
INTEGER(KIND=JPIM) FUNCTION MAP_UTIL_INPUT_KIND(CFILE, CONTEXT)
! Return the individual Map format code selected from the filename extension.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN)          :: CFILE
CHARACTER(LEN=*),INTENT(IN),OPTIONAL :: CONTEXT

INTEGER(KIND=JPIM)                   :: NFILE
!================================================

NFILE=LEN_TRIM(CFILE)

IF (NFILE >= 3) THEN
  IF (CFILE(NFILE-2:NFILE) == '.nc') THEN
    MAP_UTIL_INPUT_KIND=2
    RETURN
  ENDIF
ENDIF

IF (NFILE >= 4) THEN
  IF (CFILE(NFILE-3:NFILE) == '.bin') THEN
    MAP_UTIL_INPUT_KIND=1
    RETURN
  ENDIF
ENDIF

IF (PRESENT(CONTEXT)) THEN
  CALL MAP_UTIL_INPUT_ERROR(CFILE,'unsupported extension; expected .bin or .nc', &
                            TRIM(CONTEXT)//'/MAP_UTIL_INPUT_KIND')
ELSE
  CALL MAP_UTIL_INPUT_ERROR(CFILE,'unsupported extension; expected .bin or .nc')
ENDIF
MAP_UTIL_INPUT_KIND=0
END FUNCTION MAP_UTIL_INPUT_KIND
!####################################################################


!####################################################################
SUBROUTINE MAP_UTIL_READ_REAL2D(CFILE,PRODUCT,VARNAME,R2DATA,IRECORD,CONTEXT)
! Read a real-valued raster from an individual Binary or NetCDF Map file.
! CFILE is the selected physical path; PRODUCT is the logical registry product.
USE YOS_CMF_INPUT, ONLY: NX,NY,LMAPEND
#ifdef UseCDF_CMF
USE YOS_CMF_INPUT, ONLY: NLFP
#endif
USE CMF_UTILS_MOD, ONLY: INQUIRE_FID,CONV_END
#ifdef UseCDF_CMF
USE NETCDF
#endif

IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN)            :: CFILE,PRODUCT,VARNAME
REAL(KIND=JPRM),INTENT(OUT)            :: R2DATA(:,:)
INTEGER(KIND=JPIM),INTENT(IN),OPTIONAL :: IRECORD
CHARACTER(LEN=*),INTENT(IN),OPTIONAL   :: CONTEXT

INTEGER(KIND=JPIM)                   :: IUNIT,IREC,IOS,FILEKIND
CHARACTER(LEN=256)                   :: CWHERE

#ifdef UseCDF_CMF
INTEGER(KIND=JPIM)                   :: NCID,VARID,STATUS,NDIMS,VARTYPE,DIMIDS(NF90_MAX_VAR_DIMS),DIMLEN
INTEGER(KIND=JPIM)                   :: IDIM,START3(3),COUNT3(3)
#endif
!================================================
!*** 1. Validate the destination and select the file format
! Binary uses one direct-access record per layer; NetCDF uses (NX,NY), or
! (NX,NY,NLFP) for layered data. The caller converts the grid to river order.
CWHERE='CMF_CTRL_MAPS_MOD/MAP_UTIL_READ_REAL2D'
IF (PRESENT(CONTEXT)) CWHERE=TRIM(CONTEXT)//'/MAP_UTIL_READ_REAL2D'

IF (SIZE(R2DATA,1) /= NX .OR. SIZE(R2DATA,2) /= NY) THEN
  CALL MAP_UTIL_INPUT_ERROR(CFILE,'internal destination array dimensions do not match NX,NY',TRIM(CWHERE))
ENDIF

WRITE(LOGNAM,*) '  MAP_UTIL_READ_REAL2D: variable ',TRIM(VARNAME)
IREC=1
IF (PRESENT(IRECORD)) IREC=IRECORD
FILEKIND=MAP_UTIL_INPUT_KIND(CFILE,CWHERE)

IF (FILEKIND == 1) THEN
  !*** 2. Read the requested Binary record
  IUNIT=INQUIRE_FID()
  OPEN(IUNIT,FILE=TRIM(CFILE),FORM='UNFORMATTED',ACCESS='DIRECT',RECL=4*NX*NY,IOSTAT=IOS)
  IF (IOS /= 0) CALL MAP_UTIL_INPUT_ERROR(CFILE,'cannot open Binary map',TRIM(CWHERE))
  READ(IUNIT,REC=IREC,IOSTAT=IOS) R2DATA
  IF (IOS /= 0) CALL MAP_UTIL_INPUT_ERROR(CFILE,'cannot read requested Binary record',TRIM(CWHERE))
  CLOSE(IUNIT)
  IF (LMAPEND) CALL CONV_END(R2DATA,NX,NY)
  RETURN
ENDIF

#ifdef UseCDF_CMF
!*** 3. Validate and read the NetCDF variable
STATUS=NF90_OPEN(TRIM(CFILE),NF90_NOWRITE,NCID)
IF (STATUS /= NF90_NOERR) CALL MAP_UTIL_INPUT_ERROR(CFILE,'cannot open NetCDF map: '//TRIM(NF90_STRERROR(STATUS)),TRIM(CWHERE))

CALL MAP_UTIL_RESOLVE_VARID(NCID,PRODUCT,VARNAME,VARID)
STATUS=NF90_INQUIRE_VARIABLE(NCID,VARID,NDIMS=NDIMS,XTYPE=VARTYPE,DIMIDS=DIMIDS)
IF (STATUS /= NF90_NOERR) CALL MAP_UTIL_INPUT_ERROR(CFILE,'cannot inspect NetCDF variable '//TRIM(VARNAME),TRIM(CWHERE))

IF (PRESENT(IRECORD)) THEN
  IF (NDIMS /= 3) CALL MAP_UTIL_INPUT_ERROR(CFILE,'variable '//TRIM(VARNAME)//' must have dimensions NX,NY,NLFP',TRIM(CWHERE))
ELSE
  IF (NDIMS /= 2) CALL MAP_UTIL_INPUT_ERROR(CFILE,'variable '//TRIM(VARNAME)//' must have dimensions NX,NY',TRIM(CWHERE))
ENDIF

DO IDIM=1,NDIMS
  STATUS=NF90_INQUIRE_DIMENSION(NCID,DIMIDS(IDIM),LEN=DIMLEN)
  IF (STATUS /= NF90_NOERR) CALL MAP_UTIL_INPUT_ERROR(CFILE,'cannot inspect a NetCDF dimension',TRIM(CWHERE))
  IF (IDIM == 1 .AND. DIMLEN /= NX) CALL MAP_UTIL_INPUT_ERROR(CFILE,'NetCDF first dimension does not equal NX',TRIM(CWHERE))
  IF (IDIM == 2 .AND. DIMLEN /= NY) CALL MAP_UTIL_INPUT_ERROR(CFILE,'NetCDF second dimension does not equal NY',TRIM(CWHERE))
  IF (IDIM == 3 .AND. DIMLEN /= NLFP) CALL MAP_UTIL_INPUT_ERROR(CFILE,'NetCDF third dimension does not equal NLFP',TRIM(CWHERE))
ENDDO

IF (VARTYPE /= NF90_FLOAT) CALL MAP_UTIL_INPUT_ERROR(CFILE,'NetCDF variable '//TRIM(VARNAME)//' must be float32',TRIM(CWHERE))

IF (PRESENT(IRECORD)) THEN
  IF (IRECORD < 1 .OR. IRECORD > NLFP) CALL MAP_UTIL_INPUT_ERROR(CFILE,'requested layer is outside 1..NLFP',TRIM(CWHERE))
  START3=(/1,1,IRECORD/)
  COUNT3=(/NX,NY,1/)
  CALL MAP_UTIL_NCERROR(NF90_GET_VAR(NCID,VARID,R2DATA,START3,COUNT3), &
                        'reading '//TRIM(VARNAME)//' from '//TRIM(CFILE),TRIM(CWHERE))
ELSE
  CALL MAP_UTIL_NCERROR(NF90_GET_VAR(NCID,VARID,R2DATA), &
                        'reading '//TRIM(VARNAME)//' from '//TRIM(CFILE),TRIM(CWHERE))
ENDIF

CALL MAP_UTIL_NCERROR(NF90_CLOSE(NCID),'closing '//TRIM(CFILE),TRIM(CWHERE))
#else
CALL MAP_UTIL_INPUT_ERROR(CFILE,'NetCDF input requires a UseCDF_CMF build',TRIM(CWHERE))
#endif

END SUBROUTINE MAP_UTIL_READ_REAL2D
!####################################################################


!####################################################################
SUBROUTINE MAP_UTIL_READ_INT2D(CFILE,PRODUCT,VARNAME,I2DATA,IRECORD,CONTEXT)
! Read an integer-valued raster from an individual Binary or NetCDF Map file.
! CFILE is the selected physical path; PRODUCT is the logical registry product.
USE YOS_CMF_INPUT, ONLY: NX,NY,LMAPEND
USE CMF_UTILS_MOD, ONLY: INQUIRE_FID,CONV_ENDI
#ifdef UseCDF_CMF
USE NETCDF
#endif

IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN)                :: CFILE,PRODUCT,VARNAME
INTEGER(KIND=JPIM),INTENT(OUT)             :: I2DATA(:,:)
INTEGER(KIND=JPIM),INTENT(IN),OPTIONAL     :: IRECORD
CHARACTER(LEN=*),INTENT(IN),OPTIONAL       :: CONTEXT

INTEGER(KIND=JPIM)                   :: IUNIT,IREC,IOS,FILEKIND
CHARACTER(LEN=256)                   :: CWHERE

#ifdef UseCDF_CMF
INTEGER(KIND=JPIM)                   :: NCID,VARID,STATUS,NDIMS,VARTYPE,DIMIDS(NF90_MAX_VAR_DIMS),DIMLEN
INTEGER(KIND=JPIM)                   :: IDIM
#endif
!================================================
!*** 1. Validate the destination and select the file format
! IRECORD selects a Binary record; NetCDF network components are separate
! variables (nextx and nexty) in two-dimensional arrays.
CWHERE='CMF_CTRL_MAPS_MOD/MAP_UTIL_READ_INT2D'
IF (PRESENT(CONTEXT)) CWHERE=TRIM(CONTEXT)//'/MAP_UTIL_READ_INT2D'

IF (SIZE(I2DATA,1) /= NX .OR. SIZE(I2DATA,2) /= NY) THEN
  CALL MAP_UTIL_INPUT_ERROR(CFILE,'internal destination array dimensions do not match NX,NY',TRIM(CWHERE))
ENDIF

WRITE(LOGNAM,*) '  MAP_UTIL_READ_INT2D: variable ',TRIM(VARNAME)
IREC=1
IF (PRESENT(IRECORD)) IREC=IRECORD
FILEKIND=MAP_UTIL_INPUT_KIND(CFILE,CWHERE)

IF (FILEKIND == 1) THEN
  !*** 2. Read the requested Binary record
  IUNIT=INQUIRE_FID()
  OPEN(IUNIT,FILE=TRIM(CFILE),FORM='UNFORMATTED',ACCESS='DIRECT',RECL=4*NX*NY,IOSTAT=IOS)
  IF (IOS /= 0) CALL MAP_UTIL_INPUT_ERROR(CFILE,'cannot open Binary map',TRIM(CWHERE))
  READ(IUNIT,REC=IREC,IOSTAT=IOS) I2DATA
  IF (IOS /= 0) CALL MAP_UTIL_INPUT_ERROR(CFILE,'cannot read requested Binary record',TRIM(CWHERE))
  CLOSE(IUNIT)
  IF (LMAPEND) CALL CONV_ENDI(I2DATA,NX,NY)
  RETURN
ENDIF

#ifdef UseCDF_CMF
!*** 3. Validate and read the NetCDF variable
STATUS=NF90_OPEN(TRIM(CFILE),NF90_NOWRITE,NCID)
IF (STATUS /= NF90_NOERR) CALL MAP_UTIL_INPUT_ERROR(CFILE,'cannot open NetCDF map: '//TRIM(NF90_STRERROR(STATUS)),TRIM(CWHERE))

CALL MAP_UTIL_RESOLVE_VARID(NCID,PRODUCT,VARNAME,VARID)
STATUS=NF90_INQUIRE_VARIABLE(NCID,VARID,NDIMS=NDIMS,XTYPE=VARTYPE,DIMIDS=DIMIDS)
IF (STATUS /= NF90_NOERR) CALL MAP_UTIL_INPUT_ERROR(CFILE,'cannot inspect NetCDF variable '//TRIM(VARNAME),TRIM(CWHERE))

IF (NDIMS /= 2) CALL MAP_UTIL_INPUT_ERROR(CFILE,'variable '//TRIM(VARNAME)//' must have dimensions NX,NY',TRIM(CWHERE))

DO IDIM=1,2
  STATUS=NF90_INQUIRE_DIMENSION(NCID,DIMIDS(IDIM),LEN=DIMLEN)
  IF (STATUS /= NF90_NOERR) CALL MAP_UTIL_INPUT_ERROR(CFILE,'cannot inspect a NetCDF dimension',TRIM(CWHERE))
  IF (IDIM == 1 .AND. DIMLEN /= NX) CALL MAP_UTIL_INPUT_ERROR(CFILE,'NetCDF first dimension does not equal NX',TRIM(CWHERE))
  IF (IDIM == 2 .AND. DIMLEN /= NY) CALL MAP_UTIL_INPUT_ERROR(CFILE,'NetCDF second dimension does not equal NY',TRIM(CWHERE))
ENDDO

IF (VARTYPE /= NF90_INT) CALL MAP_UTIL_INPUT_ERROR(CFILE,'NetCDF variable '//TRIM(VARNAME)//' must be int32',TRIM(CWHERE))

CALL MAP_UTIL_NCERROR(NF90_GET_VAR(NCID,VARID,I2DATA), &
                      'reading '//TRIM(VARNAME)//' from '//TRIM(CFILE),TRIM(CWHERE))

CALL MAP_UTIL_NCERROR(NF90_CLOSE(NCID),'closing '//TRIM(CFILE),TRIM(CWHERE))
#else
CALL MAP_UTIL_INPUT_ERROR(CFILE,'NetCDF input requires a UseCDF_CMF build',TRIM(CWHERE))
#endif

END SUBROUTINE MAP_UTIL_READ_INT2D
!####################################################################


END MODULE CMF_CTRL_MAPS_MOD
