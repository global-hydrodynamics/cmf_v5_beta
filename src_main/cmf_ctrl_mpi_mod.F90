MODULE CMF_CTRL_MPI_MOD
!! contains nothing if UseMPI_CMF is not defined
#ifdef UseMPI_CMF
!==========================================================
!* PURPOSE: manage the MPI contracts used by CaMa-Flood.
!
!* River cells are distributed by MPI Region. In contrast, bifurcation Path
!  arrays retain global Path IDs and are replicated on every rank; each rank
!  computes the Path work assigned to its local computational domain.
!
!  This module owns runtime/communicator setup, domain checks, Map and Path
!  collectives, root-only Map restoration for standalone MPI, and adaptive
!  timestep synchronization. IFS/MPL adopts its supplied communicator and
!  uses MPL collectives; standalone MPI initializes its own runtime.
!
!  Standalone MPI ranks are zero-based, while CaMa-Flood Region IDs are
!  one-based (REGIONTHIS=Nid+1). IFS/MPL assigns REGIONTHIS from
!  MPL_MYRANK according to the existing coupling convention.
!
! (C) D.Yamazaki (U-Tokyo)  Oct 2021
!
! Licensed under the Apache License, Version 2.0 (the "License");
!   you may not use this file except in compliance with the License.
!   You may obtain a copy of the License at: http://www.apache.org/licenses/LICENSE-2.0
!
! Unless required by applicable law or agreed to in writing, software distributed under the License is
!  distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
! See the License for the specific language governing permissions and limitations under the License.
!==========================================================
#ifdef IFS_CMF
USE MPL_MODULE
#else
USE MPI
#endif

USE PARKIND1,                ONLY: JPIM, JPRB, JPRM, JPRD
USE YOS_CMF_INPUT,           ONLY: LOGNAM, IMIS, NX, NY
USE YOS_CMF_MAP,             ONLY: REGIONALL, REGIONTHIS, MPI_COMM_CAMA

IMPLICIT NONE
PRIVATE

!*** MPI runtime information
! ierr is the runtime status; Nproc is communicator size; Nid is standalone's 0-based rank.
INTEGER(KIND=JPIM),SAVE :: ierr, Nproc, Nid

!*** Cached standalone gather layout; counts and displacements are held on all ranks.
INTEGER(KIND=JPIM),ALLOCATABLE,SAVE :: GATHER_COUNTS(:),GATHER_DISPLS(:)
INTEGER(KIND=JPIM),SAVE :: GATHER_TOTAL=0
LOGICAL,SAVE :: GATHER_LAYOUT_READY=.FALSE.

!*** Global coordinates and reusable value buffers are allocated on root only.
INTEGER(KIND=JPIM),ALLOCATABLE,SAVE :: GATHER_X(:),GATHER_Y(:)
REAL(KIND=JPRM),ALLOCATABLE,SAVE :: GATHER_R4(:)
REAL(KIND=JPRD),ALLOCATABLE,SAVE :: GATHER_R8(:)

! The Global Vectors above are temporary communication buffers, not model state.
PUBLIC :: CMF_MPI_INIT, CMF_MPI_END, CMF_MPI_ADPSTP
PUBLIC :: CMF_MPI_ALLREDUCE_MAP, CMF_MPI_ALLREDUCE_PTH, CMF_MPI_RESTORE_MAP
PUBLIC :: CMF_MPI_ABORT
PUBLIC :: CMF_MPI_VALIDATE_REGION_MAP, CMF_MPI_VALIDATE_VECTOR

! Generic interfaces select precision-specific implementations of the same contract.
! ALL Map interfaces return a full Map on every rank.
INTERFACE CMF_MPI_ALLREDUCE_MAP
  MODULE PROCEDURE CMF_MPI_AllReduce_R2MAP
  MODULE PROCEDURE CMF_MPI_AllReduce_P2MAP
END INTERFACE CMF_MPI_ALLREDUCE_MAP

! Standalone ROOT interfaces return the full Map only on Region 1.
! IFS/MPL retains its legacy all-rank Map restoration behavior.
INTERFACE CMF_MPI_RESTORE_MAP
  MODULE PROCEDURE CMF_MPI_Restore_R2MAP
  MODULE PROCEDURE CMF_MPI_Restore_P2MAP
END INTERFACE CMF_MPI_RESTORE_MAP

! ALL Path interfaces leave the complete global Path array on every rank.
INTERFACE CMF_MPI_ALLREDUCE_PTH
  MODULE PROCEDURE CMF_MPI_AllReduce_R1PTH
  MODULE PROCEDURE CMF_MPI_AllReduce_P1PTH
