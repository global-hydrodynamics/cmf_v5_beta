# MPI Module Refactoring — Open Questions for Maintainer Review

These questions remain open after the Phase 1 source survey. No implementation decision below is implied by this list.

| Topic | Question / evidence | Suggested disposition | Blocks |
|---|---|---|---|
| Project authority | The current checkout is `feature/package-builder`, but `origin/main:docs/dev_status.md` does not register this refactor as a persistent project. | Approve a project record, owner/scope, and designated persistent branch before implementation. This survey is only a bounded documentation task on the current branch. | Any code implementation or publication |
| Local vector extent | `CALC_REGION` sets `NSEQMAX` from initially assigned cells; `CALC_1D_SEQ` allocates sequence arrays to that size and later computes `NSEQALL` after downstream extension and river-mouth append. The extension does not test `I2REGION`; the source does not show a resize. | Clarify whether supported Maps guarantee `NSEQALL <= NSEQMAX`; if not, decide whether the current allocation/vector contract needs a separately approved correction before using either value as a gather count. Do not silently fix this within an MPI refactor. | Phase 3 and possibly existing behavior investigation |
| Duplicate map coordinates | The local sequence can extend downstream without an `I2REGION` test. Existing Map reconstruction fills with `RMIS`/`DMIS`, then `MPI_MIN` merges all rank maps. Actual cross-rank duplicate incidence was not measured. | Preserve the current sentinel-plus-MIN rule in the first implementation unless source/data evidence and maintainer approval establish a different ownership contract. | Phase 3 correctness |
| IFS/MPL backend | Only the `MPL_ALLREDUCE` interface and communicator/rank queries appear in this repository. MPL Gather/Gatherv availability, rank numbering, and coupled call lifecycle cannot be verified here. | Allow standalone gather optimization with the IFS allreduce path retained as a compatibility backend until supported IFS APIs and lifecycle evidence are available. | Changes to IFS communication or shared lifecycle |
| MPI lifecycle | Standalone `MAIN_cmf` calls `CMF_MPI_INIT` and `CMF_MPI_END`; `CMF_MPI_END` unconditionally calls `MPI_Finalize`. The IFS caller is not present. | Confirm whether IFS ever calls `CMF_MPI_END` and who owns finalize before changing this routine. | Lifecycle changes |
| Public specific procedures | Existing `CMF_MPI_*` specifics are module-public by default. Repository search identifies internal call sites but cannot exclude external consumers. | Keep compatibility wrappers initially, or have the maintainer explicitly confirm that direct specific-name calls are not supported. | Removing/renaming public procedures |
| Counts and indexing limits | Current dimensions and tested target maximum counts were not established in this survey. MPI `Gatherv` counts/displacements and a flattened `NX*NY` index require representable integer ranges. | Define the first implementation's supported Map/count range; use checked wide arithmetic and either reject unsupported sizes clearly or approve a chunked/large-count design. | Claiming large/high-resolution support |
| Legacy compiler comment | `D2MAP`/`P2MAP` comment that cites a macOS `mpif90` compile issue may be historical; no supported compiler matrix was tested. | Verify against currently supported compilers before deleting or treating it as a live constraint. | Only cleanup of those procedures |

## Decisions already implied by the assigned Phase 1 brief

- The required direction is to provide precision-neutral generic calls outside the MPI module.
- The existing scientific, timestep, region-generation, bifurcation-routing, I/O precision, and Output/Restart contracts must be preserved.
- `MPI_Gatherv` is a candidate, not a locked implementation; alternatives may be proposed if simpler or better supported.
- Full IFS/MPL unification is not required if it would add unsupported or speculative abstractions.
- No code, build, experiment, or performance benchmark was authorized for this Phase 1 survey.

See the [Phase 1 survey](mpi_module_refactoring_survey.md), [proposed specification](mpi_module_refactoring_spec.md), and [implementation plan](mpi_module_refactoring_plan.md).
