MODULE CMF_CTRL_UPSINF_MOD
!==========================================================
!* PURPOSE: Read fixed-interval upstream inflow datasets and update model cells.
!*
!* External discharge is applied at configured receiving river cells. This
!* module owns input metadata and the active interval values; routing remains
!* in the existing model calculation modules.
!*
!* (C) D. Yamazaki (U-Tokyo) March 2026
!*
!* Licensed under the Apache License, Version 2.0 (the "License").
!* You may not use this file except in compliance with the License.
!* You may obtain a copy of the License at:
!* http://www.apache.org/licenses/LICENSE-2.0
!*
!* Unless required by applicable law or agreed to in writing, software
!* distributed under the License is distributed on an "AS IS" BASIS,
!* WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
!* See the License for the specific language governing permissions and
!* limitations under the License.
!==========================================================
USE PARKIND1,                ONLY: JPIM, JPIB, JPRB
USE YOS_CMF_INPUT,           ONLY: LOGNAM, LUPSINF, DT, LLEAPYR, NX, NY
USE YOS_CMF_MAP,              ONLY: NSEQMAX, I2VECTOR
USE YOS_CMF_PROG,             ONLY: D2UPSINF
USE YOS_CMF_TIME,             ONLY: KMIN, KMINNEXT
USE CMF_UTILS_MOD,            ONLY: INQUIRE_FID, SPLIT_CSV_RECORD, CSV_COLUMN, MIN2DATE, SPLITDATE, SPLITHOUR
USE CMF_CF_TIME_MOD,          ONLY: cf_datetime_to_minutes
#ifdef UseCDF_CMF
USE CMF_CF_TIME_MOD,          ONLY: cf_time_axis, cf_read_time_axis, cf_calendar_matches_lleapyr
USE NETCDF
#endif
USE, INTRINSIC :: IEEE_ARITHMETIC, ONLY: IEEE_IS_FINITE

IMPLICIT NONE
PRIVATE
SAVE

!*** Namelist configuration
CHARACTER(LEN=256) :: CINFFMT   !! Input format: CSV or NetCDF.
CHARACTER(LEN=256) :: CINFREQ   !! File partition: SEQ, YEAR, MON, or DAY.
INTEGER(KIND=JPIM) :: IFRQ_INF  !! Fixed input interval [hours]; default is 24.
CHARACTER(LEN=256) :: CINFDIR   !! Directory containing the active Q partition.
CHARACTER(LEN=256) :: CINFPOINT !! CSV point metadata filename; unused for NetCDF.
CHARACTER(LEN=256) :: CINFPRE   !! Input partition filename prefix.
CHARACTER(LEN=256) :: CINFSUF   !! Input partition filename suffix.
NAMELIST /NUPSINF/ CINFFMT, CINFREQ, IFRQ_INF, CINFDIR, CINFPOINT, CINFPRE, CINFSUF

!*** Point metadata
INTEGER(KIND=JPIM) :: NINF=0                    !! Number of configured inflow points.
INTEGER(KIND=JPIM), ALLOCATABLE :: INF_ID(:)  !! Positive point identifiers.
INTEGER(KIND=JPIM), ALLOCATABLE :: INF_X(:)   !! Model X index for each point [1-based].
INTEGER(KIND=JPIM), ALLOCATABLE :: INF_Y(:)   !! Model Y index for each point [1-based].

!*** Model-cell mapping
INTEGER(KIND=JPIM), ALLOCATABLE :: INF_SEQ(:) !! Active river vector for each point.

!*** Active time-series data
INTEGER(KIND=JPIM) :: NREC=0                    !! Records loaded from the active partition.
INTEGER(KIND=JPIB), ALLOCATABLE :: INF_TIME(:) !! Interval starts [model-calendar minutes].
REAL(KIND=JPRB), ALLOCATABLE :: INF_Q(:,:)    !! Q(point, record) [m3/s].

!*** Time and file selection state
INTEGER(KIND=JPIM) :: LAST_RECORD=0            !! Record currently applied to D2UPSINF.
CHARACTER(LEN=512) :: CURRENT_FILE=''          !! Filename owning INF_TIME and INF_Q.

PUBLIC :: CMF_UPSINF_NMLIST, CMF_UPSINF_INIT, CMF_UPSINF_UPDATE, CMF_UPSINF_END
CONTAINS

! -- CMF_UPSINF_NMLIST : read and validate the optional inflow configuration
! -- CMF_UPSINF_INIT   : load point metadata and initialize runtime state
! -- CMF_UPSINF_UPDATE : retain the Q values for the active input interval
! -- CMF_UPSINF_END    : release module-owned data
!
! -- Module utilities (private)
!    -- UPSINF_UTIL_READ_POINTS       : read CSV point metadata
!    -- UPSINF_UTIL_LOAD_CURRENT_FILE : resolve and read the active partition
!    -- UPSINF_UTIL_READ_CSV          : read one CSV partition into memory
!    -- UPSINF_UTIL_READ_NC           : validate and read one NetCDF partition
!    -- UPSINF_UTIL_SELECT_RECORD     : select a fixed interval in constant time
!    -- UPSINF_UTIL_PARSE_TIME        : convert a CSV interval-start timestamp
!    -- UPSINF_UTIL_CALENDAR          : return the model calendar name
!    -- UPSINF_UTIL_POINT_PATH        : resolve the point metadata path
!    -- UPSINF_UTIL_JOIN_PATH         : join a directory and filename
!    -- UPSINF_UTIL_UPPER             : normalize a setting value
!    -- UPSINF_UTIL_LOWER             : normalize a NetCDF unit string
!    -- UPSINF_UTIL_IS_M3S             : recognize supported m3/s spellings
!    -- UPSINF_UTIL_INT               : format a point identifier
!    -- UPSINF_UTIL_NCERROR           : report a NetCDF operation failure
!    -- UPSINF_UTIL_ERROR             : report a fatal inflow error

