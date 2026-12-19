# CaMa-Flood v5 — Additional Package Data

This repository-external store contains authoritative additional datasets used to construct CaMa-Flood v5 distribution packages. It is maintained separately from the Git development repository and is not Git-managed for now.

## Relationship to development and distribution

```text
work/
├── cmf_v5_beta/                # Git-managed development sources and package tools
├── cmf_v5_package_data/        # Authoritative additional datasets (this store)
│   ├── inp/ELSE_GPCC/
│   ├── map/data/reservoir/
│   ├── map/glb_15min/
│   └── map/TE-Japan_01min/
└── cmf_${VER}_pkg/              # Independently generated distribution package
```

The authoritative selection catalog is `cmf_v5_beta/package/package_data.csv`. Its relative source and target paths describe where selected files belong. Local copies in the development checkout are for convenience and are not authoritative inputs for package generation. Original datasets in this store must not be modified by installation or package-building scripts.

## Map dataset inclusion policy

The global and Japan map entries are directory-level datasets, not file-by-file
registrations. The current approved contents of each map directory are included
according to its catalog pattern and temporary/build exclusions. This includes
map-local `script_*` directories that contain the scripts used to generate
that map's data; retain these beside the corresponding dataset as its
generation provenance. The catalog therefore has one row per map, not one row
per script or data file. Shared maintained tools remain in the Git repository
under `map/tools/`.

Include currently present Binary map products and their CTLs as well as the
NetCDF and COG products. The selection does not infer that one format is
redundant because another exists. The small `map/mekong_15min/` reference map,
including its tracked `script_*` directories and legacy Binary files, remains
part of the Git source package rather than an external Additional Data catalog
row.

The external Additional Data store separately retains a `map/mekong_15min/`
backup. This backup is not registered in `package_data.csv`, so it is not
selected for Developer Import or distribution from Additional Data. It remains
independent of the Git-managed Mekong reference map: no synchronization or
overwrite between the copies is implied. The external backup was included in
the coordinate-metadata maintenance described below, without catalog
registration.

The local `map/glb_15min/` and `map/TE-Japan_01min/` directories are development
copies; the external Additional Data store remains the package builder's
authoritative input. This policy defines what the map dataset contains, but it
does not itself copy or synchronize files into that store.

## Available datasets

### inp/ELSE_GPCC/

| Item | Description |
| --- | --- |
| Dataset | Global ELSE_GPCC runoff forcing |
| Period | 1979–2010 inclusive, 32 years |
| Format | NetCDF-4, one file per year |
| Data files | `runoff1979.nc` through `runoff2010.nc` |
| Generation script | `s00-convert_binary_to_netcdf.py`, retained beside the data |
| Catalog selection | `runoff*.nc`; the generation script is not selected by this pattern |

The period and file inventory have been identified, but NetCDF contents, value equivalence, precision and compression settings have not been independently validated in this catalog-initialization work.

### map/glb_15min/

Global 15-minute model maps are supplied as additional package data. Their
authoritative source is `cmf_v5_package_data/map/glb_15min/`; GitHub holds the
small Mekong sample and generation/conversion tools. Local checkout copies are
not authoritative package inputs.

The catalog selects the current contents of the map directory at directory
level: root-level model-grid data, `1min/` NetCDF and `location.csv`, COGs,
parameters, observation/station and bifurcation products, auxiliary metadata,
available Binary/CTL products, and the map-local `script_*` directories used
to generate that map dataset. The current Binary products are low-resolution model-grid data.
No high-resolution Binary files are present in the inspected map inventory.
Temporary/build/log files and caches are excluded by the map row's
`exclude_patterns`; Binary and CTL files are included. Do not remove an existing
format merely because an equivalent product in another format is available.

This registration does not alter the stored data or establish scientific
validation. Map-product provenance, redistribution permissions and required
attribution still need to be assembled before distributing a package. A previous
package's contents alone do not establish redistribution permission.

### map/TE-Japan_01min/

Japan 1-minute model maps are additional package data, with authoritative
source `cmf_v5_package_data/map/TE-Japan_01min/`. The model grid has 1500 × 1320
cells over 123–148°E, 24–46°N (`params.nml`). Root-level model-grid NetCDF, standard parameter products, station/bifurcation
information and auxiliary text are included. High-resolution NetCDF resides in
`15sec/` with `location.csv`; `COG/` and the map-local `script_*` directories
used to generate the map data are included as part of the map dataset. The current
Japan map inventory has no Binary products; if Binary/CTL products are present
in the selected map directory, the directory-level catalog includes them.
Build/log/temporary files and caches are excluded according to
`cmf_v5_beta/package/README.md`. The entire local development copy
`map/TE-Japan_01min/`, including map-specific script copies, is Git-ignored,
like `map/glb_15min/`. Shared templates remain tracked under `map/tools/`.

This registration does not change the data or validate its contents. The
upstream source edition, processing provenance, redistribution conditions and
required attribution are not yet confirmed here and must be recorded before
package distribution. No new download URL is asserted by this registration.

## Coordinate metadata maintenance in Package Additional Data

On 2026-12-09, the existing NetCDF coordinate convention and
`tools/update_netcdf_coordinate_attributes.py` were applied to the CaMa-Flood
managed NetCDF files in four existing Additional Data directories. This was a
metadata-only update; it did not register, add, replace, synchronize, or
regenerate datasets. The separate Mekong backup was included even though it
has no `package_data.csv` row.

