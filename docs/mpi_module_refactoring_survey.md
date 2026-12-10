# MPI Module Refactoring — Phase 1 Survey

## Scope and evidence boundary

This survey supports a proposed refactoring of the v5 MPI module. It reviews the current source and directly related interfaces; it does not modify source, build the model, run simulations, or measure performance. Findings below distinguish source-verified behavior from proposals and unresolved contracts.

Checkout at review: `feature/package-builder`, starting commit `0c0495f3` (`Refine ext02 MPI user guide`). The worktree was clean. The current `origin/main:docs/dev_status.md` does not register this MPI-module refactoring as an approved persistent project. These Phase 1 documents are therefore design proposals on the current branch; they do not authorize implementation or publication.

## Current implementation

### MPI module and precision-specific calls

`src_main/cmf_ctrl_mpi_mod.F90` is guarded by `UseMPI_CMF`; its non-MPI build contains an otherwise empty `CMF_CTRL_MPI_MOD`. It currently provides precision- and data-shape-specific procedures for map fields, bifurcation paths, and adaptive timestep synchronization. The standalone branch calls `MPI_Init`, uses `MPI_COMM_WORLD`, stores rank as a one-based `REGIONTHIS=Nid+1`, and unconditionally calls `MPI_Finalize` in `CMF_MPI_END`. The `IFS_CMF` branch receives a communicator, obtains process count and rank through `MPL_MODULE`, and calls `MPL_ALLREDUCE` for reductions. The IFS implementation itself is not present in this repository.

`PARKIND1` establishes `JPRM=real32`, `JPRD=real64`, and `JPRB=real32` with `SinglePrec_CMF`, otherwise `real64` (`src_main/parkind1.F90`). Consequently, wrappers typed as JPRM and JPRB collide in a single-precision build, while JPRB and JPRD collide in the default build. A Fortran generic must expose only distinguishable actual argument signatures; it must not register all three aliases as separate specifics.

The current standalone map reductions initialize a full-size receive map to `RMIS` or `DMIS`, reduce with `MPI_MIN`, then copy the receive map back. `ADPSTP` is different: each rank needs the reduced scalar timestep and it is synchronized every adaptive-step calculation, so it remains an all-rank reduction. Current map and path collectives are used before output/restart writes that are restricted to `REGIONTHIS==1` (`cmf_ctrl_output_mod.F90`, `cmf_ctrl_restart_mod.F90`).

The `D2MAP` and `P2MAP` procedures carry an old comment about a macOS `mpif90` compiler limitation. Whether that limitation still applies to supported configurations is not established here; if those procedures are changed, verify the note rather than silently preserving it as current fact or deleting it as obsolete.

### Map/vector layout and data ownership

`CALC_REGION` derives `REGIONALL` from the maximum region ID in the MPI map and counts each region. In standalone initialization, `REGIONALL` was first set to communicator size; the map-loading routine then overwrites it with the map's maximum ID. The original communicator size is not retained separately for a later explicit consistency check. Region numbers are one-based and standalone rank `Nid` maps to region `Nid+1`.

`NSEQMAX` is set to the number of cells initially assigned to the current region. `CALC_1D_SEQ` allocates `I1SEQX`, `I1SEQY`, and `I1NEXT` to `NSEQMAX`, then creates an upstream-to-downstream sequence and extends it downstream when all locally counted incoming links are processed. This extension does not itself test the downstream cell's `I2REGION`. The resulting `NSEQALL` is set after the river-mouth cells are appended and is a distinct quantity from `NSEQMAX`. Existing vector/map utilities iterate `NSEQMAX`, while model routines also use `NSEQALL`. Static inspection found no subsequent resize of the sequence arrays or assignment that makes `NSEQMAX=NSEQALL`. This is a source-level extent/capacity question, not a verified runtime defect: supported Map behavior must be checked before choosing gather counts or changing allocation.

For map output, `vec2map_*` initializes each rank's whole `(NX,NY)` map to a missing value and assigns local vector values at `I1SEQX/I1SEQY`. The MPI module then applies `MPI_MIN` across the whole map. Thus the old observable merge rule is “start from the current missing sentinel and take the minimum of every rank's value at each coordinate,” including any coordinate that appears on more than one rank. A replacement must not use arbitrary last-writer assignment or assume coordinates are unique without evidence. It must also preserve existing conversion order and output precision.

### Paths and non-map reductions

