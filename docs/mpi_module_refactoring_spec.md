# CaMa-Flood v5 MPI Module Refactoring — Approved Specification

**Status:** Phases 2a–4 standalone implementation and focused validation are complete on `feature/package-builder`. The maintainer-approved final cleanup restores Path `MPI_Allreduce` and unifies the public Map/Path interfaces; it is recorded separately from the earlier Root-only Reduce implementation. IFS/MPL runtime validation remains unperformed. See the [implementation plan](mpi_module_refactoring_plan.md), [VR-0338](../research/records/validation_runs/VR-0338.md), and the final-cleanup task record.

## Objective

Keep MPI datatype, precision aliases, MPI versus non-MPI choices, and collective implementation details inside the MPI-facing module. Simplify calls made by scientific, Output, Restart, and Driver code. For standalone map Output/Restart, investigate replacing replicated whole-map `MPI_Allreduce` with local-vector communication and root-only reconstruction, reducing duplicated full-map buffers and communication while preserving existing products.

This refactor does not change hydrodynamic calculations, timestep choice, region-generation science, bifurcation routing rules, I/O precision, Output/Restart formats, or coupling interfaces.

## Final public interfaces

The MPI module exposes the following operations; precision-specific specifics
remain private:

```text
CMF_MPI_INIT
CMF_MPI_END
CMF_MPI_RESTORE_MAP
CMF_MPI_ALLREDUCE_MAP
CMF_MPI_ALLREDUCE_PTH
CMF_MPI_ADPSTP
CMF_MPI_VALIDATE_REGION_MAP
CMF_MPI_VALIDATE_VECTOR
```

`CMF_MPI_ALLREDUCE_PTH(PATH, MASK_INVALID=...)` accepts real32/real64 Path
arrays. The optional flag preserves the existing Path Output/Restart
representation-specific handling of invalid endpoints. There are no public
Reduce-specific or Fraction-specific aliases after the final cleanup.

## Approved contracts

### Public call interface

- Provide generic operations for real32/real64 map reduction, path reduction, and full-map restoration from a local vector. Separate map and path generics because both may have rank-2 actual arrays but represent different layouts and merge rules.
- Use `CMF_MPI_ALLREDUCE_MAP` for same-semantics distributed Map reductions, including the JPRB runoff-grid diagnostic; JPRB aliases one of the generic's supported real kinds.
- Use `CMF_MPI_ALLREDUCE_PTH` for replicated Path arrays. Its optional `MASK_INVALID` argument preserves the established Output/Restart missing-endpoint behavior; omit it for Path Output and 4-byte Binary Restart, and set it for 8-byte Binary and NetCDF Restart.
- Generic specifics are selected by actual argument kind/rank, not by JPRM/JPRB/JPRD names. JPRB aliases JPRM or JPRD at compile time; do not register an ambiguous JPRB-specific overload.
- Keep the existing `JPRB`/`JPRD` conversion order and file precision unchanged.
- Remove existing precision-specific procedures when replaced by generics; retain a legacy specific procedure only when an actual external Coupler dependency is confirmed. Repository search alone cannot rule out external consumers.
- Prefer one visible restoration call from Output/Restart. Its name must distinguish communication and full-domain restoration from the existing local `vec2map_*` transformation. Never hide an unexpected collective inside a general-purpose serial utility.
- Consider a matching non-MPI implementation so callers can use one call form in both builds, but avoid introducing a circular dependency or another abstraction layer. `CMF_UTILS_MOD` is built before the MPI control module and is a possible owner only if its dependency direction remains acyclic.

### Standalone full-map restoration