END INTERFACE CMF_MPI_ALLREDUCE_PTH

CONTAINS
!*** 1. MPI Runtime Control
! -- CMF_MPI_INIT : initialize standalone MPI or adopt the IFS/MPL communicator
! -- CMF_MPI_END : finalize through the existing MPI lifecycle entry point
! -- CMF_MPI_ABORT : report a fatal error using the active runtime path

!*** 2. MPI Domain Validation
! -- CMF_MPI_VALIDATE_REGION_MAP : validate process count and Region assignments
! -- CMF_MPI_VALIDATE_VECTOR : validate local vector mapping and global coverage

!*** 3. Map Restoration — ROOT
! -- CMF_MPI_Restore_R2MAP : restore a single-precision full Map
! -- CMF_MPI_Restore_P2MAP : restore a double-precision full Map

!*** 4. Map Aggregation — ALL
! -- CMF_MPI_AllReduce_R2MAP : aggregate a single-precision Map on all ranks
! -- CMF_MPI_AllReduce_P2MAP : aggregate a double-precision Map on all ranks

!*** 5. Path Aggregation — ALL
! -- CMF_MPI_AllReduce_R1PTH : aggregate a single-precision Path array on all ranks
! -- CMF_MPI_AllReduce_P1PTH : aggregate a double-precision Path array on all ranks

!*** 6. Adaptive Time Step Synchronization
! -- CMF_MPI_ADPSTP : synchronize the globally allowed adaptive timestep

!*** 7. Private Implementation Utilities
! -- CMF_MPI_PREPARE_GATHER : cache and validate standalone gather coordinates

!####################################################################

!*** 1. MPI Runtime Control
#ifdef IFS_CMF
SUBROUTINE CMF_MPI_INIT(ICOMM_CMF)
! Initialize the standalone MPI runtime or adopt the IFS/MPL communicator.
IMPLICIT NONE

INTEGER(KIND=JPIM),OPTIONAL,INTENT(IN)  :: ICOMM_CMF
#else
SUBROUTINE CMF_MPI_INIT
! Initialize the standalone MPI runtime or adopt the IFS/MPL communicator.
IMPLICIT NONE
INTEGER(KIND=JPIM) :: PROVIDED, ABORT_ERR
#endif
!*** 1. Set the communicator and model Region count/rank for the active runtime.
!================================================
REGIONTHIS=1

#ifdef IFS_CMF
MPI_COMM_CAMA=ICOMM_CMF
REGIONALL=MPL_NPROC(MPI_COMM_CAMA)
Nproc=REGIONALL
REGIONTHIS=MPL_MYRANK(MPI_COMM_CAMA)

#else
CALL MPI_Init_thread(MPI_THREAD_FUNNELED,PROVIDED,ierr)
IF (ierr/=MPI_SUCCESS) THEN
  WRITE(*,*) 'ERROR [CMF_MPI_INIT]: MPI_Init_thread failed.'
  STOP 9
ENDIF
IF (PROVIDED<MPI_THREAD_FUNNELED) THEN
  WRITE(*,*) 'ERROR [CMF_MPI_INIT]: MPI_THREAD_FUNNELED is unavailable.'
  CALL MPI_Abort(MPI_COMM_WORLD,1,ABORT_ERR)
  STOP 9
ENDIF

MPI_COMM_CAMA=MPI_COMM_WORLD

CALL MPI_Comm_size(MPI_COMM_CAMA, Nproc, ierr)
CALL MPI_Comm_rank(MPI_COMM_CAMA, Nid, ierr)

REGIONALL =Nproc
REGIONTHIS=Nid+1
#endif

END SUBROUTINE CMF_MPI_INIT

SUBROUTINE CMF_MPI_END
! Finalize through the established MPI lifecycle entry point.
IMPLICIT NONE
INTEGER(KIND=JPIM)              :: ierr
!================================================
CALL MPI_Finalize(ierr)
END SUBROUTINE CMF_MPI_END

SUBROUTINE CMF_MPI_ABORT(MESSAGE)
! Report a fatal MPI-related error using the active runtime's termination path.
IMPLICIT NONE
CHARACTER(LEN=*),INTENT(IN) :: MESSAGE
#ifndef IFS_CMF
LOGICAL :: INITIALIZED, FINALIZED
INTEGER(KIND=JPIM) :: ABORT_ERR, CHECK_ERR
#endif
!================================================
!*** 1. Record the caller's error before selecting the runtime-specific stop path.
WRITE(LOGNAM,*) TRIM(MESSAGE)
#ifdef IFS_CMF
! The external coupling layer owns its communicator and termination protocol.
STOP 9
#else
CALL MPI_Initialized(INITIALIZED,CHECK_ERR)
IF (INITIALIZED) THEN
  CALL MPI_Finalized(FINALIZED,CHECK_ERR)
  IF (.NOT.FINALIZED) CALL MPI_Abort(MPI_COMM_CAMA,9,ABORT_ERR)
