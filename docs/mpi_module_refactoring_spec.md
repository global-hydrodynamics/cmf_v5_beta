# CaMa-Flood v5 MPI Module Refactoring — Proposed Specification

**Status:** Proposed after Phase 1 survey; maintainer review required before implementation.

## Objective

Keep MPI datatype, precision aliases, MPI versus non-MPI choices, and collective implementation details inside the MPI-facing module. Simplify calls made by scientific, Output, Restart, and Driver code. For standalone map Output/Restart, investigate replacing replicated whole-map `MPI_Allreduce` with local-vector communication and root-only reconstruction, reducing duplicated full-map buffers and communication while preserving existing products.

This refactor does not change hydrodynamic calculations, timestep choice, region-generation science, bifurcation routing rules, I/O precision, Output/Restart formats, or coupling interfaces.

## Proposed contracts

### Public call interface

- Provide generic operations for real32/real64 map reduction, path reduction, and full-map restoration from a local vector. Separate map and path generics because both may have rank-2 actual arrays but represent different layouts and merge rules.
- Generic specifics are selected by actual argument kind/rank, not by JPRM/JPRB/JPRD names. JPRB aliases JPRM or JPRD at compile time; do not register an ambiguous JPRB-specific overload.
- Keep the existing `JPRB`/`JPRD` conversion order and file precision unchanged.
- Preserve existing concrete procedure names as compatibility wrappers during the initial refactor unless the maintainer confirms they are internal-only. Repository search cannot rule out external consumers.
- Prefer one visible restoration call from Output/Restart. Its name must distinguish communication and full-domain restoration from the existing local `vec2map_*` transformation. Never hide an unexpected collective inside a general-purpose serial utility.
- Consider a matching non-MPI implementation so callers can use one call form in both builds, but avoid introducing a circular dependency or another abstraction layer. `CMF_UTILS_MOD` is built before the MPI control module and is a possible owner only if its dependency direction remains acyclic.

### Standalone full-map restoration

- Keep each rank's model data in its current local vector representation.
- Determine the valid local vector length from the actual data contract; do not assume `NSEQMAX` and `NSEQALL` are interchangeable.
- Gather per-rank counts/displacements and local vector values plus their map coordinates to region 1. Reuse static coordinates across fields when their lifetime and map identity permit it.
- Reconstruct only the root output map. Initialize with the existing `RMIS`/`DMIS` sentinel and merge duplicate coordinates using the existing `MPI_MIN` semantics after the same precision conversions as today.
- Preserve the current root-only map write and retain direct rank-local Binary vector output paths.
- Use a checked coordinate representation and checked MPI counts/displacements. Support for large counts must be explicitly bounded or implemented; do not imply unverified high-resolution scalability.
- Do not retain a Global Vector as model state. Any receive buffer is communication-only and is held only on the output rank, allocated/reused for the required lifetime.

### Reductions that remain distinct

- Adaptive timestep: retain the current all-rank minimum reduction, current precision/conversion order, and synchronization point.
- Bifurcation paths: retain ID/layer shape, sentinel behavior, endpoint validity behavior, and output/restart precision. Confirm why `D1PTH`/`P1PTH` mask invalid endpoints while `R1PTH` does not before changing it. Consider root-only reduction only for call sites that demonstrably need the result on root alone.
- Other map reductions not routed through root-only standalone Output/Restart must retain their current all-rank semantics until each consumer is classified.

### Initialization, thread level, and region consistency

- Standalone may request `MPI_THREAD_FUNNELED` through `MPI_Init_thread` if a focused call-site review confirms no MPI call occurs in an OpenMP parallel region. Check and report the provided thread level; fail collectively/safely if the required level is unavailable.
- Keep communicator ownership explicit. Standalone owns initialization/finalization; IFS/MPL may supply and own a communicator/runtime. Do not call `MPI_Finalize` from a coupled path without confirming the external contract.
- Retain communicator process count separately from the region-map region count. Before rank-local Map setup proceeds, collectively confirm the expected one-rank-to-one-region mapping and that required region IDs exist. Error termination must not leave peers blocked in a collective. Align IFS rank numbering only after confirming MPL semantics.

### Build and source organization

- Preserve the current module location unless a demonstrable dependency or non-MPI interface need requires a small change.
- Declare explicit Makefile module dependencies for consumers of `CMF_CTRL_MPI_MOD` if the chosen build path uses parallel compilation and current dependency rules do not guarantee order.
- Keep communication backend conditionals local. Use existing `MPL_ALLREDUCE` where needed; do not invent MPL Gather/Gatherv APIs. Full IFS Gatherv unification is not a prerequisite for standalone optimization.
- Restrict `PRIVATE`/public cleanup to procedures whose external compatibility has been checked. Remove dead debug code or stale comments only when directly touching that block.

## Compatibility and acceptance contract for later phases

The new standalone map restoration must match the current output and restart behavior for the same Map, MPI region assignment, field values, precision configuration, and missing-value sentinel. The contract covers map coordinates, valid values, missing cells, duplicate-coordinate merge behavior, Path ID/layer values, output precision, restart read/write and restart continuation. Different region maps are not required to yield bit-identical scientific results.

Phase 1 did not test or prove these contracts. Implementation acceptance and test detail are in the proposed [implementation plan](mpi_module_refactoring_plan.md).

Maintainer decisions and unresolved contracts are itemized separately in [open questions and decisions](mpi_module_refactoring_open_questions.md).
