# Reservoir Source Data — NetCDF Conversion Survey

## Scope and source inventory

This survey covers the locally supplied source editions under
`map/data/reservoir/` and the approved conversion design. GRSAD contains 7,246
monthly time-series files, each with 418 monthly labels from 1984-03 through
2018-12. Five numeric source columns are retained; blank numeric cells are
missing and zero is a valid value. The local inventory and ISO date labels do
not match the counts/date description in its supplied README, so the exact
published edition remains unmatched. The maintainer-approved local edition is
redistributable under CC0. The source `cloud_pct` values are preserved, but
their scale interpretation remains unresolved.

ReGeom contains 6,824 individual depth/area/storage curve CSVs, two
dataset-wide metadata tables (CSV and XLSX), and its source README. Curves have
1–3,400 rows (median 323; 2,836,272 rows total). The seven header lines hold
the GRanD ID, name, geometry class, mean length, mean width, mean depth, and
dam height. IDs, geometry, length, and width are also represented in the
21-column table; the curve name, mean depth, and dam height are retained as
separate curve-header variables. The two source dam-height values are not
interchangeable. ReGeom is distributed under CC BY 4.0 with attribution.

The prior original archive files were not available in the checkout. The
locally supplied source directories were archived without altering source
member bytes; each archive retains its source README/metadata and includes a
repackaging notice. Extracted source trees are excluded from Git and are not
selected for distribution.

## Recommended and implemented representation

- `GRSAD.nc`: dimensions `reservoir=7246`, `time=418`; stable `grand_id`, CF
  monthly source date labels, and five Float64 source fields. Source blanks
  map to NetCDF missing values; no units, date labels, or source values are
  converted. No time bounds or monthly-mean semantics are inferred.
- `ReGeom.nc`: dimensions `reservoir=6824`, `curve_point=3400`; stable
  `grand_id`, `npoints`, Float64 `depth` (m), `area` (km²), and `storage`
  (million m³), all 21 table metadata fields, and the distinct per-curve
  `curve_name`, `curve_mean_depth_m`, and `curve_dam_height_m`. Source row
  order, repeated areas, and missing values within `npoints` are preserved;
  padding after `npoints` uses `_FillValue`.
- Both files are NetCDF-4 compressed products. Detailed names, dimensions,
  source fields, units, and missing-value definitions are in
  [`reservoir_source_variables.csv`](../variable_table/reservoir_source_variables.csv).
- `map/data/reservoir/s01-convert_to_netcdf.sh` converts archive members
  directly, without extracting intermediate source trees. Conversion is
  independent of map resolution and reservoir parameter estimation.
- The four package catalog entries share the reservoir data directory and
  use disjoint literal filenames, allowing each source archive and ready-to-use
  product to be selected separately. Catalog globs remain exclusive to avoid
  ambiguous target ownership.

The storage estimator and both s04 wrappers read NetCDF directly. Tutorial
users do not need to run conversion. Its estimator algorithm and output schema
are unchanged.

## Focused L1 acceptance

1. Compare every archive member with the local source bytes and retain the
   source attribution/readme files.
2. Compare all source IDs, date labels, curve lengths, row order, numeric values,
   and missing masks against the corresponding NetCDF variables.
3. Run s04 and s05 on the existing Mekong Phase 3 products; compare CSV rows,
   order, fields, values, selected IDs, and the 13-column parameter schema with
   the preserved CSV-based reference outputs.
4. Confirm independent catalog selection for each of the four files and that
   all four remain Git-ignored.

Package Additional Data synchronization is separate from this repository
change. The external store was not modified. Local edition identity for GRSAD
and the interpretation of `cloud_pct` remain documented provenance questions,
not reasons to transform values or block the ready-to-use representation.
