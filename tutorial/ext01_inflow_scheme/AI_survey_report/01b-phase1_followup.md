# Phase 1 Follow-up — Implementation Survey

The maintainer review identified an opportunity to reuse the existing `mod_map_io.write_raster()` NetCDF path for the registered three-variable `nextxy_inflow.nc` product. Its registry already describes `nextx`, `nexty`, and `upst_mask`; the shared writer supplies dimensions, coordinates, registry attributes, fill handling, compression, and temporary-file replacement. It lacked a way to attach scenario provenance and coordinate/diagnostic attributes, so a small optional per-call attribute interface is sufficient. Defaults for unrelated products remain unchanged.

`param_inflow_set_map.py` duplicated CSV value checks in `read_points()` and `build_overlay()`. Those checks concern validity against the Map, so they belong with overlay construction. CSV parsing still needs required-column checks, integer conversion, optional-field normalization, and the empty-input check; the overlay builder continues to reject nonpositive or duplicate IDs, out-of-range or repeated cells, invalid cells, missing groups, and nested points.

The current Mekong sample remains the representative integration case. No new scientific specification gap was found. Fortran bifurcation endpoint behavior, cut-boundary flux, inflow time-series/runtime behavior, water accounting, and model response remain outside Phase 1 and are not validated by this follow-up.