ENDIF
STOP 9
#endif
END SUBROUTINE CMF_MPI_ABORT

!*** 2. MPI Domain Validation
SUBROUTINE CMF_MPI_VALIDATE_REGION_MAP(REGION_MAP,NEXTX,REGION_COUNT,REGION_ID)
! Check that the process layout and every active cell have a valid Region.
USE YOS_CMF_INPUT, ONLY: IMIS

IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: REGION_MAP(:,:),NEXTX(:,:)
INTEGER(KIND=JPIM),INTENT(IN) :: REGION_COUNT,REGION_ID
INTEGER(KIND=JPIM),ALLOCATABLE :: REGION_CELLS(:)
INTEGER(KIND=JPIM) :: EXPECTED_COUNT,LOCAL_BAD,GLOBAL_BAD,IX,IY,IREGION
#ifdef IFS_CMF
REAL(KIND=JPRD) :: BAD_VALUE
#endif
#ifndef IFS_CMF
INTEGER(KIND=JPIM) :: ABORT_ERR
#endif
!*** 1. Check process/Region count and the local Region ID, then share failure before stopping.
!================================================
#ifdef IFS_CMF
EXPECTED_COUNT=MPL_NPROC(MPI_COMM_CAMA)
#else
EXPECTED_COUNT=Nproc
#endif
LOCAL_BAD=0
IF (REGION_COUNT/=EXPECTED_COUNT) LOCAL_BAD=1
IF (REGION_ID<1 .OR. REGION_ID>EXPECTED_COUNT) LOCAL_BAD=1

!*** 2. Share process/Region mismatch before every rank continues to Map checks.
#ifdef IFS_CMF
BAD_VALUE=REAL(LOCAL_BAD,KIND=JPRD)
CALL MPL_ALLREDUCE(BAD_VALUE,CDOPER='MAX',KCOMM=MPI_COMM_CAMA,KERROR=ierr)
GLOBAL_BAD=NINT(BAD_VALUE,KIND=JPIM)
#else
CALL MPI_Allreduce(LOCAL_BAD,GLOBAL_BAD,1,MPI_INTEGER,MPI_MAX,MPI_COMM_CAMA,ierr)
#endif
IF (GLOBAL_BAD/=0) THEN
  IF (REGION_ID==1) WRITE(LOGNAM,*) 'ERROR [CMF_MPI_VALIDATE_REGION_MAP]: MPI process count does not match Map regions.'
#ifdef IFS_CMF
  STOP 9
#else
  CALL MPI_Abort(MPI_COMM_CAMA,1,ABORT_ERR)
  STOP 9
#endif
ENDIF

!*** 3. Count active NEXTX cells by Region; reject invalid IDs and empty Regions.
ALLOCATE(REGION_CELLS(EXPECTED_COUNT))
REGION_CELLS=0
DO IY=1,SIZE(NEXTX,2)
  DO IX=1,SIZE(NEXTX,1)
    IF (NEXTX(IX,IY)==IMIS) CYCLE
    IREGION=REGION_MAP(IX,IY)
    IF (IREGION<1 .OR. IREGION>EXPECTED_COUNT) THEN
      LOCAL_BAD=1
    ELSE
      REGION_CELLS(IREGION)=REGION_CELLS(IREGION)+1
    ENDIF
  END DO
END DO
IF (ANY(REGION_CELLS==0)) LOCAL_BAD=1

!*** 4. Share Map validation results before any rank stops or continues.
#ifdef IFS_CMF
BAD_VALUE=REAL(LOCAL_BAD,KIND=JPRD)
CALL MPL_ALLREDUCE(BAD_VALUE,CDOPER='MAX',KCOMM=MPI_COMM_CAMA,KERROR=ierr)
GLOBAL_BAD=NINT(BAD_VALUE,KIND=JPIM)
#else
CALL MPI_Allreduce(LOCAL_BAD,GLOBAL_BAD,1,MPI_INTEGER,MPI_MAX,MPI_COMM_CAMA,ierr)
#endif
IF (GLOBAL_BAD/=0) THEN
  IF (REGION_ID==1) WRITE(LOGNAM,*) 'ERROR [CMF_MPI_VALIDATE_REGION_MAP]: invalid or empty MPI region in Map.'
#ifdef IFS_CMF
  STOP 9
#else
  CALL MPI_Abort(MPI_COMM_CAMA,1,ABORT_ERR)
  STOP 9