Path arrays have shape `(NPTHOUT,NPTHLEV)`, not the river-grid vector layout. `R1PTH` is used by output/restart routines and is reduced without the endpoint mask present in `D1PTH` and `P1PTH`; the latter two mask paths with nonpositive `PTH_UPST` or `PTH_DOWN`. Repository call sites found for `P1PTH` and `R1PTH` are in restart/output; no call site for `D1PTH` was found under `src_main/`. The difference may be intentional caller/data-contract behavior or a legacy inconsistency; a refactor must not normalize it by assumption.

Output map data is written by region 1 after the allreduce. NetCDF and Binary output both follow that root-only write behavior. Some vector Binary output paths bypass map reconstruction and write the rank-local vector directly. Such paths should remain outside the new map-gather route unless separately justified.

### OpenMP, initialization, and coupling

The inspected call sites invoke `CMF_MPI_ADPSTP` after OpenMP parallel loops have ended. Output/restart allreduces are in serial control procedures rather than inside the shown OpenMP parallel regions. This supports `MPI_THREAD_FUNNELED` as a standalone candidate, subject to a source-wide focused review during implementation. The repository's `s01-setup_fortran.sh` hybrid smoke-test documentation already identifies `MPI_THREAD_FUNNELED` as its expected test level; current model code itself uses `MPI_Init`, not `MPI_Init_thread`.

`MAIN_cmf.F90` calls `CMF_MPI_INIT` before model initialization and `CMF_MPI_END` at shutdown. The `IFS_CMF` initialization branch accepts an externally supplied communicator, but `CMF_MPI_END` still calls `MPI_Finalize` unconditionally. The repository does not establish whether an IFS caller invokes this routine or owns finalization. Do not change lifecycle or communicator ownership until the coupler contract is confirmed.

### Build and interface impact

`src_main/Makefile` includes `cmf_ctrl_mpi_mod.o` in `CTRL_OBJS` and the `pre-ext-ctrl` prerequisite; `cmf_utils_mod.o` is built earlier in `YOS_OBJS`. Existing callers selectively import concrete names from the MPI module. Changing those imports will touch Output, Restart, Tracer, Forcing, Physics, and the standalone driver. The Makefile has a specific dependency for `cmf_ctrl_forcing_mod.o` on `cmf_ctrl_maps_mod.o`, but the dependency graph for MPI module users should be reviewed for parallel builds if module organization changes.

The `ICI/` code has its own external interface and `ici_put_data` calls; it was not found to call the current MPI reduction procedures. Keep IFS/ICI coupling contracts distinct from the standalone output-gather optimization.

## Assessment of the proposed vector gather

`MPI_Gatherv` is a reasonable first candidate for standalone root-only map products because local vector lengths may differ and only region 1 writes the reconstructed map. A practical design would communicate each rank's actual vector payload plus its map coordinates (or a proven-safe flattened index), then reconstruct the output map on root. Coordinates should be gathered once and reused across fields; a full global receive vector is not needed for every output variable if the receive buffer can be reused.

The key correctness constraint is duplicate-coordinate handling. Root reconstruction must initialize to the same sentinel and apply the same `MIN` merge in the same post-conversion precision as the existing allreduce. Before implementation, define exactly whether the gathered vector extent is `NSEQMAX`, `NSEQALL`, or another explicitly bounded active length; reconcile that choice with the current allocations and utility loop bounds. Do not infer a global unique-cell vector from rank-local arrays.

For memory, the current standalone path holds a full `(NX,NY)` send map and a full `(NX,NY)` receive map on every rank during the collective (plus model arrays); the candidate holds rank-local model vectors everywhere, while root additionally holds rank counts/displacements, gathered coordinate keys, a gathered field buffer, and one output map. The exact peak depends on active vector length, coordinate representation, precision, and retained buffers. No numerical memory estimate or performance gain is claimed here because the target map dimensions and runtime measurements were not part of this read-only survey.

Coordinate keys should initially use two integer coordinates unless `NX*NY` is checked in a sufficiently wide kind before flattening. MPI counts and displacements also have implementation-defined practical integer limits; design must either check supported bounds or implement a justified chunking path before claiming very large/high-resolution map support.

## Phase 1 conclusion

The generic-interface objective is technically sound when overloads are defined by actual kind and rank and precision aliases are accounted for. For standalone Output/Restart, a root-only gather/reconstruction can reduce replicated full-map collectives, but preservation is contingent on explicit vector-extent and duplicate-coordinate contracts. Scalar adaptive timestep synchronization should remain all-rank. Path reduction is a separate contract. IFS/MPL full unification is not evidenced by the repository and should remain optional until its API and lifecycle ownership are confirmed.

No Fortran edit, compilation, simulation, or performance measurement was performed in Phase 1.

See also the proposed [specification and maintainer decisions](mpi_module_refactoring_spec.md) and [implementation plan](mpi_module_refactoring_plan.md).
