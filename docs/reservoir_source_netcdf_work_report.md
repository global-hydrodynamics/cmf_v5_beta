# Reservoir Source Data — NetCDF Conversion Work Report

Implemented the reviewed archive-to-NetCDF workflow and made NetCDF the
standard reservoir parameter-estimation input. The two converters stream
archive members into atomic NetCDF outputs; the s04 wrappers use the products
directly. The package catalog now exposes `GRSAD.tar.gz`, `ReGeom.tar.gz`,
`GRSAD.nc`, and `ReGeom.nc` as four independently selectable entries in
`map/data/reservoir/`. Package catalog validation permits a shared target
directory only for disjoint literal file selectors; overlapping paths and
globs remain rejected.

## Results

- Archive/source checks: all 7,247 GRSAD source members and 6,827 ReGeom
  source members matched their locally supplied source files byte-for-byte;
  each archive also contains its repackaging notice.
- GRSAD: 7,246 reservoirs × 418 months; all five numeric arrays and missing
  masks matched the source; 975,340 blank numeric cells were preserved as
  missing. Source zeros remained values.
- ReGeom: 6,824 reservoirs; 2,836,272 ordered curve rows; maximum length
  3,400; all depth/area/storage values and source missing masks matched,
  including four missing curve cells within source rows.
- s04 generated 244 storage estimates (114 GRSAD/ReGeom and 130 fallbacks).
  s05 generated 234 selected parameters and 10 exclusions. Both
  `storage_estimates.csv` (244 rows, 8 columns) and `dam_params.csv` (234 rows,
  13 columns) were byte-content equivalent as parsed CSV rows to the preserved
  CSV-input reference outputs.
- Package data unit tests passed (30 tests), including independent selection
  of each of the four reservoir files. Python compilation and Shell syntax
  checks passed. `git diff --check` passed.

## Generated data and synchronization

The four generated/archived files are local ignored data and are not committed:

| File | Size (bytes) | Required external-store destination |
| --- | ---: | --- |
| `GRSAD.tar.gz` | 69,521,935 | `cmf_v5_package_data/map/data/reservoir/GRSAD.tar.gz` |
| `ReGeom.tar.gz` | 19,470,542 | `cmf_v5_package_data/map/data/reservoir/ReGeom.tar.gz` |
| `GRSAD.nc` | 78,446,143 | `cmf_v5_package_data/map/data/reservoir/GRSAD.nc` |
| `ReGeom.nc` | 30,189,182 | `cmf_v5_package_data/map/data/reservoir/ReGeom.nc` |

No external Package Additional Data store was available at the configured
relative location during this work, and no external store was modified. These
four files must be copied to the listed paths during a separately authorized
synchronization step. The logical store path resolves to
`/Users/yamadai/Dropbox/cmf_v5_package_data`; its `map/data/reservoir/`
directory does not currently exist. The source directories are not package
inputs.

## Remaining limits

The local GRSAD edition remains unmatched to the inventory claimed in its
source README; its `cloud_pct` interpretation also remains unresolved. The
conversion does not resolve these provenance questions. Package
Additional Data synchronization, clean-package installation, and distribution
acceptance were not performed. No model simulation was rerun.

Research records: [DT-0310](../research/records/DT-0310.md) and VR-0356 in
[`validation_runs.csv`](../research/validation_runs.csv).