#endif
ENDIF
DEALLOCATE(REGION_CELLS)
END SUBROUTINE CMF_MPI_VALIDATE_REGION_MAP

SUBROUTINE CMF_MPI_VALIDATE_VECTOR(SEQX,SEQY,REGION_MAP,VECTOR_MAP,NSEQ_RIV,NSEQ_ALL,NSEQ_MAX)
! Check local vector extents, coordinates, ownership, and global coverage.
IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: SEQX(:),SEQY(:),REGION_MAP(:,:),VECTOR_MAP(:,:)
INTEGER(KIND=JPIM),INTENT(IN) :: NSEQ_RIV,NSEQ_ALL,NSEQ_MAX
INTEGER(KIND=JPIM) :: LOCAL_BAD,GLOBAL_BAD,ISEQ,IX,IY,GLOBAL_COUNT
#ifdef IFS_CMF
REAL(KIND=JPRD) :: BAD_VALUE
#endif
#ifndef IFS_CMF
INTEGER(KIND=JPIM) :: ABORT_ERR
#endif
!*** 1. Check vector count relationships, capacity, and coordinate ownership.
! NSEQ_RIV counts downstream-connected river cells; NSEQ_ALL includes registered
! river and mouth cells; NSEQ_MAX is allocated capacity. Current maps require
! NSEQ_RIV<=NSEQ_ALL and NSEQ_ALL==NSEQ_MAX.
!================================================
LOCAL_BAD=0
IF (NSEQ_RIV<0 .OR. NSEQ_RIV>NSEQ_ALL) LOCAL_BAD=1
IF (NSEQ_ALL/=NSEQ_MAX) LOCAL_BAD=1
IF (SIZE(SEQX)<NSEQ_ALL .OR. SIZE(SEQY)<NSEQ_ALL) LOCAL_BAD=1
IF (LOCAL_BAD==0) THEN
  DO ISEQ=1,NSEQ_ALL
    IX=SEQX(ISEQ)
    IY=SEQY(ISEQ)
    IF (IX<1 .OR. IX>SIZE(REGION_MAP,1) .OR. IY<1 .OR. IY>SIZE(REGION_MAP,2)) THEN
      LOCAL_BAD=1
      EXIT
    ENDIF
    IF (REGION_MAP(IX,IY)/=REGIONTHIS) THEN
      LOCAL_BAD=1
      EXIT
    ENDIF
    IF (VECTOR_MAP(IX,IY)/=ISEQ) THEN
      LOCAL_BAD=1
      EXIT
    ENDIF
  END DO
ENDIF

!*** 2. Share local validation failures and total registered-cell counts.
#ifdef IFS_CMF
BAD_VALUE=REAL(LOCAL_BAD,KIND=JPRD)
CALL MPL_ALLREDUCE(BAD_VALUE,CDOPER='MAX',KCOMM=MPI_COMM_CAMA,KERROR=ierr)
GLOBAL_BAD=NINT(BAD_VALUE,KIND=JPIM)
BAD_VALUE=REAL(NSEQ_ALL,KIND=JPRD)
CALL MPL_ALLREDUCE(BAD_VALUE,CDOPER='SUM',KCOMM=MPI_COMM_CAMA,KERROR=ierr)
GLOBAL_COUNT=NINT(BAD_VALUE,KIND=JPIM)
#else
CALL MPI_Allreduce(LOCAL_BAD,GLOBAL_BAD,1,MPI_INTEGER,MPI_MAX,MPI_COMM_CAMA,ierr)
CALL MPI_Allreduce(NSEQ_ALL,GLOBAL_COUNT,1,MPI_INTEGER,MPI_SUM,MPI_COMM_CAMA,ierr)
#endif
!*** 3. Check global coverage and stop consistently if any rank's vector is invalid.
! The collective total must cover every cell with a positive Region assignment.
IF (GLOBAL_COUNT/=COUNT(REGION_MAP>0)) GLOBAL_BAD=1
IF (GLOBAL_BAD/=0) THEN
  IF (REGIONTHIS==1) WRITE(LOGNAM,*) 'ERROR [CMF_MPI_VALIDATE_VECTOR]: invalid local vector extent or region coordinate.'
#ifdef IFS_CMF
  STOP 9
#else
  CALL MPI_Abort(MPI_COMM_CAMA,1,ABORT_ERR)
  STOP 9
#endif
ENDIF
END SUBROUTINE CMF_MPI_VALIDATE_VECTOR

