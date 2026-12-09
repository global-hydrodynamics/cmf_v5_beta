# NetCDF output conventions in CaMa-Flood v5

New CaMa-Flood-generated NetCDF data use NetCDF-4 with lossless zlib/deflate level 3 and the shuffle filter where the writer supports those filters. Compression does not reduce numerical precision or alter dimensions, variable order, metadata, or scientific meaning. On rerun, maintained map-tool writers replace their own output files by default; source inputs and unrelated files remain untouched. Existing external input files are not recompressed automatically. NetCDF files supplied as external inputs do not need to follow this output setting. A format exception is retained where an established compatibility contract requires it.

## Coordinate metadata

New geographic dimension-coordinate variables use these CF attributes:

| Coordinate role | `units` | `standard_name` | `long_name` | `axis` |
| --- | --- | --- | --- | --- |
| Longitude dimension coordinate (`lon`, `longitude`) | `degrees_east` | `longitude` | Descriptive longitude label | `X` |
| Latitude dimension coordinate (`lat`, `latitude`) | `degrees_north` | `latitude` | Descriptive latitude label | `Y` |
| Time dimension coordinate (`time`) | Preserve the producer's CF time unit | `time` | Describe represented time where known | `T` |

For time coordinates, retain the producer's `units`, `calendar`, and `bounds` relationship and the referenced bounds variable. Do not infer or replace a missing calendar or time origin from filenames or values. A time coordinate without a `calendar` attribute uses the applicable CF default; legacy products missing an explicit calendar remain identified for follow-up rather than being assigned a guessed calendar. Time bounds are not themselves coordinate axes.

Auxiliary geographic coordinates (for example `station_longitude`, `start_lat`, or `end_lon`) receive the appropriate `units`, `standard_name`, and a descriptive `long_name` when their geographic meaning is explicit. They do not receive an `axis` attribute. Index variables such as `map_x`, `row`, `ix`, and `record_index`, and ordinary data variables such as `outflw_peak_time`, are not coordinate variables and must not be assigned geographic/time-axis metadata merely because their names contain `x`, `y`, or `time`.

Maintained v5 map writers, model output/Restart writers, and active analysis or downscaling products follow this convention when producing new files. Repository-managed NetCDF files were normalized with the coordinate-only utility below. It adds only missing coordinate attributes; it does not modify arrays, coordinate values, dimensions, variable order, types, compression, or pre-existing attributes. Repository-provided third-party observation data are excluded. When a file has ambiguous coordinate semantics or conflicting non-empty attributes, review it manually rather than guessing.

Run the utility from the repository root to inspect or update one file or a directory:

```sh
.venv/bin/python tools/update_netcdf_coordinate_attributes.py --check map/mekong_15min/elevtn.nc
.venv/bin/python tools/update_netcdf_coordinate_attributes.py map/mekong_15min/elevtn.nc
.venv/bin/python tools/update_netcdf_coordinate_attributes.py --check --recursive tutorial/ext01_inflow_scheme/
```

Directory traversal is non-recursive unless `--recursive` is supplied. Symlinks are not followed. `--check` is read-only and reports missing attributes, unresolved time metadata, and conflicts. Update mode fills only unambiguous missing attributes and never invents time units or calendars.

## Active v5 writers