SUBROUTINE CMF_UPSINF_NMLIST
! Read and validate the optional inflow namelist.
USE YOS_CMF_INPUT, ONLY: CSETFILE, NSETFILE

IMPLICIT NONE
INTEGER(KIND=JPIM) :: IOS
CHARACTER(LEN=256) :: MESSAGE

!================================================
WRITE(LOGNAM,*) ''
WRITE(LOGNAM,*) 'CMF::UPSINF_NMLIST: START'
NSETFILE=INQUIRE_FID()
OPEN(NSETFILE,FILE=CSETFILE,STATUS='OLD',ACTION='READ',IOSTAT=IOS)
IF (IOS/=0) CALL UPSINF_UTIL_ERROR('cannot open settings file '//TRIM(CSETFILE))
CINFFMT='CSV'
CINFREQ='SEQ'
IFRQ_INF=24
CINFDIR='./'
CINFPOINT='inflow_points.csv'
CINFPRE='inflow'
CINFSUF='.csv'
REWIND(NSETFILE)
READ(NSETFILE,NML=NUPSINF,IOSTAT=IOS,IOMSG=MESSAGE)
CLOSE(NSETFILE)
IF (IOS/=0) CALL UPSINF_UTIL_ERROR('invalid NUPSINF namelist: '//TRIM(MESSAGE))
CINFFMT=UPSINF_UTIL_UPPER(TRIM(ADJUSTL(CINFFMT)))
CINFREQ=UPSINF_UTIL_UPPER(TRIM(ADJUSTL(CINFREQ)))
IF (CINFFMT/='CSV' .AND. CINFFMT/='NC') CALL UPSINF_UTIL_ERROR('CINFFMT must be CSV or NC')
IF (CINFREQ/='SEQ' .AND. CINFREQ/='YEAR' .AND. CINFREQ/='MON' .AND. CINFREQ/='DAY') &
  CALL UPSINF_UTIL_ERROR('CINFREQ must be SEQ, YEAR, MON, or DAY')
IF (IFRQ_INF<1) CALL UPSINF_UTIL_ERROR('IFRQ_INF must be a positive integer number of hours')
IF (CINFREQ/='SEQ' .AND. MOD(24,IFRQ_INF)/=0) &
  CALL UPSINF_UTIL_ERROR('DAY/MON/YEAR partitions require IFRQ_INF to divide 24 hours')
IF (DT<=0._JPRB .OR. MOD(INT(IFRQ_INF*3600,JPIM),INT(DT,JPIM))/=0) &
  CALL UPSINF_UTIL_ERROR('model base timestep must divide the IFRQ_INF interval')
#ifdef UseMPI_CMF
CALL UPSINF_UTIL_ERROR('LUPSINF is not supported by MPI builds; use Serial or OpenMP')
#endif
WRITE(LOGNAM,*) 'CMF::UPSINF_NMLIST: format=',TRIM(CINFFMT),' partition=',TRIM(CINFREQ), &
  ' interval_hours=',IFRQ_INF,' points_from_metadata'
WRITE(LOGNAM,*) 'CMF::UPSINF_NMLIST: directory=',TRIM(CINFDIR),' prefix=',TRIM(CINFPRE),' suffix=',TRIM(CINFSUF)
WRITE(LOGNAM,*) 'CMF::UPSINF_NMLIST: END'
END SUBROUTINE CMF_UPSINF_NMLIST

SUBROUTINE CMF_UPSINF_INIT
! Read point definitions, map them to active river vectors, and initialize Q.
IMPLICIT NONE
INTEGER(KIND=JPIM) :: I

!================================================
WRITE(LOGNAM,*) 'CMF::UPSINF_INIT: START'
IF (.NOT.LUPSINF) THEN
  WRITE(LOGNAM,*) 'CMF::UPSINF_INIT: END'
  RETURN
ENDIF
!*** 1. Load point metadata and the initial partition
IF (TRIM(CINFFMT)=='CSV') CALL UPSINF_UTIL_READ_POINTS
IF (TRIM(CINFFMT)=='NC') CALL UPSINF_UTIL_LOAD_CURRENT_FILE(KMIN)
IF (NINF<1) CALL UPSINF_UTIL_ERROR('no inflow points were configured')
DO I=1,NINF
  INF_SEQ(I)=I2VECTOR(INF_X(I),INF_Y(I))
  IF (INF_SEQ(I)<1 .OR. INF_SEQ(I)>NSEQMAX) &
    CALL UPSINF_UTIL_ERROR('point '//TRIM(UPSINF_UTIL_INT(INF_ID(I)))//' is not an active model cell')
ENDDO
CALL UPSINF_UTIL_LOAD_CURRENT_FILE(KMIN)

! CMF_PROG_INIT allocates and clears D2UPSINF after this input setup routine.
! Keep only the selection state here; CMF_UPSINF_UPDATE applies the first Q.
LAST_RECORD=0
WRITE(LOGNAM,*) 'CMF::UPSINF_INIT: points=',NINF,' initial file=',TRIM(CURRENT_FILE)
WRITE(LOGNAM,*) 'CMF::UPSINF_INIT: END'
END SUBROUTINE CMF_UPSINF_INIT

SUBROUTINE CMF_UPSINF_UPDATE
! Keep D2UPSINF set to the interval mean that covers the current model time.
! This is a high-frequency hook; it logs only when the active Q record changes.
IMPLICIT NONE
INTEGER(KIND=JPIM) :: I,IREC,IDATE,IHHMM,IHOUR,IMIN,INTERVAL_MIN,IOS
INTEGER(KIND=JPIB) :: NOW_MIN,NEXT_MIN
CHARACTER(LEN=256) :: MESSAGE

!================================================
IF (.NOT.LUPSINF) RETURN
!*** 1. Resolve the active file and current model time
! Restart state stores model time, so file and record selection is derived anew here.
CALL UPSINF_UTIL_LOAD_CURRENT_FILE(KMIN)
INTERVAL_MIN=IFRQ_INF*60
CALL MIN2DATE(KMIN,IDATE,IHHMM)
CALL SPLITHOUR(IHHMM,IHOUR,IMIN)
CALL cf_datetime_to_minutes(UPSINF_UTIL_CALENDAR(),IDATE,IHOUR,IMIN,NOW_MIN,IOS,MESSAGE)
IF (IOS/=0) CALL UPSINF_UTIL_ERROR('cannot resolve current inflow time: '//TRIM(MESSAGE))

!*** 2. Select the record and validate the selected interval boundary
IREC=UPSINF_UTIL_SELECT_RECORD(NOW_MIN)
! KMIN is elapsed from YYYY0; compare the step end in the Inflow CF time basis.
NEXT_MIN=NOW_MIN+INT(KMINNEXT-KMIN,JPIB)
IF (KMINNEXT>KMIN .AND. NEXT_MIN>INF_TIME(IREC)+INT(INTERVAL_MIN,JPIB)) &
  CALL UPSINF_UTIL_ERROR('a model base timestep crosses an inflow interval boundary; reduce DT or align the start time')

!*** 3. Update receiving cells only when the selected record changes
! Q is piecewise constant, so its receiving cells retain the value until a new interval begins.
IF (IREC/=LAST_RECORD) THEN
  DO I=1,NINF
    D2UPSINF(INF_SEQ(I),1)=INF_Q(I,IREC)
  ENDDO
  LAST_RECORD=IREC
  WRITE(LOGNAM,*) 'CMF::UPSINF_UPDATE: file=',TRIM(CURRENT_FILE),' record=',IREC, &
    ' time=',KMIN,' Q(first)=',INF_Q(1,IREC)
ENDIF
END SUBROUTINE CMF_UPSINF_UPDATE

SUBROUTINE CMF_UPSINF_END
! Release arrays owned by this module and reset the interval selection state.
IMPLICIT NONE

!================================================
WRITE(LOGNAM,*) 'CMF::UPSINF_END: START'
IF (ALLOCATED(INF_ID)) DEALLOCATE(INF_ID,INF_X,INF_Y,INF_SEQ)
IF (ALLOCATED(INF_TIME)) DEALLOCATE(INF_TIME)
IF (ALLOCATED(INF_Q)) DEALLOCATE(INF_Q)
NINF=0
NREC=0
LAST_RECORD=0
CURRENT_FILE=''
WRITE(LOGNAM,*) 'CMF::UPSINF_END: END'
END SUBROUTINE CMF_UPSINF_END

SUBROUTINE UPSINF_UTIL_READ_POINTS
! Read CSV columns that identify each receiving model cell.
IMPLICIT NONE
INTEGER :: UNIT,IOS,NHEADER,NFIELDS,STATUS,ROW,IDCOL,IXCOL,IYCOL,ID,IX,IY,I
CHARACTER(LEN=4096) :: LINE
CHARACTER(LEN=1024) :: FIELDS(128),HEADER(128)
CHARACTER(LEN=512) :: PATH

!================================================
PATH=UPSINF_UTIL_POINT_PATH()
OPEN(NEWUNIT=UNIT,FILE=TRIM(PATH),STATUS='OLD',ACTION='READ',IOSTAT=IOS)
IF (IOS/=0) CALL UPSINF_UTIL_ERROR('cannot open point CSV: '//TRIM(PATH))
READ(UNIT,'(A)',IOSTAT=IOS) LINE
IF (IOS/=0) CALL UPSINF_UTIL_ERROR('point CSV has no header: '//TRIM(PATH))
CALL SPLIT_CSV_RECORD(TRIM(LINE),HEADER,NHEADER,STATUS)
IF (STATUS/=0) CALL UPSINF_UTIL_ERROR('invalid point CSV header')
IDCOL=CSV_COLUMN(HEADER,NHEADER,'id')
IXCOL=CSV_COLUMN(HEADER,NHEADER,'ix')
IYCOL=CSV_COLUMN(HEADER,NHEADER,'iy')
IF (MIN(IDCOL,IXCOL,IYCOL)==0) CALL UPSINF_UTIL_ERROR('point CSV requires unique id, ix, and iy columns')
NINF=0
DO
  READ(UNIT,'(A)',IOSTAT=IOS) LINE
  IF (IOS<0) EXIT
  IF (IOS/=0) CALL UPSINF_UTIL_ERROR('error reading point CSV')
  IF (LEN_TRIM(LINE)==0) CYCLE
  NINF=NINF+1
ENDDO
IF (NINF<1) CALL UPSINF_UTIL_ERROR('point CSV contains no data rows')
REWIND(UNIT)
READ(UNIT,'(A)') LINE
ALLOCATE(INF_ID(NINF),INF_X(NINF),INF_Y(NINF),INF_SEQ(NINF))
DO ROW=1,NINF
  READ(UNIT,'(A)',IOSTAT=IOS) LINE
  IF (IOS/=0) CALL UPSINF_UTIL_ERROR('truncated point CSV')
  CALL SPLIT_CSV_RECORD(TRIM(LINE),FIELDS,NFIELDS,STATUS)
  IF (STATUS/=0 .OR. NFIELDS/=NHEADER) CALL UPSINF_UTIL_ERROR('invalid point CSV row')
  READ(FIELDS(IDCOL),*,IOSTAT=IOS) ID
  IF (IOS/=0) CALL UPSINF_UTIL_ERROR('invalid point id: '//TRIM(FIELDS(IDCOL)))
  READ(FIELDS(IXCOL),*,IOSTAT=IOS) IX
  IF (IOS/=0) CALL UPSINF_UTIL_ERROR('invalid point ix: '//TRIM(FIELDS(IXCOL)))
  READ(FIELDS(IYCOL),*,IOSTAT=IOS) IY
  IF (IOS/=0) CALL UPSINF_UTIL_ERROR('invalid point iy: '//TRIM(FIELDS(IYCOL)))
  IF (ID<=0 .OR. IX<1 .OR. IX>NX .OR. IY<1 .OR. IY>NY) CALL UPSINF_UTIL_ERROR('point ID or grid index is out of range')
  IF (ANY(INF_ID(:ROW-1)==ID)) CALL UPSINF_UTIL_ERROR('duplicate point id: '//TRIM(UPSINF_UTIL_INT(ID)))
  IF (ROW>1) THEN
    DO I=1,ROW-1
      IF (INF_X(I)==IX .AND. INF_Y(I)==IY) CALL UPSINF_UTIL_ERROR('duplicate inflow grid cell')
    ENDDO
  ENDIF
  INF_ID(ROW)=ID
  INF_X(ROW)=IX
  INF_Y(ROW)=IY
ENDDO
CLOSE(UNIT)
END SUBROUTINE UPSINF_UTIL_READ_POINTS

SUBROUTINE UPSINF_UTIL_LOAD_CURRENT_FILE(KMINNOW)
! Read a partition only when its resolved filename differs from the active one.
IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: KMINNOW
INTEGER(KIND=JPIM) :: IDATE,IHHMM,IYEAR,IMON,IDAY
CHARACTER(LEN=8) :: TAG
CHARACTER(LEN=512) :: PATH

!================================================
CALL MIN2DATE(KMINNOW,IDATE,IHHMM)
CALL SPLITDATE(IDATE,IYEAR,IMON,IDAY)
TAG=''
SELECT CASE(TRIM(CINFREQ))
CASE('SEQ')
  PATH=UPSINF_UTIL_JOIN_PATH(TRIM(CINFDIR),TRIM(CINFPRE)//TRIM(CINFSUF))
CASE('YEAR')
  WRITE(TAG,'(I4.4)') IYEAR
  PATH=UPSINF_UTIL_JOIN_PATH(TRIM(CINFDIR),TRIM(CINFPRE)//'_'//TRIM(TAG)//TRIM(CINFSUF))
CASE('MON')
  WRITE(TAG,'(I4.4,I2.2)') IYEAR,IMON
  PATH=UPSINF_UTIL_JOIN_PATH(TRIM(CINFDIR),TRIM(CINFPRE)//'_'//TRIM(TAG)//TRIM(CINFSUF))
CASE('DAY')
  WRITE(TAG,'(I4.4,I2.2,I2.2)') IYEAR,IMON,IDAY
  PATH=UPSINF_UTIL_JOIN_PATH(TRIM(CINFDIR),TRIM(CINFPRE)//'_'//TRIM(TAG)//TRIM(CINFSUF))
END SELECT
IF (TRIM(PATH)==TRIM(CURRENT_FILE)) RETURN
IF (ALLOCATED(INF_TIME)) DEALLOCATE(INF_TIME)
IF (ALLOCATED(INF_Q)) DEALLOCATE(INF_Q)
IF (TRIM(CINFFMT)=='CSV') THEN
  CALL UPSINF_UTIL_READ_CSV(TRIM(PATH))
ELSE
#ifdef UseCDF_CMF
  CALL UPSINF_UTIL_READ_NC(TRIM(PATH))
#else
  CALL UPSINF_UTIL_ERROR('CINFFMT=NC requires a UseCDF_CMF build')
#endif
ENDIF
CURRENT_FILE=TRIM(PATH)
LAST_RECORD=0
END SUBROUTINE UPSINF_UTIL_LOAD_CURRENT_FILE

SUBROUTINE UPSINF_UTIL_READ_CSV(PATH)
! Load CSV interval starts and discharge values into the common runtime arrays.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: PATH
INTEGER :: UNIT,IOS,NHEADER,NFIELDS,STATUS,ROW,ITIME,I
CHARACTER(LEN=4096) :: LINE
CHARACTER(LEN=1024) :: HEADER(128),FIELDS(128)
CHARACTER(LEN=32) :: QNAME
INTEGER(KIND=JPIM),ALLOCATABLE :: COLMAP(:)
REAL(KIND=JPRB) :: VALUE

!================================================
OPEN(NEWUNIT=UNIT,FILE=TRIM(PATH),STATUS='OLD',ACTION='READ',IOSTAT=IOS)
IF (IOS/=0) CALL UPSINF_UTIL_ERROR('cannot open inflow CSV: '//TRIM(PATH))
READ(UNIT,'(A)',IOSTAT=IOS) LINE
IF (IOS/=0) CALL UPSINF_UTIL_ERROR('inflow CSV has no header: '//TRIM(PATH))
CALL SPLIT_CSV_RECORD(TRIM(LINE),HEADER,NHEADER,STATUS)
IF (STATUS/=0) CALL UPSINF_UTIL_ERROR('invalid inflow CSV header')
ITIME=CSV_COLUMN(HEADER,NHEADER,'time')
IF (ITIME==0) CALL UPSINF_UTIL_ERROR('inflow CSV requires one time column')
ALLOCATE(COLMAP(NINF))
COLMAP=0
DO I=1,NINF
  WRITE(QNAME,'(A,I0)') 'Q',INF_ID(I)
  COLMAP(I)=CSV_COLUMN(HEADER,NHEADER,TRIM(QNAME))
  IF (COLMAP(I)==0) CALL UPSINF_UTIL_ERROR('inflow CSV missing unique column '//TRIM(QNAME))
ENDDO
NREC=0
DO
  READ(UNIT,'(A)',IOSTAT=IOS) LINE
  IF (IOS<0) EXIT
  IF (IOS/=0) CALL UPSINF_UTIL_ERROR('error reading inflow CSV')
  IF (LEN_TRIM(LINE)>0) NREC=NREC+1
ENDDO
IF (NREC<1) CALL UPSINF_UTIL_ERROR('inflow CSV contains no data records')
ALLOCATE(INF_TIME(NREC),INF_Q(NINF,NREC))
REWIND(UNIT)
READ(UNIT,'(A)') LINE
DO ROW=1,NREC
  READ(UNIT,'(A)',IOSTAT=IOS) LINE
  IF (IOS/=0) CALL UPSINF_UTIL_ERROR('truncated inflow CSV')
  CALL SPLIT_CSV_RECORD(TRIM(LINE),FIELDS,NFIELDS,STATUS)
  IF (STATUS/=0 .OR. NFIELDS/=NHEADER) CALL UPSINF_UTIL_ERROR('malformed inflow CSV record')
  CALL UPSINF_UTIL_PARSE_TIME(TRIM(FIELDS(ITIME)),INF_TIME(ROW))
  IF (ROW>1) THEN
    IF ((INF_TIME(ROW)-INF_TIME(ROW-1))/=IFRQ_INF*60) &
      CALL UPSINF_UTIL_ERROR('CSV time axis has a gap, overlap, or irregular interval')
  ENDIF
  DO I=1,NINF
    READ(FIELDS(COLMAP(I)),*,IOSTAT=IOS) VALUE
    IF (IOS/=0 .OR. .NOT.IEEE_IS_FINITE(VALUE) .OR. VALUE<0._JPRB) &
      CALL UPSINF_UTIL_ERROR('inflow CSV contains invalid or negative Q for '//TRIM(HEADER(COLMAP(I))))
    INF_Q(I,ROW)=VALUE
  ENDDO
ENDDO
CLOSE(UNIT)
END SUBROUTINE UPSINF_UTIL_READ_CSV

#ifdef UseCDF_CMF
SUBROUTINE UPSINF_UTIL_READ_NC(PATH)
! Validate NetCDF point, unit and CF-time metadata before loading Q values.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: PATH
INTEGER :: NCID,STATUS,TIMEID,POINTID,VARID,INFLOWID,NTIME,NPOINT,NDIMS,DIMIDS(NF90_MAX_VAR_DIMS)
INTEGER :: I,J,IOS,REC
INTEGER(KIND=JPIM),ALLOCATABLE :: IDS(:),XS(:),YS(:)
REAL(KIND=JPRB),ALLOCATABLE :: RAW(:,:)
REAL(KIND=JPRB) :: VALUE,FILL_VALUE,MISSING_VALUE
LOGICAL :: HAS_FILL,HAS_MISSING
CHARACTER(LEN=256) :: MESSAGE
CHARACTER(LEN=64) :: UNITS
TYPE(cf_time_axis) :: TIME_AXIS

!================================================
STATUS=NF90_OPEN(TRIM(PATH),NF90_NOWRITE,NCID)
IF (STATUS/=NF90_NOERR) CALL UPSINF_UTIL_ERROR('cannot open inflow NetCDF: '//TRIM(PATH))

STATUS=NF90_INQ_DIMID(NCID,'time',TIMEID)
IF (STATUS/=NF90_NOERR) CALL UPSINF_UTIL_NCERROR(STATUS,'finding time dimension')
STATUS=NF90_INQUIRE_DIMENSION(NCID,TIMEID,LEN=NTIME)
IF (STATUS/=NF90_NOERR) CALL UPSINF_UTIL_NCERROR(STATUS,'reading time dimension')
STATUS=NF90_INQ_DIMID(NCID,'point',POINTID)
IF (STATUS/=NF90_NOERR) CALL UPSINF_UTIL_NCERROR(STATUS,'finding point dimension')
STATUS=NF90_INQUIRE_DIMENSION(NCID,POINTID,LEN=NPOINT)
IF (STATUS/=NF90_NOERR) CALL UPSINF_UTIL_NCERROR(STATUS,'reading point dimension')
IF (NINF>0 .AND. NPOINT/=NINF) CALL UPSINF_UTIL_ERROR('NetCDF point count differs from configured point metadata')

!*** 1. Read and validate point metadata
STATUS=NF90_INQ_VARID(NCID,'point_id',VARID)
IF (STATUS/=NF90_NOERR) CALL UPSINF_UTIL_NCERROR(STATUS,'finding point_id')
ALLOCATE(IDS(NPOINT),XS(NPOINT),YS(NPOINT))
STATUS=NF90_GET_VAR(NCID,VARID,IDS)
IF (STATUS/=NF90_NOERR) CALL UPSINF_UTIL_NCERROR(STATUS,'reading point_id')
STATUS=NF90_INQ_VARID(NCID,'ix',VARID)
IF (STATUS/=NF90_NOERR) CALL UPSINF_UTIL_NCERROR(STATUS,'finding ix')
STATUS=NF90_GET_VAR(NCID,VARID,XS)
IF (STATUS/=NF90_NOERR) CALL UPSINF_UTIL_NCERROR(STATUS,'reading ix')
STATUS=NF90_INQ_VARID(NCID,'iy',VARID)
IF (STATUS/=NF90_NOERR) CALL UPSINF_UTIL_NCERROR(STATUS,'finding iy')
STATUS=NF90_GET_VAR(NCID,VARID,YS)
IF (STATUS/=NF90_NOERR) CALL UPSINF_UTIL_NCERROR(STATUS,'reading iy')
IF (NINF==0) THEN
  NINF=NPOINT
  ALLOCATE(INF_ID(NINF),INF_X(NINF),INF_Y(NINF),INF_SEQ(NINF))
  INF_ID=IDS
  INF_X=XS
  INF_Y=YS
  DO I=1,NINF
    IF (INF_ID(I)<=0 .OR. INF_X(I)<1 .OR. INF_X(I)>NX .OR. INF_Y(I)<1 .OR. INF_Y(I)>NY) &
      CALL UPSINF_UTIL_ERROR('NetCDF point ID or grid index is out of range')
    IF (ANY(INF_ID(:I-1)==INF_ID(I))) CALL UPSINF_UTIL_ERROR('duplicate NetCDF point_id')
    DO J=1,I-1
      IF (INF_X(J)==INF_X(I) .AND. INF_Y(J)==INF_Y(I)) CALL UPSINF_UTIL_ERROR('duplicate NetCDF inflow grid cell')
    ENDDO
  ENDDO
ELSE
  DO I=1,NINF
    J=0
    DO REC=1,NPOINT
      IF (IDS(REC)==INF_ID(I)) J=REC
    ENDDO
    IF (J==0) CALL UPSINF_UTIL_ERROR('NetCDF point_id set differs from configured point metadata')
    IF (XS(J)/=INF_X(I) .OR. YS(J)/=INF_Y(I)) CALL UPSINF_UTIL_ERROR('NetCDF point cell differs from configured point metadata')
  ENDDO
ENDIF

!*** 2. Validate the inflow field and shared CF interval axis
STATUS=NF90_INQ_VARID(NCID,'inflow',INFLOWID)
IF (STATUS/=NF90_NOERR) CALL UPSINF_UTIL_NCERROR(STATUS,'finding inflow')
STATUS=NF90_INQUIRE_VARIABLE(NCID,INFLOWID,NDIMS=NDIMS,DIMIDS=DIMIDS)
IF (STATUS/=NF90_NOERR .OR. NDIMS/=2) CALL UPSINF_UTIL_ERROR('NetCDF inflow must be two-dimensional (time, point)')
IF (DIMIDS(1)/=POINTID .OR. DIMIDS(2)/=TIMEID) CALL UPSINF_UTIL_ERROR('NetCDF inflow dimensions must be (time, point)')
STATUS=NF90_GET_ATT(NCID,INFLOWID,'units',UNITS)
IF (STATUS/=NF90_NOERR) CALL UPSINF_UTIL_ERROR('NetCDF inflow must declare discharge units')
IF (.NOT.UPSINF_UTIL_IS_M3S(UNITS)) &
  CALL UPSINF_UTIL_ERROR('NetCDF inflow units must represent m3/s; found '//TRIM(UNITS))

CALL cf_read_time_axis(NCID,'time',TIME_AXIS,IOS,MESSAGE)
IF (IOS/=0) CALL UPSINF_UTIL_ERROR('invalid NetCDF CF time axis: '//TRIM(MESSAGE))
IF (.NOT.cf_calendar_matches_lleapyr(TIME_AXIS%calendar,LLEAPYR,IOS,MESSAGE)) &
  CALL UPSINF_UTIL_ERROR('NetCDF calendar mismatch: '//TRIM(MESSAGE))
IF (.NOT.TIME_AXIS%has_bounds) CALL UPSINF_UTIL_ERROR('NetCDF inflow time_bounds are required')
IF (TIME_AXIS%dt_minutes/=INT(IFRQ_INF*60,JPIB)) &
  CALL UPSINF_UTIL_ERROR('NetCDF interval differs from IFRQ_INF')
! Q records represent [lower, upper); the coordinate therefore labels the interval start.
IF (ANY(TIME_AXIS%center_minutes/=TIME_AXIS%lower_minutes)) &
  CALL UPSINF_UTIL_ERROR('NetCDF time labels must identify interval starts')
IF (TIME_AXIS%ntime/=NTIME) CALL UPSINF_UTIL_ERROR('NetCDF time dimension does not match the CF time axis')
NREC=NTIME
ALLOCATE(INF_TIME(NREC))
INF_TIME=TIME_AXIS%lower_minutes

!*** 3. Read Q and reject missing or nonphysical values
ALLOCATE(RAW(NPOINT,NTIME),INF_Q(NINF,NTIME))
STATUS=NF90_GET_VAR(NCID,INFLOWID,RAW)
IF (STATUS/=NF90_NOERR) CALL UPSINF_UTIL_NCERROR(STATUS,'reading inflow values')
STATUS=NF90_GET_ATT(NCID,INFLOWID,'_FillValue',FILL_VALUE)
IF (STATUS/=NF90_NOERR .AND. STATUS/=NF90_ENOTATT) CALL UPSINF_UTIL_NCERROR(STATUS,'reading inflow _FillValue')
HAS_FILL=STATUS==NF90_NOERR
STATUS=NF90_GET_ATT(NCID,INFLOWID,'missing_value',MISSING_VALUE)
IF (STATUS/=NF90_NOERR .AND. STATUS/=NF90_ENOTATT) &
  CALL UPSINF_UTIL_NCERROR(STATUS,'reading inflow missing_value')
HAS_MISSING=STATUS==NF90_NOERR
DO I=1,NINF
  J=0
  DO REC=1,NPOINT
    IF (IDS(REC)==INF_ID(I)) J=REC
  ENDDO
  INF_Q(I,:)=RAW(J,:)
  DO REC=1,NTIME
    VALUE=INF_Q(I,REC)
    IF (HAS_FILL .AND. VALUE==FILL_VALUE) CALL UPSINF_UTIL_ERROR('NetCDF inflow contains its _FillValue')
    IF (HAS_MISSING .AND. VALUE==MISSING_VALUE) &
      CALL UPSINF_UTIL_ERROR('NetCDF inflow contains its missing_value')
    IF (.NOT.IEEE_IS_FINITE(VALUE) .OR. VALUE<0._JPRB) CALL UPSINF_UTIL_ERROR('NetCDF inflow has non-finite or negative Q')
  ENDDO
ENDDO
STATUS=NF90_CLOSE(NCID)
IF (STATUS/=NF90_NOERR) CALL UPSINF_UTIL_NCERROR(STATUS,'closing inflow dataset')
END SUBROUTINE UPSINF_UTIL_READ_NC
#endif

INTEGER(KIND=JPIM) FUNCTION UPSINF_UTIL_SELECT_RECORD(NOW_MIN) RESULT(IREC)
! Select the fixed interval containing NOW_MIN without scanning the time axis.
IMPLICIT NONE
INTEGER(KIND=JPIB),INTENT(IN) :: NOW_MIN
INTEGER(KIND=JPIB) :: OFFSET_MIN,INTERVAL_MIN

!================================================
INTERVAL_MIN=INT(IFRQ_INF*60,JPIB)
OFFSET_MIN=NOW_MIN-INF_TIME(1)
IF (OFFSET_MIN<0_JPIB) CALL UPSINF_UTIL_ERROR('inflow dataset does not cover the current model time')
! CSV/NetCDF readers validate a complete fixed interval sequence before this direct index is used.
IREC=INT(OFFSET_MIN/INTERVAL_MIN,JPIM)+1
IF (IREC<1 .OR. IREC>NREC) &
  CALL UPSINF_UTIL_ERROR('inflow dataset does not cover the current model time')
IF (NOW_MIN>=INF_TIME(IREC)+INTERVAL_MIN) &
  CALL UPSINF_UTIL_ERROR('selected inflow record does not cover the current model time')
END FUNCTION UPSINF_UTIL_SELECT_RECORD

SUBROUTINE UPSINF_UTIL_PARSE_TIME(TEXT,VALUE)
! Convert the CSV interval-start timestamp to model-calendar minutes.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: TEXT
INTEGER(KIND=JPIB),INTENT(OUT) :: VALUE
INTEGER(KIND=JPIM) :: YEAR,MONTH,DAY,HOUR,MINUTE,DATE
INTEGER :: IOS
CHARACTER(LEN=256) :: MESSAGE

!================================================
IF (LEN_TRIM(TEXT)/=16 .OR. TEXT(5:5)/='-' .OR. TEXT(8:8)/='-' .OR. TEXT(11:11)/='T' .OR. TEXT(14:14)/=':') &
  CALL UPSINF_UTIL_ERROR('CSV time must use YYYY-MM-DDTHH:MM: '//TRIM(TEXT))
READ(TEXT(1:4),'(I4)',IOSTAT=IOS) YEAR
IF (IOS/=0) CALL UPSINF_UTIL_ERROR('invalid CSV year')
READ(TEXT(6:7),'(I2)',IOSTAT=IOS) MONTH
IF (IOS/=0) CALL UPSINF_UTIL_ERROR('invalid CSV month')
READ(TEXT(9:10),'(I2)',IOSTAT=IOS) DAY
IF (IOS/=0) CALL UPSINF_UTIL_ERROR('invalid CSV day')
READ(TEXT(12:13),'(I2)',IOSTAT=IOS) HOUR
IF (IOS/=0) CALL UPSINF_UTIL_ERROR('invalid CSV hour')
READ(TEXT(15:16),'(I2)',IOSTAT=IOS) MINUTE
IF (IOS/=0) CALL UPSINF_UTIL_ERROR('invalid CSV minute')
DATE=YEAR*10000+MONTH*100+DAY
CALL cf_datetime_to_minutes(UPSINF_UTIL_CALENDAR(),DATE,HOUR,MINUTE,VALUE,IOS,MESSAGE)
IF (IOS/=0) CALL UPSINF_UTIL_ERROR('invalid CSV time '//TRIM(TEXT)//': '//TRIM(MESSAGE))
END SUBROUTINE UPSINF_UTIL_PARSE_TIME

FUNCTION UPSINF_UTIL_CALENDAR() RESULT(CALENDAR)
! Return the calendar name corresponding to the active model calendar.
IMPLICIT NONE
CHARACTER(LEN=16) :: CALENDAR

!================================================
IF (LLEAPYR) THEN
  CALENDAR='gregorian'
ELSE
  CALENDAR='365_day'
ENDIF
END FUNCTION UPSINF_UTIL_CALENDAR

FUNCTION UPSINF_UTIL_POINT_PATH() RESULT(PATH)
! Resolve the point metadata filename relative to CINFDIR when needed.
IMPLICIT NONE
CHARACTER(LEN=512) :: PATH

!================================================
IF (INDEX(TRIM(CINFPOINT),'/')==1) THEN
  PATH=TRIM(CINFPOINT)
ELSE
  PATH=UPSINF_UTIL_JOIN_PATH(TRIM(CINFDIR),TRIM(CINFPOINT))
ENDIF
END FUNCTION UPSINF_UTIL_POINT_PATH

FUNCTION UPSINF_UTIL_JOIN_PATH(DIR,NAME) RESULT(PATH)
! Join a directory and filename without adding a duplicate separator.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: DIR,NAME
CHARACTER(LEN=512) :: PATH
INTEGER :: N

!================================================
N=LEN_TRIM(DIR)
IF (N==0) THEN
  PATH=TRIM(NAME)
ELSEIF (DIR(N:N)=='/') THEN
  PATH=TRIM(DIR)//TRIM(NAME)
ELSE
  PATH=TRIM(DIR)//'/'//TRIM(NAME)
ENDIF
END FUNCTION UPSINF_UTIL_JOIN_PATH

FUNCTION UPSINF_UTIL_UPPER(TEXT) RESULT(OUTPUT)
! Normalize case-insensitive namelist string settings.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: TEXT
CHARACTER(LEN=LEN(TEXT)) :: OUTPUT
INTEGER :: I,CODE

!================================================
OUTPUT=TEXT
DO I=1,LEN(TEXT)
  CODE=IACHAR(OUTPUT(I:I))
  IF (CODE>=IACHAR('a') .AND. CODE<=IACHAR('z')) OUTPUT(I:I)=ACHAR(CODE-32)
ENDDO
END FUNCTION UPSINF_UTIL_UPPER

FUNCTION UPSINF_UTIL_LOWER(TEXT) RESULT(OUTPUT)
! Normalize case-insensitive NetCDF unit metadata.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: TEXT
CHARACTER(LEN=LEN(TEXT)) :: OUTPUT
INTEGER :: I,CODE

!================================================
OUTPUT=ADJUSTL(TEXT)
DO I=1,LEN(TEXT)
  CODE=IACHAR(OUTPUT(I:I))
  IF (CODE>=IACHAR('A') .AND. CODE<=IACHAR('Z')) OUTPUT(I:I)=ACHAR(CODE+32)
ENDDO
END FUNCTION UPSINF_UTIL_LOWER

LOGICAL FUNCTION UPSINF_UTIL_IS_M3S(TEXT)
! Accept common textual spellings that all denote cubic metres per second.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: TEXT
CHARACTER(LEN=64) :: UNITS

!================================================
UNITS=TRIM(UPSINF_UTIL_LOWER(TEXT))
SELECT CASE(TRIM(UNITS))
CASE('m3/s','m^3/s','m3 s-1','m^3 s^-1')
  UPSINF_UTIL_IS_M3S=.TRUE.
CASE DEFAULT
  UPSINF_UTIL_IS_M3S=.FALSE.
END SELECT
END FUNCTION UPSINF_UTIL_IS_M3S

FUNCTION UPSINF_UTIL_INT(VALUE) RESULT(TEXT)
! Format a numeric inflow point identifier for diagnostics.
IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: VALUE
CHARACTER(LEN=32) :: TEXT

!================================================
WRITE(TEXT,'(I0)') VALUE
END FUNCTION UPSINF_UTIL_INT

SUBROUTINE UPSINF_UTIL_NCERROR(STATUS,ACTION)
! Report an operation-specific NetCDF error through the inflow error handler.
#ifdef UseCDF_CMF
USE NETCDF
#endif
IMPLICIT NONE
INTEGER,INTENT(IN) :: STATUS
CHARACTER(LEN=*),INTENT(IN) :: ACTION

!================================================
#ifdef UseCDF_CMF
CALL UPSINF_UTIL_ERROR(TRIM(ACTION)//': '//TRIM(NF90_STRERROR(STATUS)))
#else
CALL UPSINF_UTIL_ERROR(ACTION)
#endif
END SUBROUTINE UPSINF_UTIL_NCERROR

SUBROUTINE UPSINF_UTIL_ERROR(MESSAGE)
! Emit one fatal diagnostic and stop the model for an invalid inflow contract.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: MESSAGE

!================================================
WRITE(LOGNAM,*) 'ERROR [CMF::UPSINF]: ',TRIM(MESSAGE)
STOP 9
END SUBROUTINE UPSINF_UTIL_ERROR

END MODULE CMF_CTRL_UPSINF_MOD