| Directory | NetCDF files inspected | Files updated | Attributes added |
| --- | ---: | ---: | ---: |
| `inp/ELSE_GPCC/` | 32 | 32 | 32 |
| `map/glb_15min/` | 45 | 44 | 222 |
| `map/TE-Japan_01min/` | 43 | 42 | 214 |
| `map/mekong_15min/` backup | 53 | 51 | 402 |
| **Total** | **173** | **169** | **870** |

Four files already met the convention; no ambiguity, conflict, unreadable file,
or internal symlink was found. Chunked comparisons of all 641 variables verified
that data and coordinate arrays, dimensions and their order, variable names and
order, types, fill/missing-value and packing attributes, chunking, compression,
file format, global attributes, and all pre-existing variable attributes were
preserved. The update manifest records the per-file additions, original
coordinate metadata, and array checksums so that the additive metadata change
can be reversed without restoring or replacing dataset files. The updated
utility reported no remaining missing or unresolved coordinate attributes.

GrADS 2.2.1 opened representative global 15-minute, Japan 1-minute,
high-resolution 1-minute, and ELSE_GPCC annual runoff files. The maps exposed
their expected longitude/latitude ranges; the runoff file exposed its time
coordinate. This is a representative interoperability check, not a review of
every dataset's scientific validity. See [VR-0323](../research/records/validation_runs/VR-0323.md)
and its [file-level preservation manifest](../research/records/evidence/VR-0323-package-data-manifest.json).

## ELSE_GPCC source, conversion and redistribution

The source product is ELSE_GPCC runoff. Existing project documentation associates it with Kim et al. (2009), [doi:10.1029/2009GL039006](https://doi.org/10.1029/2009GL039006). The exact upstream edition and complete processing provenance still need to be recorded; a citation alone is not a redistribution permission record.

The conversion workflow reads daily global Binary runoff and creates annual NetCDF files without spatial extraction. The original Binary contract is 360 × 180 little-endian Float32 values per day. The generation script is stored with the archive for provenance. Its actual revision, invocation, precision/quantization options and validation results for these files remain to be documented; do not assume lossless conversion or approved numerical accuracy from the filenames alone.

Redistribution conditions for this global archive are **not yet confirmed in this description**. Record the applicable license/permission, required attribution and maintainer approval before selecting it for actual distribution. Catalog registration or local availability does not resolve those conditions.

COG inclusion avoids regeneration before visualization. Stored generation scripts
are snapshots of how the supplied data were produced; active shared tools remain
under the Git development repository's `map/tools/`. Do not refresh or edit the
external snapshots implicitly during catalog maintenance.

## Management and updates

- Maintain the explanatory source at `cmf_v5_beta/package/PACKAGE_DATA_README.md` in Git. This file is intended to be copied to `cmf_v5_package_data/README.md`; it is not independently authored here.
- Agents should not directly edit this repository-external store by default. Data placement, replacement and README copying require a separately assigned operation.
- Register or revise datasets in `cmf_v5_beta/package/package_data.csv`, and update the Git-managed README source when the description, provenance, coverage or terms change.
- Keep dataset directories aligned with their intended package destinations, for example `inp/ELSE_GPCC/` under both data and package roots.
- Preserve original data. Do not silently overwrite existing files; retain generation/version and validation evidence when datasets are revised.
- Development copies must be excluded through dataset-local Git ignore rules (`inp/.gitignore` and `map/.gitignore`). Do not commit the large data to the development repository.
- Developer Import and read-only Diff are implemented in `cmf_v5_beta/package/s01-install_package_data.sh` and `s00-diff_package_data.sh`. Import creates ordinary editable local copies and never deletes target-only files. Both use the same catalog selection/exclusions, leaving this store unchanged. Beta distribution-directory assembly is implemented by `cmf_v5_beta/package/p01-archive_clean_repo.sh` followed by `p02-make_package.sh`; runtime validation and public release approval remain separate.

The logical sibling `cmf_v5_package_data/` may be a symbolic link to externally
managed storage. Tools use that logical location without hard-coded storage
paths and fail if it or a required dataset is inaccessible; no data are
generated or copied as an implicit fallback. Developer Import and Diff use that
location by default, with `--source` for an alternative store. Beta
distribution-directory assembly is implemented by the Package Builder. A
successful local copy or assembly does not resolve dataset provenance,
redistribution terms, required attribution or public-release approval; those
remain open for the listed datasets.


## Reservoir source datasets

The catalog exposes four independent files at the shared destination
`map/data/reservoir/`: `GRSAD.tar.gz`, `ReGeom.tar.gz`, `GRSAD.nc`, and
`ReGeom.nc`. Each has a separate catalog ID, so a package-data selection can
choose the source archives and ready-to-use NetCDF datasets independently.
The reservoir Tutorial uses NetCDF directly; users do not need to run the
conversion workflow.

The source archives preserve the selected source files and README/provenance
notices. GRSAD contains the 7,246 local time-series files and its original
README; maintainer-approved CC0 redistribution applies to this local edition,
whose README inventory/date description differs from the inspected data and
whose exact published edition remains unmatched. ReGeom contains the source
curves, CSV/XLSX metadata tables, and original README; CC BY 4.0 attribution
is required. The NetCDF products are converted from those archives and retain
the source values and metadata. The GRSAD cloud-field interpretation remains
unresolved. Extracted source directories, figures, and helper scripts are not
package selections. See
[`map/data/reservoir/README.md`](../map/data/reservoir/README.md) and
[`variable_table/reservoir_source_variables.csv`](../variable_table/reservoir_source_variables.csv)
for the data contracts. The external `cmf_v5_package_data` store is unchanged
by this repository update and must be synchronized separately with the four
registered files at the destination above.