| Writer | Format and storage | Notes |
| --- | --- | --- |
| `src_main/cmf_ctrl_output_mod.F90` | NetCDF-4; deflate from `NDLEVEL` (default 3), shuffle enabled | `NDLEVEL=0` disables deflate; coordinate variables remain uncompressed. `pthflw` stores path-by-layer interval means and includes static bifurcation-table metadata. |
| `src_main/cmf_ctrl_restart_mod.F90` | NetCDF-4; deflate level 3, shuffle enabled | Restart state variables remain Float64; bifurcation Restarts include path ID and endpoint-index metadata for compatibility checks. |
| `src_main/sediment/cmf_ctrl_sedout_mod.F90` | NetCDF-4; shared `NDLEVEL` (default 3), shuffle enabled | Uses the main output setting. |
| `map/tools/code/mod_map_io.py` | NetCDF-4; deflate level 3, shuffle enabled | Shared individual-map and high-resolution raster writer; writes X/Y coordinate metadata and accepts product-specific attributes. |
| `map/tools/code/convert_map_binary_to_netcdf.py` | NetCDF-4; deflate level 3, shuffle enabled | Applies to converted raster variables; source values and types are preserved. Existing conversion outputs are replaced by default. |
| `map/tools/code/convert_highres_binary_to_netcdf.py` | NetCDF-4; configurable level, default 3; shuffle enabled | Existing tile files are overwritten by default; use `--no-overwrite` to keep them. |
| `map/tools/code/create_legacy_netcdf_map.py` | NetCDF-4; deflate level 3, shuffle enabled | Writes consolidated legacy-layout map containers; existing outputs are replaced by default unless `--no-overwrite` is requested. |
| `map/tools/code/convert_bifprm_csv_to_netcdf.py` | NetCDF-4 | Writes explicit geographic attributes for bifurcation endpoint auxiliary coordinates; no axis is assigned. |
| `map/tools/code/param_channel_calc_rivwth.py` | NetCDF classic 64-bit-offset | Writes river-parameter fields and canonical 1-D longitude/latitude coordinate metadata; format is retained for compatibility. |
| `inflow/tools/inflow_dataset_common.py` | NetCDF-4; deflate level 3, shuffle enabled | Writes CF time coordinates and point auxiliary latitude/longitude for CSV-derived inflow datasets. |
| `map/tools/code/runoff_calc_climatology.py` | NetCDF-4; deflate level 3, shuffle enabled | Writes CF daily climatology time/bounds and geographic coordinates. |
| `inp/tools/extract_ELSE_GPCC.py` | NetCDF-4 via netCDF4; deflate level 3, shuffle enabled | Extracts regional daily Float32 runoff from annual global NetCDF; invoked by `inp/repo-mek_1deg/s00-extract_ELSE_GPCC.sh`. Preserves source values/units and writes CF daily time/bounds. |
| `inp/download_ERA5-Land/convert_CMF_nc.py` | NetCDF-4 via xarray/NetCDF4; deflate level 3, shuffle enabled | Optional ERA5-Land conversion workflow. |
| `tools/downscale_flddph/` and active Tutorial analysis writers | NetCDF-4; product-specific lossless compression | Flood-depth/duration products and derived station/annual-maximum analyses write dimension and auxiliary coordinate metadata. Tutorial copies follow the same contract. |
| `tools/update_netcdf_coordinate_attributes.py` | In-place metadata update; no array/storage rewrite | Adds missing, unambiguous CF coordinate attributes to selected NetCDF files; `--check` performs read-only inspection. |

## Format exceptions and excluded writers

`map/tools/code/param_channel_calc_rivwth.F90` retains `NF90_64BIT_OFFSET` (NetCDF classic 64-bit-offset format), which does not support NetCDF-4 deflate filters. This established parameter-product format is left unchanged for compatibility. Test-fixture NetCDF writers are not production outputs and are not altered merely to match the defaults.

Historical v4 writers under `src/` and `map/src/`, plus the existing legacy `etc/` preprocessing workflows, are outside the active v5 scope and remain unchanged. External NetCDF datasets downloaded or supplied as inputs are not generated by CaMa-Flood and need not be compressed. Existing test fixtures intentionally retain their minimal formats.

## Reader compatibility

The v5 model uses NetCDF-Fortran for forcing, individual map rasters, output, and Restart data. Deflate and shuffle are transparent to those readers; the data contract remains the variable type, dimensions, order, and metadata defined by each workflow. Format-conversion checks confirm data preservation; model-reader compatibility should be checked when a writer or input path changes.


## Optional numeric COG visualization caches

[Map format tools](../map/tools/script_format_conv/README.md#numeric-netcdf-to-cog-caches-s05)
can derive lossless tiled GeoTIFF/COG caches from registered individual NetCDF
rasters. This is an additional visualization product, not a change to NetCDF
writer conventions or authoritative scientific data. Full-resolution source types,
values, missing codes and record/layer correspondence are verified in chunks.
Internal average (float) or nearest (integer) overviews are display-only.
Nonraster/packed/mixed-type or incompatible-NoData products report unsupported.
Model-grid COGs live under each map's COG/, native high-res under COG/<HIRES>/.
Explorer ingestion and additional-data/package registration are outside this task.