- Keep each rank's model data in its current local vector representation.
- Preserve the distinct meanings of `NSEQRIV` (downstream-connected river cells), `NSEQALL` (registered river and mouth cells), and `NSEQMAX` (vector allocation capacity for future cell types). The current model contract is `NSEQRIV <= NSEQALL` and `NSEQALL == NSEQMAX`; use the active current vector extent and verify that equality as part of initialization/functional checks. Do not merge or remove these variables or implement future Lake support preemptively.
- Gather per-rank counts/displacements and local vector values plus their map coordinates to region 1. Reuse static coordinates across fields when their lifetime and map identity permit it.
- Confirm that current Map generation and local vector construction give each river/mouth coordinate exactly one owning MPI rank. Reconstruct only the root output map by direct assignment from gathered values and coordinates; do not use `MPI_MIN` in this new restoration path. If ownership/coordinate checks fail, report the cause instead of inventing a duplicate-merge algorithm.
- Preserve the existing `RMIS`/`DMIS` values for cells without a vector entry, the existing output precision, and the current conversion order. Confirm that the current undefined sentinel behavior and valid-value range are compatible with replacing the old sentinel-plus-MIN extraction technique.
- Preserve the current root-only map write and retain direct rank-local Binary vector output paths.
- Use a checked coordinate representation and checked MPI counts/displacements. Support for large counts must be explicitly bounded or implemented; do not imply unverified high-resolution scalability.
- Do not retain a Global Vector as model state. Any receive buffer is communication-only and is held only on the output rank, allocated/reused for the required lifetime.

### Reductions that remain distinct

- Adaptive timestep: retain the current all-rank minimum reduction, current precision/conversion order, and synchronization point.
- Bifurcation paths: retain the current all-rank global Path arrays, global IDs, layers, endpoint validity and output/restart layouts. Keep the current missing-value/MIN aggregation with `MPI_Allreduce`/`MPL_ALLREDUCE`, so each rank receives the merged values. Preserve call-specific endpoint masking through the explicit `MASK_INVALID` argument; do not change which Output or Restart representation masks invalid endpoints. Do not add Local Path IDs or distribute Path arrays.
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

Maintainer decisions and remaining implementation boundaries are summarized in [open questions and decisions](mpi_module_refactoring_open_questions.md).

## Final cleanup decision — Path collectives and public interfaces

The maintainer's final cleanup decision supersedes the earlier implementation
choice to use root-only Path `MPI_Reduce`. Because Path arrays are already
replicated and these collectives occur for Output/Restart, use in-place
`MPI_Allreduce` to remove root/non-root branches and receive-only buffers; no
communication-performance improvement is claimed. The public interfaces are
`CMF_MPI_ALLREDUCE_MAP` and `CMF_MPI_ALLREDUCE_PTH`. The latter's optional
`MASK_INVALID` argument preserves the existing representation-specific policy:
Path Output and 4-byte Binary Restart remain unmasked, while 8-byte Binary and
NetCDF Restart mask invalid endpoints to Missing Value. The Forcing JPRB Map
reduction uses the existing kind-based Map generic; the redundant Fraction
interface is removed. Standalone and MPL implementations use the same
AllReduce semantics. See [DT-0294](../research/records/DT-0294.md) and [VR-0340](../research/records/validation_runs/VR-0340.md).

## MPI-transparent Vector–Map utility

The approved `VEC2MAP(VEC,MAP[,SCOPE])` interface makes Vector-to-Map
conversion independent of the caller's MPI build. `SCOPE` is case-sensitive
and accepts `ALL` (default), `ROOT`, or `LOCAL`; any other value is an error.
`MAP` is an allocatable rank-2 output. A correctly sized map is reused when
possible. For standalone MPI `ROOT`, only Region 1 receives an allocated full
map; non-root callers must not inspect it. IFS/MPL currently retains the
existing all-rank map allocation/reduction compatibility path for `ROOT`.

- `ALL` performs the existing local conversion and the existing whole-map
  `CMF_MPI_ALLREDUCE_MAP`, so every rank receives a complete map.
- `ROOT` calls the existing `CMF_MPI_RESTORE_MAP`: standalone MPI gathers
  converted vector values and coordinates and assigns them directly on the
  root; IFS/MPL uses its verified `MPL_ALLREDUCE` compatibility path.
