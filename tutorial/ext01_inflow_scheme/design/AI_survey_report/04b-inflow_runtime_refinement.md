# Phase 3 Follow-up — Runtime Refinement Survey

## Scope

This follow-up reviewed the Phase 3 fixed-interval reader in `src_main/cmf_ctrl_upsinf_mod.F90`, its time/NetCDF utilities, the inflow application and runoff-equivalent diagnostics, and the existing Tutorial data-generation notes. The approved scientific contract and public `&NUPSINF` interface remain authoritative.

## Findings and approach

- Both CSV and NetCDF can use one interval-start array after format-specific parsing. Once each file's interval sequence is verified against `IFRQ_INF`, the active record can be computed from the time offset and fixed interval rather than scanning every record.
- The time cursor is not needed in Restart state: the reader resolves the partition and record from the model clock whenever initialized or advanced. File changes reset the cached record number.
- `D2UPSINF` is cleared by `CMF_PROG_INIT` after the inflow setup routine runs. The update hook can therefore set only configured receiving cells and only when the record changes; initializing the model-wide array in the earlier inflow hook would access it before allocation.
- NetCDF inflow Q must represent m³/s. Declared `_FillValue` and `missing_value` are invalid observations; they must not be accepted as positive discharge. Existing zero-valid, negative-invalid semantics remain.
- The retained example is two years (2000 spin-up plus 2001 target), and CTRL CSV extraction rounds to one decimal place. Generic CSV reading and CSV-to-NetCDF conversion do not add rounding.

## Evidence boundary

The focused runner and current source checks are described in [the Work Report](../AI_work_report/04b-inflow_runtime_refinement.md) and [VR-0319](../../../../research/records/validation_runs/VR-0319.md). This survey does not claim annual MASK/INFLOW behavior, whole-system conservation closure, hydrological validity, or MPI runtime support.
