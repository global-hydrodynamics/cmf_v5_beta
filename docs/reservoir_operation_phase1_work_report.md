# Reservoir operation refactoring — Phase 1 Work Report

**Date:** 2026-12-18
**Branch:** `feature/package-builder`
**Task:** DT-0301
**Development level:** L1 (data/preprocessing interfaces)

## Outcome

Phase 1 organized reservoir source data, added Package Additional Data selection, and moved dam allocation into its own preprocessing family. It did not implement reservoir estimation, model-operation, MPI, annual activation, or reservoir output features.

## Data layout and cleanup

The global data tree is `map/data/reservoir/README.md`,
`map/data/reservoir/GRanD_allocated.csv`, `map/data/reservoir/GRSAD/`, and
`map/data/reservoir/ReGeom/`. Only the README and processed global allocation
CSV are Git-managed. GRSAD and ReGeom remain ignored. The distinct Mekong
`GRanD_alloc+Mekong.csv` is tracked under `map/mekong_15min/data/` and was not
merged with the global allocation input.

Before cleanup, GRSAD contained 14,501 files totaling 560,962,734 bytes. A
full comparison showed all 7,246 files under `tmp/` and all 7,246 regular
members in the `.tgz` archive byte-identical to the retained extracted
`*_intp` series. The archive contained no other regular files. Removed:
`tmp/` (245,788,208 bytes), the duplicate archive (68,632,017 bytes), and
`.DS_Store` (8,196 bytes). The retained GRSAD tree is 7,253 files and
246,534,313 bytes, a reduction of 314,428,421 bytes. All 7,246 time-series
files are unchanged. The complete comparison evidence is in
[`VR-0347 evidence`](../research/records/evidence/VR-0347-grsad-duplicate-comparison.json).
ReGeom source files were retained without conversion or cleanup.

The maintainer confirms GRSAD redistribution under CC0 and ReGeom attribution
under CC BY 4.0. The local GRSAD edition is not independently matched to a
published edition, and discrepancies between its supplied README and observed
inventory/date representation remain documented. Package Additional Data
catalog entries include only extracted GRSAD `_intp` files and the ReGeom
source tree excluding `.DS_Store`. The external
`cmf_v5_package_data` store was not changed; it needs the retained GRSAD and
ReGeom directories transferred separately.

## Allocation workflow

The shared wrapper moved to
[`map/tools/script_reservoir/s01-allocate_dams.sh`](../map/tools/script_reservoir/s01-allocate_dams.sh).
The Mekong copy is under
[`map/mekong_15min/script_reservoir/`](../map/mekong_15min/script_reservoir/).
Both call the unchanged `map/tools/code/allocate_dam.py`. The Mekong wrapper
continues to read the global processed allocator-compatible list. The
map-specific `GRanD_alloc+Mekong.csv` was preserved separately; inspection
shows its field layout differs from the current allocator contract, so it is
not used as this wrapper's input.

On the existing Mekong map, the relocated wrapper ran against linked,
read-only map inputs in a temporary map directory. It generated 244 river,
127 small, and 2 error rows. Each output was byte-identical to both a direct
call of `allocate_dam.py` with the same input and the existing tracked Mekong
allocation product. The tracked map outputs were not overwritten.

## Maintainer design decisions recorded

The maintained design and ADR-0019 record the following future-phase
specifications: Phase 2 uses existing `test-glb_1deg` runoff and fixes the
period after coverage review; same-cell ties use maximum total storage, then
flood storage, then downstream river-network position; Phase 5 provides
COMBINED and SEPARATE CSV layouts and reservoir × time NetCDF; preserve
`daminf` as operation inflow and consider a separate budget-inflow diagnostic;
Phase 6 uses a dedicated annual activation routine and retains rank-local MPI
under the same-basin/same-region partition contract. These are design decisions,
not implemented behavior or runtime evidence.

KG-0045 was closed based on maintainer-confirmed redistribution approval, while
the local-version matching limitation remains explicit. KG-0046 and KG-0047
remain open for implementation/runtime confirmation. New KG-0048 records the
operation-inflow versus water-budget-inflow distinction.

## Validation

- `python3 -B -m unittest package.tests.test_package_data -v`: 29 tests passed, including new GRSAD/ReGeom selection and exclusion checks.
- `python3 -B -m unittest map.tools.tests.test_shared_shell_functions -v`: 21 tests passed, including the relocated reservoir wrapper's input/selector contract.
- `sh -n` on both relocated wrappers and the directly updated Tutorial example: passed.
- Mekong allocation wrapper: passed in a temporary map; output byte parity confirmed as above.
- `python3 -B -m unittest map.tools.tests.test_allocation_regression -v`: could not start because the current Mekong checkout lacks `map/mekong_15min/binary/1min/1min.uparea.bin`, which that pre-existing legacy regression fixture requires. This is not a failure of the NetCDF allocation path; the target wrapper and direct NetCDF allocation were exercised successfully.
- `git diff --check` and `python3 research/validate_records.py`: run after the final record update.

No model compilation/simulation, full package build, external data-store synchronization, parameter estimation, MPI runtime test, or continuous annual activation test was performed.

## Recommended Phase 2 scope

Confirm the actual period available in the maintained `test-glb_1deg` runoff, choose spin-up plus an approximately 30-year-or-longer estimation interval, and specify the daily NetCDF `outflw` record extraction. Do not start that simulation until its exact period and output location are settled.