!*** 3. Map Restoration — ROOT
SUBROUTINE CMF_MPI_Restore_R2MAP(VEC,MAP,MISSING_VALUE)
! Restore a single-precision distributed vector to a full Map.
USE YOS_CMF_INPUT, ONLY: NX,NY,RMIS
USE YOS_CMF_MAP, ONLY: I1SEQX,I1SEQY,NSEQALL

IMPLICIT NONE
REAL(KIND=JPRM),INTENT(IN) :: VEC(:)
REAL(KIND=JPRM),ALLOCATABLE,INTENT(OUT) :: MAP(:,:)
REAL(KIND=JPRM),OPTIONAL,INTENT(IN) :: MISSING_VALUE
! Dummy receive storage used only by non-root ranks in standalone MPI Gatherv.
REAL(KIND=JPRM) :: DUMMY(1)
REAL(KIND=JPRM) :: FILL_VALUE
INTEGER(KIND=JPIM) :: I
!================================================
FILL_VALUE=RMIS
IF (PRESENT(MISSING_VALUE)) FILL_VALUE=MISSING_VALUE
!*** 1. IFS/MPL rebuilds the Local Map on every rank, then all-reduces the full Map.
#ifdef IFS_CMF
ALLOCATE(MAP(NX,NY)); MAP=FILL_VALUE
!$OMP PARALLEL DO
DO I=1,NSEQALL
  MAP(I1SEQX(I),I1SEQY(I))=VEC(I)
ENDDO
!$OMP END PARALLEL DO
CALL MPL_ALLREDUCE(MAP,CDOPER='MIN',KCOMM=MPI_COMM_CAMA,KERROR=ierr)
!*** 1. Prepare the reusable coordinate/count layout; every rank enters the gather.
#else
CALL CMF_MPI_PREPARE_GATHER(I1SEQX,I1SEQY,NSEQALL)
!*** 2. Allocate or reuse the root buffer for active NSEQALL values.
! NSEQMAX is capacity, not the number of values in this communication.
IF (REGIONTHIS==1) THEN
  IF (.NOT.ALLOCATED(GATHER_R4)) ALLOCATE(GATHER_R4(GATHER_TOTAL))
!*** 3. Gather values for the uniquely owned registered river and mouth cells.
  CALL MPI_Gatherv(VEC(1:NSEQALL),NSEQALL,MPI_REAL4,GATHER_R4,GATHER_COUNTS,GATHER_DISPLS, &
                   MPI_REAL4,0,MPI_COMM_CAMA,ierr)
!*** 4. Initialize the root Map with missing values, then restore each cell directly.
  ALLOCATE(MAP(NX,NY)); MAP=FILL_VALUE
  DO I=1,GATHER_TOTAL
    MAP(GATHER_X(I),GATHER_Y(I))=GATHER_R4(I)
  END DO
ELSE
  CALL MPI_Gatherv(VEC(1:NSEQALL),NSEQALL,MPI_REAL4,DUMMY,GATHER_COUNTS,GATHER_DISPLS, &
                   MPI_REAL4,0,MPI_COMM_CAMA,ierr)
ENDIF
#endif
END SUBROUTINE CMF_MPI_Restore_R2MAP

SUBROUTINE CMF_MPI_Restore_P2MAP(VEC,MAP,MISSING_VALUE)
! Restore a double-precision distributed vector to a full Map.
USE YOS_CMF_INPUT, ONLY: NX,NY,DMIS
USE YOS_CMF_MAP, ONLY: I1SEQX,I1SEQY,NSEQALL

IMPLICIT NONE
REAL(KIND=JPRD),INTENT(IN) :: VEC(:)
REAL(KIND=JPRD),ALLOCATABLE,INTENT(OUT) :: MAP(:,:)
REAL(KIND=JPRD),OPTIONAL,INTENT(IN) :: MISSING_VALUE
! Dummy receive storage used only by non-root ranks in standalone MPI Gatherv.
REAL(KIND=JPRD) :: DUMMY(1)
REAL(KIND=JPRD) :: FILL_VALUE
INTEGER(KIND=JPIM) :: I
!================================================
FILL_VALUE=DMIS
IF (PRESENT(MISSING_VALUE)) FILL_VALUE=MISSING_VALUE
!*** 1. IFS/MPL rebuilds the Local Map on every rank, then all-reduces the full Map.
#ifdef IFS_CMF
ALLOCATE(MAP(NX,NY)); MAP=FILL_VALUE
!$OMP PARALLEL DO
DO I=1,NSEQALL
  MAP(I1SEQX(I),I1SEQY(I))=VEC(I)
