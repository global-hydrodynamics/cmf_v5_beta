# p04c — Phase 3 Runtime Boundary Refinement

## Workflow Summary

- **Purpose:** Verify that model timesteps and fixed-interval external inflow records are compared on the same calendar time basis, and confirm the existing interval and Restart behavior with focused Mekong runs.
- **Inputs:** `src_main/cmf_ctrl_upsinf_mod.F90`, `src_main/cmf_ctrl_time_mod.F90`, `src_main/common/cmf_cf_time_mod.F90`, the Phase 3 runtime matrix, the retained Mekong inflow data, and compatible runoff forcing.
- **Tasks:** Trace the definitions of `KMIN`, `KMINNEXT`, `NOW_MIN`, and `INF_TIME`; correct only a confirmed basis mismatch; build the NetCDF model; check an in-interval Restart, a timestep ending exactly at an inflow interval boundary, and a crossing timestep; rerun the focused CSV/NetCDF format and partition cases; review directly related comments and local Fortran style.
- **Outputs:** A bounded source correction if needed, concise technical notes, a Survey Report, a Work Report, and a Validation Record. Do not proceed to Phase 4.
- **Level:** L1; target-specific functional confirmation only.

## Human instructions

Provide the current Phase 3 checkout and retained sample inputs. The agent may make the local fix and run the focused model checks. Scientific interpretation should be based on the model time and CF-time utility implementations, not on the variable names alone.

## Example AI agent prompt

> Review the Phase 3 upstream inflow boundary check and determine the actual time basis of model elapsed-minute values and CF inflow timestamps. If they differ, convert the model timestep end to the CF calendar basis before comparing it with the selected inflow interval end. Preserve interval-mean Q behavior, record selection, public settings, and all numerical processing outside this guard. Confirm that a timestep within an interval and one ending exactly at the interval end run, while a crossing timestep is rejected by the inflow boundary diagnostic. Recheck a Restart inside a 3-hour interval against an uninterrupted run for selected record, initial Q, `outflw`, and `runoff`; use compatible hourly runoff if necessary. Build the NetCDF executable and rerun the focused CSV/NetCDF × partition matrix. Review only directly related style and comments, update the precision explanation for CTRL-derived CSV Q, and record evidence and limitations. Do not expand into annual experiments, broad regression, or Phase 4.

## Human review

Review the source evidence and the three boundary outcomes. The runtime should continue when the configured input values and files are valid; review is useful but does not act as an execution gate. Record any unresolved behavior without extending this bounded L1 task.
