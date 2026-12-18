# ADR-0019: Reservoir Phase 1 decisions

- **Event ID:** `EV-1107`
- **Task ID:** `DT-0301`
- **Title:** Reservoir Phase 1 decisions
- **Status:** accepted
- **Rationale:** The maintainer confirmed redistribution and the intended technical direction. Phase 1 is limited to data organization, package metadata, and allocation wrapper relocation; later model changes remain phase-gated.

## Maintainer-confirmed decisions

- Local GRSAD redistribution is approved under CC0. The local edition is not independently version-matched; its README inventory/date-format discrepancies remain disclosed. GRSAD and ReGeom are selected as separate global Package Additional Data directories; ReGeom requires CC BY 4.0 attribution.
- `GRanD_allocated.csv` is the shared allocator-compatible processed input. The separate `GRanD_alloc+Mekong.csv` remains under the Mekong map; its actual columns differ from the current `allocate_dam.py` input contract and it is not merged or used by the wrapper.
- Annual Year-by-Year activation will use a dedicated routine in a later phase. Initialization, annual activation, and ordinary operation remain separate; storage conservation, masks, and Restart behavior need runtime confirmation.
- The maintainer states that cells in one river basin belong to one MPI region. Preserve rank-local operation and current ownership/output/Restart; runtime confirmation remains pending. Reservoir-only CSV/NetCDF output need not support MPI in this project.
- CSV output design will offer COMBINED and SEPARATE layouts with identical values/order; NetCDF keeps reservoir × time. Preserve `daminf` as operation inflow and consider a separate water-budget inflow diagnostic.
- Phase 2 uses existing `test-glb_1deg` runoff, with coverage/spin-up/estimation dates fixed in that phase. Same-cell ties use total storage, flood storage, then downstream position; unresolved tributary ambiguity must be reported.

## Phase 1 implementation boundary

No Fortran activation, MPI changes, parameter estimation, tie-break implementation, reservoir-specific output, or long-term simulation was performed.