ENDDO
!$OMP END PARALLEL DO
CALL MPL_ALLREDUCE(MAP,CDOPER='MIN',KCOMM=MPI_COMM_CAMA,KERROR=ierr)
#else
!*** 1. Prepare the reusable coordinate/count layout; every rank enters the gather.
CALL CMF_MPI_PREPARE_GATHER(I1SEQX,I1SEQY,NSEQALL)
!*** 2. Allocate or reuse the root buffer for active NSEQALL values.
! NSEQMAX is capacity, not the number of values in this communication.
IF (REGIONTHIS==1) THEN
  IF (.NOT.ALLOCATED(GATHER_R8)) ALLOCATE(GATHER_R8(GATHER_TOTAL))
!*** 3. Gather values for the uniquely owned registered river and mouth cells.
  CALL MPI_Gatherv(VEC(1:NSEQALL),NSEQALL,MPI_REAL8,GATHER_R8,GATHER_COUNTS,GATHER_DISPLS, &
                   MPI_REAL8,0,MPI_COMM_CAMA,ierr)
!*** 4. Initialize the root Map with missing values, then restore each cell directly.
  ALLOCATE(MAP(NX,NY)); MAP=FILL_VALUE
  DO I=1,GATHER_TOTAL
    MAP(GATHER_X(I),GATHER_Y(I))=GATHER_R8(I)
  END DO
ELSE
  CALL MPI_Gatherv(VEC(1:NSEQALL),NSEQALL,MPI_REAL8,DUMMY,GATHER_COUNTS,GATHER_DISPLS, &
                   MPI_REAL8,0,MPI_COMM_CAMA,ierr)
ENDIF
#endif
END SUBROUTINE CMF_MPI_Restore_P2MAP

!*** 4. Map Aggregation — ALL
SUBROUTINE CMF_MPI_AllReduce_R2MAP(R2MAP)
! Combine the owned single-precision Map values and return the full Map on all ranks.
USE YOS_CMF_INPUT,           ONLY: NX,NY

IMPLICIT NONE
!* input/output
REAL(KIND=JPRM),INTENT(INOUT)   :: R2MAP(NX,NY)
!================================================
! The owner contributes each valid cell; other ranks hold its missing sentinel.
! MIN selects the owner's value because the sentinel exceeds valid Map values;
! it is a transport mechanism, not a physical minimum.
#ifdef IFS_CMF
CALL MPL_ALLREDUCE(R2MAP,CDOPER='MIN',KCOMM=MPI_COMM_CAMA,KERROR=ierr)
#else
CALL MPI_Allreduce(MPI_IN_PLACE,R2MAP,NX*NY,MPI_REAL4,MPI_MIN,MPI_COMM_CAMA,ierr)
#endif

END SUBROUTINE CMF_MPI_AllReduce_R2MAP

SUBROUTINE CMF_MPI_AllReduce_P2MAP(P2MAP)
! Combine the owned double-precision Map values and return the full Map on all ranks.
USE YOS_CMF_INPUT,           ONLY: NX,NY

IMPLICIT NONE
!* input/output
REAL(KIND=JPRD),INTENT(INOUT)   :: P2MAP(NX,NY)
! Each valid cell has one owner; MPI_MIN with the larger missing sentinel extracts it.
! This is a transport operation, not a physical minimum.
!================================================
#ifdef IFS_CMF
CALL MPL_ALLREDUCE(P2MAP,CDOPER='MIN',KCOMM=MPI_COMM_CAMA,KERROR=ierr)
#else
CALL MPI_Allreduce(MPI_IN_PLACE,P2MAP,NX*NY,MPI_REAL8,MPI_MIN,MPI_COMM_CAMA,ierr)
#endif
END SUBROUTINE CMF_MPI_AllReduce_P2MAP

!*** 5. Path Aggregation — ALL
SUBROUTINE CMF_MPI_AllReduce_R1PTH(R1PTH,MASK_INVALID)
! Combine rank-local contributions to the replicated single-precision Path array.
USE YOS_CMF_INPUT,           ONLY: DMIS
USE YOS_CMF_MAP,             ONLY: NPTHOUT, NPTHLEV, PTH_UPST, PTH_DOWN

IMPLICIT NONE
REAL(KIND=JPRM),INTENT(INOUT) :: R1PTH(NPTHOUT,NPTHLEV)
LOGICAL,OPTIONAL,INTENT(IN)   :: MASK_INVALID
INTEGER(KIND=JPIM)            :: IPTH
! The global Path IDs/layers are replicated; ranks contribute local Path work.
! MIN combines the existing distributed Path values, not a physical minimum.
!================================================
! Keep the caller's invalid-endpoint policy explicit; output and restart formats differ.
IF (PRESENT(MASK_INVALID)) THEN
  IF (MASK_INVALID) THEN
    DO IPTH=1,NPTHOUT
      IF (PTH_UPST(IPTH)<=0 .OR. PTH_DOWN(IPTH)<=0) R1PTH(IPTH,:)=REAL(DMIS,KIND=JPRM)
    END DO
  ENDIF
