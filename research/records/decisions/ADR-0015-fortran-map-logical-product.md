# ADR-0015: Resolve Fortran Map aliases by logical product

- Status: accepted by maintainer task instruction
- Date: 2026-12-04
- Event IDs: `EV-0975`, `EV-0977`
- Decision owner: Dai Yamazaki

## Context

GOSH/Namelist lets users select the physical path of each Map input. The variable registry, however, describes logical products and their canonical/alternative internal NetCDF variable names. Passing the selected path as the registry product key made a custom filename unable to use aliases registered for the corresponding standard Map product.

## Decision and rationale

Keep physical filename and logical product as separate inputs to Fortran Map readers. Open the exact physical path configured by the user. Resolve the internal variable using the model operation's logical product key and canonical variable name, for example `rivwth.nc` / `rivwth`, `nextxy.nc` / `nextx`, or `inpmat_<ROFFTAG>.nc` / `inpa`. The registry remains the only alias definition source and matching behavior remains shared with Python.

The resolver's result is a NetCDF variable ID, not an `NF90_*` operation status. Optional variables are absent only when the resolver returns `NF90_ENOTVAR`; callers must not infer absence from an ID being nonzero or treat a valid ID as a status code.

## Consequences and compatibility constraints

Users may retain custom physical filenames and use aliases registered for the logical Map product. No scientific value, product layout, or standard writer name changes. Products and variables without registered aliases retain canonical/normalized matching. Alias matching is not generalized to Runoff, Restart, or Output by this decision.

## Evidence and implementation links

- `src_main/cmf_ctrl_maps_mod.F90`
- `src_main/cmf_ctrl_forcing_mod.F90`
- `variable_table/map_metadata_spec.md`
- [DT-0261](../DT-0261.md)
- [VR-0309](../validation_runs/VR-0309.md)

## Supersedes / superseded by

None.