- `LOCAL` performs the existing local conversion without communication.
- Non-MPI builds treat all three scopes as local conversion.

MPI `ALL` and `ROOT` are collective: all ranks must call the same scope in the
same order with matching type signatures. The caller remains responsible for
file I/O, typically after checking `REGIONTHIS==1`. Four real32/real64 vector
and map-kind combinations are supported; conversion occurs before reduction
or gathering at the destination-map precision. `MAP2VEC` is the concise alias
for the existing local `map2vec_catm` procedures; the old name remains
available. This follow-up removes the utility-to-MPI dependency cycle by
replacing the MPI module's IFS-only call back to `CMF_UTILS_MOD` with the same
local coordinate assignment it previously invoked through `vec2map_catm`.

Typical usage is:

```fortran
! Full map required by subsequent work on every rank.
CALL VEC2MAP(VEC,MAP)

! Output only on Region 1; every rank still enters the collective.
CALL VEC2MAP(VEC,MAP,SCOPE='ROOT')
IF (REGIONTHIS==1) CALL WRITE_MAP(MAP)

! Local diagnostics that do not require a global map.
CALL VEC2MAP(VEC,MAP,SCOPE='LOCAL')
```

The default is **safe by default, explicit optimization when necessary**:
callers that need a global map do not need to know rank ownership, while
root-only output can explicitly avoid full-map allocation on non-root ranks in
standalone MPI. Candidate C (local conversion plus existing Map AllReduce) is
used for `ALL` because it reuses the established reduction; `ROOT` reuses the
existing standalone Gatherv restoration. This is an interface refactor, not a
new communication algorithm or performance claim. Focused implementation and
validation evidence is in [DT-0295](../research/records/DT-0295.md) and
[VR-0341](../research/records/validation_runs/VR-0341.md).

## Vector–Map utility final cleanup

`VEC2MAP` now maps the one-dimensional vector directly to destination map
coordinates. It does not create the former `(NSEQMAX,1)` temporary vector for
local conversion. The four real32/real64 source/destination combinations and
their existing destination-kind conversion order are preserved. The legacy
rank-2 local utilities and `vec2map_catm` remain available for compatibility.

The optional `MISSING_VALUE` argument overrides the normal destination-map
sentinel consistently for `ALL`, `ROOT`, and `LOCAL`, in MPI and non-MPI builds.
When omitted, real32 maps use `RMIS` and real64 maps use `DMIS`. Both defaults
are numerically `1.E20`, but the `NPARAM` namelist exposes them independently;
the model does not enforce equality. `MPI_MIN` map merging requires the
sentinel to compare greater than valid map values, as with the established
positive defaults. The legacy Forcing conversion filled unassigned cells with
`DMIS`; the migrated call therefore passes `MISSING_VALUE=DMIS`, including in
SinglePrec_CMF where the storage kind otherwise selects the RMIS-specific
converter. `FORCING_UTIL_INTERPI` uses inverse input-matrix weights without
testing a sentinel; this change preserves that existing mapping contract and
does not redesign the interpolation.

An invalid `SCOPE` is an error. Non-MPI execution keeps `STOP 9`. Standalone
MPI checks whether MPI is initialized and active, then calls `MPI_Abort` on
`MPI_COMM_CAMA` so ranks already entering a collective do not remain blocked.
IFS/MPL retains the existing `STOP 9` failure behavior because no external
coupler abort API was confirmed; this task does not alter its communicator or
lifecycle. Valid `LOCAL` calls still perform no communication.

The focused cleanup and validation limits are recorded in [DT-0296](../research/records/DT-0296.md) and [VR-0342](../research/records/validation_runs/VR-0342.md). Sediment's full-domain three-dimensional arrays remain a deferred memory-optimization item; their scientific data structures were not changed.