ENDIF
#ifdef IFS_CMF
CALL MPL_ALLREDUCE(R1PTH,CDOPER='MIN',KCOMM=MPI_COMM_CAMA,KERROR=ierr)
#else
CALL MPI_Allreduce(MPI_IN_PLACE,R1PTH,NPTHOUT*NPTHLEV,MPI_REAL4,MPI_MIN,MPI_COMM_CAMA,ierr)
#endif
END SUBROUTINE CMF_MPI_AllReduce_R1PTH

SUBROUTINE CMF_MPI_AllReduce_P1PTH(P1PTH,MASK_INVALID)
! Combine rank-local contributions to the replicated double-precision Path array.
USE YOS_CMF_INPUT,           ONLY: DMIS
USE YOS_CMF_MAP,             ONLY: NPTHOUT, NPTHLEV, PTH_UPST, PTH_DOWN

IMPLICIT NONE
REAL(KIND=JPRD),INTENT(INOUT) :: P1PTH(NPTHOUT,NPTHLEV)
LOGICAL,OPTIONAL,INTENT(IN)   :: MASK_INVALID
INTEGER(KIND=JPIM)            :: IPTH
! Global Path IDs and layers remain replicated; ranks contribute their local Path work.
! MIN combines the established distributed values, not a physical minimum.
! MASK_INVALID preserves the caller's Output/Restart policy for invalid endpoints.
!================================================
IF (PRESENT(MASK_INVALID)) THEN
  IF (MASK_INVALID) THEN
    DO IPTH=1,NPTHOUT
      IF (PTH_UPST(IPTH)<=0 .OR. PTH_DOWN(IPTH)<=0) P1PTH(IPTH,:)=DMIS
    END DO
  ENDIF
ENDIF
#ifdef IFS_CMF
CALL MPL_ALLREDUCE(P1PTH,CDOPER='MIN',KCOMM=MPI_COMM_CAMA,KERROR=ierr)
#else
CALL MPI_Allreduce(MPI_IN_PLACE,P1PTH,NPTHOUT*NPTHLEV,MPI_REAL8,MPI_MIN,MPI_COMM_CAMA,ierr)
#endif
END SUBROUTINE CMF_MPI_AllReduce_P1PTH

!*** 6. Adaptive Time Step Synchronization
SUBROUTINE CMF_MPI_ADPSTP(DT_MIN)
! Synchronize the locally allowed adaptive timestep across all ranks.
USE YOS_CMF_INPUT,           ONLY: LOGNAM

IMPLICIT NONE
!* input/output
REAL(KIND=JPRB),INTENT(INOUT)   :: DT_MIN
!* local variable
REAL(KIND=JPRD)                 :: DT_LOC, DT_OUT
!================================================
! MPI_MIN selects the strictest local timestep so all ranks advance together.
DT_LOC=DT_MIN

#ifdef IFS_CMF
DT_OUT=DT_LOC
CALL MPL_ALLREDUCE(DT_OUT,CDOPER='MIN',KCOMM=MPI_COMM_CAMA,KERROR=ierr)
#else
CALL MPI_AllReduce(DT_LOC, DT_OUT, 1, MPI_DOUBLE_PRECISION, MPI_MIN, MPI_COMM_CAMA,ierr)
#endif
DT_MIN=REAL(DT_OUT,KIND=JPRB)
WRITE(LOGNAM,'(A,2F10.2)') "ADPSTP (MPI_AllReduce): DT_LOC->DTMIN", DT_LOC, DT_MIN

END SUBROUTINE CMF_MPI_ADPSTP

!*** 7. Private Implementation Utilities
#ifndef IFS_CMF
SUBROUTINE CMF_MPI_PREPARE_GATHER(SEQX,SEQY,NLOCAL)
! Cache and validate the standalone MPI layout used to restore full Maps on root.
USE YOS_CMF_INPUT, ONLY: NX,NY,LOGNAM

IMPLICIT NONE
INTEGER(KIND=JPIM),INTENT(IN) :: SEQX(:),SEQY(:),NLOCAL
INTEGER(KIND=JPIM) :: I,LOCAL_BAD,GLOBAL_BAD,ABORT_ERR
LOGICAL,ALLOCATABLE :: SEEN(:,:)
INTEGER(KIND=JPIM) :: DUMMY(1)
! Root gathers into GATHER_X/Y; non-root ranks pass this unused receive buffer.
! Cell coordinates do not change during a run, so cache the layout and send field
! values only during subsequent restorations.
!================================================
!*** 1. Reuse the cached layout after its first successful initialization.
IF (GATHER_LAYOUT_READY) RETURN

!*** 2. Collect each rank's active-vector count; all ranks keep counts and displacements.
ALLOCATE(GATHER_COUNTS(Nproc),GATHER_DISPLS(Nproc))
CALL MPI_Allgather(NLOCAL,1,MPI_INTEGER,GATHER_COUNTS,1,MPI_INTEGER,MPI_COMM_CAMA,ierr)
!*** 3. Build displacements and detect integer overflow before any variable-count gather.
LOCAL_BAD=0
GATHER_TOTAL=0
DO I=1,Nproc
  IF (GATHER_COUNTS(I)<0 .OR. GATHER_COUNTS(I)>HUGE(GATHER_TOTAL)-GATHER_TOTAL) THEN
    LOCAL_BAD=1
    EXIT
  ENDIF
  GATHER_DISPLS(I)=GATHER_TOTAL
  GATHER_TOTAL=GATHER_TOTAL+GATHER_COUNTS(I)
END DO
CALL MPI_Allreduce(LOCAL_BAD,GLOBAL_BAD,1,MPI_INTEGER,MPI_MAX,MPI_COMM_CAMA,ierr)
IF (GLOBAL_BAD/=0) THEN
  IF (REGIONTHIS==1) WRITE(LOGNAM,*) 'ERROR [CMF_MPI_PREPARE_GATHER]: invalid or overflowing gather counts.'
  CALL MPI_Abort(MPI_COMM_CAMA,1,ABORT_ERR)
  STOP 9
ENDIF
!*** 4. Gather the stable global coordinates; only root allocates coordinate arrays.
! Non-root DUMMY is an unused receive buffer required by the collective interface.
IF (REGIONTHIS==1) THEN
  ALLOCATE(GATHER_X(GATHER_TOTAL),GATHER_Y(GATHER_TOTAL))
  CALL MPI_Gatherv(SEQX(1:NLOCAL),NLOCAL,MPI_INTEGER,GATHER_X,GATHER_COUNTS,GATHER_DISPLS, &
                   MPI_INTEGER,0,MPI_COMM_CAMA,ierr)
  CALL MPI_Gatherv(SEQY(1:NLOCAL),NLOCAL,MPI_INTEGER,GATHER_Y,GATHER_COUNTS,GATHER_DISPLS, &
                   MPI_INTEGER,0,MPI_COMM_CAMA,ierr)
ELSE
  CALL MPI_Gatherv(SEQX(1:NLOCAL),NLOCAL,MPI_INTEGER,DUMMY,GATHER_COUNTS,GATHER_DISPLS, &
                   MPI_INTEGER,0,MPI_COMM_CAMA,ierr)
  CALL MPI_Gatherv(SEQY(1:NLOCAL),NLOCAL,MPI_INTEGER,DUMMY,GATHER_COUNTS,GATHER_DISPLS, &
                   MPI_INTEGER,0,MPI_COMM_CAMA,ierr)
ENDIF
!*** 5. On root, validate coordinate bounds and uniqueness before direct Map assignment.
LOCAL_BAD=0
IF (REGIONTHIS==1) THEN
  ALLOCATE(SEEN(NX,NY)); SEEN=.FALSE.
  DO I=1,GATHER_TOTAL
    IF (GATHER_X(I)<1 .OR. GATHER_X(I)>NX .OR. GATHER_Y(I)<1 .OR. GATHER_Y(I)>NY) THEN
      LOCAL_BAD=1; EXIT
    ENDIF
    IF (SEEN(GATHER_X(I),GATHER_Y(I))) THEN
      LOCAL_BAD=1; EXIT
    ENDIF
    SEEN(GATHER_X(I),GATHER_Y(I))=.TRUE.
  END DO
  DEALLOCATE(SEEN)
ENDIF
!*** 6. Share validation status so every rank either completes or aborts together.
CALL MPI_Bcast(LOCAL_BAD,1,MPI_INTEGER,0,MPI_COMM_CAMA,ierr)
IF (LOCAL_BAD/=0) THEN
  IF (REGIONTHIS==1) WRITE(LOGNAM,*) 'ERROR [CMF_MPI_PREPARE_GATHER]: duplicate or out-of-range map coordinate.'
  CALL MPI_Abort(MPI_COMM_CAMA,1,ABORT_ERR)
  STOP 9
ENDIF
GATHER_LAYOUT_READY=.TRUE.
END SUBROUTINE CMF_MPI_PREPARE_GATHER
#endif
#endif
END MODULE CMF_CTRL_MPI_MOD
