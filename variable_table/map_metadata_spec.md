# Common Map Metadata Specification

## v5 format and path authority

For current v5 workflows, NetCDF4 is the standard storage format. Base NetCDF products are at the map root and high-resolution NetCDF files are under the resolution directory. Binary files and `.ctl` metadata are optional legacy representations under `binary/`, and COG files are visualization derivatives under `COG/`; see the [approved map architecture](../docs/map_data_tools_plan.md#approved-v5-map-data-architecture).

The registry's `filename` is the canonical standard NetCDF filename for numerical raster products and the actual filename for other product types. Binary basenames are derived for compatibility and do not define the standard on-disk representation. `dtype`, dimensions, record order, variable names, missing values, and special codes continue to define the data contract. Update this registry when a product's scientific or structural contract changes; path policy is centralized in the architecture document.

## Purpose and authority

`variable_table/map_variables.csv` is the shared, machine-readable definition of CaMa-Flood map variables and binary products. It is intended to describe variables across map resolutions and regional domains, not to define one dataset's dimensions.

This document defines the CSV columns, records the design choices, and explains how the shared variable definitions relate to metadata files distributed with a map. The CSV is the primary source for variable short names, proposed long names, units, data types, symbolic dimensions, binary record positions, missing conventions, distribution roles, and model-reader/NetCDF variable mappings. Do not copy its full variable table into another README or manual.

## Per-map geometry: `params.nml`

The authoritative v5 base-map geometry file is `params.nml`. Python reads it with
[`f90nml`](https://github.com/marshallward/f90nml); Fortran code can read the
same groups with native Namelist input.

```fortran
! CaMa-Flood map geometry
! params.nml

&GRID
  NX         = 80       ! Number of grid cells (east-west)
  NY         = 120      ! Number of grid cells (north-south)
  NLFP       = 10       ! Number of floodplain layers
  RESOLUTION = 0.25     ! Grid resolution [degree]
/

&DOMAIN
  WEST  = 90.0          ! Western edge [degree]
  EAST  = 110.0         ! Eastern edge [degree]
  SOUTH = 5.0           ! Southern edge [degree]
  NORTH = 35.0          ! Northern edge [degree]
/
```

`NX`/`NY` are east-west/north-south cell counts; `NLFP` is the floodplain layer
count; `RESOLUTION` is regular cell spacing in degrees; and `WEST`, `EAST`,
`SOUTH`, and `NORTH` are map-edge coordinates in degrees. The established
coordinates and north-to-south raster-row convention are unchanged. These are
dataset-specific geometry values, not runoff-grid or simulation-time settings.

`params.txt` is a legacy eight-record representation. Existing TXT-only maps
remain readable. When both files exist, readers use `params.nml` and reject the
pair if any numeric value disagrees. Retained TXT files are compatibility
mirrors, not a second editable source. Legacy Fortran preprocessing tools still
read TXT, so keep it in maps used by those programs. The v5 runtime under
`src_main/` does not read either geometry file.

Regionalization writes cropped geometry as `params.nml`. The existing
`migrate_map_params.py --map-dir MAP --write-legacy PATH` command can write a
TXT compatibility copy from the authoritative metadata; it refuses to replace
an existing conflicting file. `params.toml` is retired and is not read by
maintained tools.

Dataset-specific dimensions, bounds, and spacing remain in each map dataset's metadata. Simulation dimensions belong in `diminfo_<ROFFTAG>.nml`, while the standard input-to-model mapping is `inpmat_<ROFFTAG>.nc` (`binary/inpmat_<ROFFTAG>.bin` is the optional Binary compatibility form). The descriptor includes both model-grid and runoff/input-grid dimensions; the matrix stores their correspondence. Neither dataset-specific dimensions nor runoff-grid settings belong in the common variable definition.

The `filename` column is the canonical filename for the standard NetCDF product. For registered numerical raster products (`binary_map` and `binary_mult`), Binary conversion tools derive the compatibility basename by changing `.nc` to `.bin`; they do not change the recorded dtype, dimensions, variable names, missing/special values, record indexes, or record layout. These record fields describe the existing Binary representation and are retained to generate compatible Binary files and CTLs. Non-raster metadata such as `diminfo_<ROFFTAG>.nml` keeps its real filename and is not converted by this extension rule. The rule describes naming and format choice, not a scientific or numerical change.

Input matrices use one generic registry definition in category 23: `diminfo_<ROFFTAG>.nml` and `inpmat_<ROFFTAG>.nc`; the `ROFFTAG` is selected by the user-facing workflow. This includes the existing `test-1deg` map pair without dedicated tag-specific registry rows. The generated NetCDF matrix keeps variables `inpx`, `inpy`, and `inpa` corresponding to Binary record indexes 1, 2, and 3. A matching Binary compatibility product is named `binary/inpmat_<ROFFTAG>.bin`.

## CSV format and row model

The CSV uses UTF-8, a header row, and one row per logical variable or traceable data product. Multi-variable files such as `nextxy.nc` have one row per variable, with a repeated filename and a per-row record index. When the same variable is available in multiple files, record one row per file. Non-raster tables and source-generated outputs may also be recorded, with their real layout stated rather than forced into `NX,NY`.

### Allocation result tables

The maintained v5 allocation programs write these UTF-8 CSV products directly.
The registry records their filenames and availability; this section is the
authoritative schema and interpretation reference. Readers should use named
columns, tolerate additional optional columns, and preserve the documented
sentinel values. CSV quoting is required for string fields when names contain
commas or quotes. The original allocated observation inventories are input
files and are not part of this output-format migration.

The map-local `s31-txt2meta.sh` and `s32-meta2txt.sh` scripts provide explicit
legacy interchange for metadata tables. They preserve source files, validate
before replacing destinations, and reject reverse conversions that would
discard populated CSV columns not represented by the legacy format.

| File | Header columns | Meaning and established special values |
| --- | --- | --- |
| `GRDC_alloc.csv` | `ID,lat,lon,area_Input,area_CaMa,error,diff,Type,ix1,iy1,ix2,iy2,area1,area2` | CaMa-Flood allocation of GRDC flow gauges. `Type=-9` denotes unallocated; `Type=0–2` is the number of substitute catchments. Unavailable result fields use `-999`. Coordinates are degrees, areas and `diff` are km², `error` is dimensionless, and indices are one-based. |
| `GRanD_river.csv`, `GRanD_small.csv`, `GRanD_error.csv` | `ID,lat,lon,area_CaMa,area_Input,error,diff,ix,iy,cap_mcm,year,damname,rivname` | Separate GRanD allocation categories; `damname` and `rivname` are string fields. In `GRanD_small.csv`, `area_CaMa=-888` and `error=-8` preserve the legacy small-category sentinel. In `GRanD_error.csv`, unmapped result fields use `-999`. The category reflects the existing allocator's area rules, not an independent physical classification. |
| `MLIT_levelgauge.csv` | `ID,lat,lon,area,Type,ix1,iy1,ix2,iy2,elv_outlet,elv_gauge,elv_upst,dst_outlet,dst_upst,upa_outlet` | MLIT level-gauge allocation with outlet/upstream elevations and along-network distances. `Type=-9` denotes unallocated; unavailable values use `-999`. Coordinates are degrees, areas km², elevations metres, distances km, and indices one-based. A valid allocation with no rows is represented by a header-only CSV. |

All output rows retain the producer's established ordering and numeric
precision. A CSV reader must not reinterpret the numeric sentinel codes as
blank values or missing-data markers without a product-specific rule. The
shared and map-local allocation workflow guides link here instead of
duplicating full schema definitions.

Dimensions use symbolic names and Fortran array order where verified, such as `NX,NY`, `NX,NY,NLFP`, or `NX_HIRES,NY_HIRES`. Use `N/A` for non-spatial products and `unknown` when the shape is unresolved. `record_index` and `record_count` summarize positions and counts; `record_layout` adds a concise file-level structure where useful. Text metadata rows do not need a verbose record description when the format is documented elsewhere and no tool consumes it. Blank cells mean “not specified in this inventory,” not zero, dimensionless, or absent. Evidence paths are repository-relative; citations may be URLs.

The column order is intentional. Fields before `usage` are the concise, human-facing inventory; `record_index` and `record_count` appear before `record_layout` for quick scanning. `usage` and the columns to its right are supporting workflow, provenance, and verification notes, and may contain more detail. CSV consumers use column names, so the display order does not define processing order.

### Upstream-inflow Map overlay

The optional scenario product nextxy_inflow.nc is one NetCDF-4 file with
three separate int32(lat,lon) variables in the logical order nextx, nexty,
and upst_mask. It uses the selected Base Map's cell-center coordinates and
dimensions. Positive nextx/nexty indices remain Fortran-style one-based;
original negative endpoint values are preserved on active cells, while
excluded cells and invalid cells have both indices set to -9999. upst_mask
uses -9999 for invalid cells, -3 for other basin groups excluded by
INFLOW_BASINS, -2 for excluded upstream cells, 0 for ordinary active cells,
and positive inflow point IDs. The mode, basin product, Base Map name, and
point metadata are stored in global NetCDF attributes. bifprm is not
rewritten; bifurcation links crossing an excluded area remain a later
runtime-validation limitation.

For high-resolution GrADS CTL output, the generator removes a terminal `_hires` from the registry `name` when writing the variable declaration. The suffix can distinguish high-resolution products in the shared registry, while the shorter GrADS variable name is easier to use in plotting commands. The registry value itself is unchanged.

### Categories and sorting

`category_id` is the first column and numeric sorting key. IDs are organized to follow the map-product workflow where practical: 10–19 cover products distributed by default or produced during regionalization, and 900–999 cover high-resolution products. IDs from 20 onward are being organized as the parameter and auxiliary workflows are inventoried. The scheme remains provisional; IDs group products and are not intrinsic properties of map variables. The table below records current assignments in `map_variables.csv`; it is not a reservation of unassigned IDs.

`sub_id` is a separate functional-role label. It does not encode processing order and must not be combined with `category_id` (for example, as `21A`). The currently approved values are:

| Value | Meaning | Classification evidence |
| --- | --- | --- |
| `A` | Model input: data that the model can read as a Namelist-selected input, including configurable alternatives that are not the standard default. | Confirm both the Namelist field and the runtime reader path; a file's absence from the default setup does not make it supporting data. |
| `B` | Supporting data: map-preparation intermediates, diagnostics, and analysis data not directly read during model execution. | Trace the preprocessing, diagnostic, or analysis use. |
| `C` | Opt-in output: data emitted only when a user explicitly requests an optional output or diagnostic. | Verify the output is gated by an option, argument, or equivalent explicit request; this label does not itself imply runtime use. |

Assign `A`, `B`, or `C` from the model configuration and code paths, not from a filename or producer alone. A product that the model can read through a configurable Namelist input is `A`, even when it is not selected by the standard setup. A product used only by preprocessing, diagnostics, or analysis is `B`; an opt-in output is `C`. If source evidence shows that an existing assignment conflicts with this rule, correct it and record the evidence in the relevant Knowledge Gap. Leave the role blank only when repository evidence is insufficient. Adding another role requires maintainer approval.

| ID | Group / current category labels | Meaning |
| ---: | --- | --- |
| 10 | `default_metadata` | Default map metadata used to describe map geometry. |
| 11 | `default_rivmap` | Core river-network and topography map products. |
| 12 | `default_rivmap_grid` | Derived products on the base map grid. |
| 13 | `default_rivmap_region` | Products created or updated during regional map preparation. |
| 14 | `default_bifurcation` | Bifurcation products in the default preparation workflow. |
| 15 | Unassigned | Input-matrix products use the generic category-23 `<ROFFTAG>` definition. |
| 16 | `default_rivmap_supp` | Supplementary products associated with default map preparation. |
| 20 | Unassigned | No current product uses this ID. |
| 21 | `param_cross-section` | Channel-discharge and cross-section parameter products, including outputs of the `s02` workflow and alternate width products. |
| 22 | `bifurcation` | Standard non-MPI bifurcation parameters and basin-connectivity products. |
| 23 | `input_matrix` | User-configured input-matrix products and paired configuration. |
| 24 | `MPI` / `bifurcation` | MPI-specific basin aggregation and region products. `bifcol_mpi.bin` colors aggregated basin IDs independent of process count; optional `bsncol_mpi-N.bin` colors N computational regions. |
| 25 | `river_map_supplement` | Permanent-water area aggregated for post-processing. |
| 26 | `river_map_supplement` | Optional river-network analysis products, including standard `subbsn.bin` / `subcol.bin` definitions and the named upstream-mask example `upbasin-2569002.bin`. |
| 29 | Unassigned in the current registry | No current row uses this ID. |
| 31 | `dam_reservoir` / `gauge_alloc` | Allocation workflow text products, including dam, flow-gauge, and level-gauge outputs. |
| 41 | `inflow_scheme` | Specialized inflow-boundary map variants. |
| 52 | Unassigned | No current product uses this ID. |
| 62–63 | `river_map_supplement` | Supporting or specialized map products. |
| 81 | Unassigned in the current registry | No current row uses this ID. |
| 99 | `netCDF parameter` | NetCDF parameter product records. |
| 900 | `hires_metadata` | High-resolution area metadata. |
| 901 | `hires_data` | High-resolution map layers. |

The CSV columns begin with `category_id`, `sub_id`, and `workflow_stage`, in that order. `workflow_stage` is a sample/workflow status annotation, not an intrinsic property of a map variable or a statement of runtime necessity. The maintainer updates this column manually for review. Codex and other AI agents must preserve its values and must not infer or change `default` from file presence; report suggested status changes to the maintainer instead. Keep all rows for a multi-variable file consistent when the maintainer updates them. This field is not source provenance: record global defaults and regional derivation in `generation_or_processing`.

### NetCDF variable name aliases

For NetCDF reads, `name` is the canonical internal variable name. `alt_name` lists optional registered aliases, separated by semicolons and ordered by preference. Readers select an exact canonical name first, then a normalized canonical name, then normalized aliases in listed order. Normalization folds ASCII uppercase letters to lowercase and removes ASCII spaces, hyphens, underscores, and periods only. It does not perform fuzzy matching, transliteration, or typo correction. Alias matching is scoped to the registered product filename, including `<HIRES>`, `<AREA>`, and `<ROFFTAG>` patterns. If actual NetCDF names normalize ambiguously or a registered alias belongs to multiple logical variables for that product, readers report an error instead of guessing. Missing variables report the registered aliases and available names.

Aliases affect reads only. Maintained writers continue to emit the canonical `name`, and alias resolution does not change variable type, dimensions, order, values, fill/missing conventions, or scientific meaning. The registry is read at runtime (once per process), so alias-table edits do not require recompilation; restart a running process to load an updated registry. In Fortran, the configured physical path is opened as supplied by the namelist, while each reader passes the expected logical product key (for example `rivwth.nc` or `inpmat_<ROFFTAG>.nc`) and standard variable name to the registry resolver. Renaming a physical file therefore does not change which product's aliases are considered. The resolver returns a NetCDF variable ID; for optional variables, `NF90_ENOTVAR` denotes absence. The file-level `bifprm.nc` descriptor does not define aliases for its internal fields, so its internal names use standard-name exact/normalized matching unless variable-level rows are added with reviewed evidence.

Sort rows by ascending numeric `category_id`, then `filename` (case-insensitive), then numeric `record_index` with blank indices last. For the human-facing columns, prefer concise labels and structures; put extended provenance and verification notes in the fields from `usage` onward. Preserve all evidence and verification-status fields during recategorization. Use the functional descriptions and evidence to select a group; do not classify from a filename alone. Treat `workflow_stage` as a temporary sample/workflow-status annotation; never use it to define the product or general workflow.

### Columns

| Column | Meaning |
| --- | --- |
| `category_id` | Provisional numeric grouping/sort key from the table above; it is the first CSV column and may be revised as the inventory develops. |
| `sub_id` | Functional role independent of `category_id`: `A` for model-execution inputs, including configurable alternatives; `B` for preparation intermediates, diagnostics, and analysis data; `C` for outputs emitted only on explicit request; blank when evidence is insufficient. `C` describes output selection, not runtime requirement. Verify actual read/write paths and preserve maintainer assignments pending review of conflicts. |
| `workflow_stage` | Provisional sample/workflow status immediately after `sub_id`. `default` means the matching product file is present in the current Mekong sample; it does not mean the product is required by the standard simulation or distributed in every map. Blank means no status is confirmed. Keep all rows for a multi-variable file consistent. |
| `category` | Descriptive product subgroup within the broad functional group identified by `category_id`. |
| `product_kind` | One of five data-product classes: `binary_map` for one 2-D map variable; `binary_mult` for a binary file containing multiple variable arrays or a 3-D/multilayer array; `text_meta` for descriptive metadata/configuration text; `text_table` for tabular text such as station records; or `netcdf` for a NetCDF product. NetCDF products may use one row per internal variable, with symbolic dimensions in CDL order, or one file-level descriptor when detailed schema is documented elsewhere. For a file-level descriptor, use `dtype=NetCDF`, `dimensions=N/A`, and `netcdf_variable=not_applicable`. Repeat the file-level kind on every variable row for that file when using variable-level rows. The `dtype` column records each variable's actual storage type or encoding, or `NetCDF` for a file-level descriptor. |
| `filename` | Canonical standard NetCDF filename for raster products, or the actual filename for non-NetCDF products; it may be a pattern such as `<HIRES>/<AREA>.catmxy.nc` or `inpmat_<ROFFTAG>.nc`. Numerical Binary compatibility names are derived by changing `.nc` to `.bin`; text metadata paths are retained. |
| `name` | One variable's short name for GrADS or the corresponding product field. Keep one name per row; represent a multi-variable file with one row per variable and repeat `filename`. Do not put slash-separated names in this column. |
| `alt_name` | Optional semicolon-separated NetCDF read aliases, in preference order. Blank means no aliases are registered. Names are matched only for the row's product and use the normalization and ambiguity rules above. |
| `long_name` | Concise English label proposed for human and future NetCDF use. Blank when semantics are unresolved. |
| `physical_description` | Concise physical or functional meaning, with only essential assumptions or uncertainty. Put code legends in `special_values`, provenance in `generation_or_processing`, and file structure in `record_layout`; do not repeat those details here. Do not infer meaning from a filename alone. |
| `units` | Verified or proposed unit string. Blank does not imply dimensionless. |
| `dtype` | Data type or encoding, using the compact values present in the registry, such as `int8`, `int16`, `int32`, `float32`, `text`, `CSV`, `NetCDF`, or `unknown`. |
| `dimensions` | Symbolic array shape such as `NX,NY`, `NX,NY,NLFP`, `NX_HIRES,NY_HIRES`, or NetCDF `path` / `layer,path`; use `N/A` for non-spatial products and `unknown` when unresolved. Do not hardcode one map's concrete dimensions here. |
| `record_index` | One-based record or variable-block index for this row. For input matrices, the order is `inpx`, `inpy`, `inpa`; each block contains `INPN` levels. Blank when no position is established or needed. |
| `record_count` | Total records/variable blocks in the file (for example, `2` for `nextxy.bin`, `3` for an input matrix, or `NLFP` for `fldhgt`). |
| `record_layout` | Concise file-level record/block arrangement. The CTL generator parses recognized layered (`fldhgt`) and input-matrix layouts; ordinary per-variable records are ordered by `record_index`. Keep text-metadata layouts brief or blank when no current tool consumes them; document detailed text formats in their component documentation. |
| `missing_value` | One numeric sentinel stored in the original binary variable. Blank means the stored sentinel is not established; it does not mean that the data are known to have no missing value. This field records current binary data, not an automatic NetCDF `_FillValue`/`missing_value` policy. |
| `special_values` | Human-readable meanings for other meaningful codes, such as river mouths, boundary outlets, sinks, and categorical values. Do not repeat the missing sentinel here or treat these codes as missing. |
| `usage` | Short workflow role, such as runtime input, preprocessing input/output, visualization, or analysis. |
| `runtime_requirement` | Whether runtime use is core, feature-conditional, MPI-conditional, preprocessing-only, or unknown. |
| `distribution_status` | Intended distribution/generation role; see controlled values below. |
| `sample_availability` | Package evidence only: semicolon-separated inspected map tags (`glb_15min`, `conus_06min`, `mekong_15min`, `tej_01min`, `data`), `not_found_in_inspected_v4.30_map_package`, or unknown. This is independent of distribution status. |
| `generation_or_processing` | Original provenance, in-repository producer/transformer, or explicit statement that it was not found. Regional extraction is not original global generation. |
| `model_reader` | Verified model read routine and source path; blank where not traced. |
| `netcdf_variable` | Existing model-reader container and variable lookup, if any; not a proposed final NetCDF grouping. |
| `verification_status` | Controlled confidence state (below). |
| `evidence_ref` | Source, manual, package observation, maintainer confirmation, or citation supporting the row. |

### Controlled statuses

- `standard_distributed_core`: core river-network/topography dataset product described as supplied in standard map packages. Check the selected archive; this does not assert that every release or map tag contains every file.
- `standard_distributed_support`: standard supporting product distributed with map datasets but not a core runtime river-network/topography layer. The selected map archive still determines whether a particular product is present.
- `map_specific_user_generated`: channel parameters intended to be generated or checked for a target map. Some packages include prepared examples.
- `optional_or_auxiliary`: ancillary, specialized, derived, analysis, or workflow products; not implied to be standard runtime requirements.
- `source_only_generated`: traceable source output not found in the inspected v4.30 map packages.
- `package_example_or_specialized`: observed package product whose distribution as a general standard is not established.

`verification_status` values in this draft are `verified_source_and_sample`, `verified_source`, `maintainer_confirmed`, `package_observed`, and `provisional_semantics`. `verified_source_and_sample` means the source-derived definition and sample presence have both been checked; it does not mean scientific suitability or correctness has been validated. `maintainer_confirmed` records a maintainer-provided definition that the inspected source only passes through or does not establish independently; it does not imply scientific validation. The `workflow_stage` field separately records the current sample status described above. `provisional_semantics` means product presence or structure may be known while producer, meaning, format, or use remains unresolved. Blank/unknown semantic fields remain intentionally unresolved.

Optional subbasin analysis examples use parameter-independent `subbsn-sample.bin` and `subcol-sample.bin` filenames. Both `a02-sample_subbasin.sh` examples supply explicit output paths and editable example thresholds of 30,000 and 5,000 km2; the second stage preserves Stage 1 IDs and assigns additional IDs only to previously unassigned network cells. The map-local README records sample thresholds and provenance rather than encoding them in filenames or registering separate standard-variable rows. The reusable CLI also permits arbitrary explicit paths, including generic `subbsn.bin` / `subcol.bin`; without paths it writes parameter-labeled `analysis_subbsn_*.bin` / `analysis_subcol_*.bin`. The station wrapper retains `upbasin-<GRDC_ID>.bin` (Mekong: `upbasin-2569002.bin`). The two subbasin sample filenames are variants of the standard definitions, selected in the s90 Shell settings via `--reference-binary subbsn.bin` / `subcol.bin`; automatic CTL discovery does not register or infer these variants. Other registered sample products are unchanged. Logical variable names remain `subbsn`, `subcol`, and `upbasin`. These are optional analysis products, not runtime inputs.

The fields deliberately separate two questions: `distribution_status` describes the product's role in the workflow, while `sample_availability` records where it was actually observed. Package observations do not prove universal distribution. A source program that writes a file does not establish that a corresponding product is shipped. These distinctions should be preserved when adding entries.

The v5 bifurcation workflow distinguishes regular supporting output from optional diagnostics. `bifcol.bin` is generated on every standard run because it is routinely used to visualize the merged basin map. With `check_map`, `param_bif_set_params` writes `check_bif_dphwth.bin` (float32 records `bifdph`, then `bifwth`), and `param_bif_set_basin` writes `check_bif_bsnmod.bin` (int32 records `bifmod`, then `bpoint`). Each diagnostic file has two `NX × NY` direct-access records and is not a model runtime input. The corresponding registry rows use `sub_id=C` to mark these outputs as opt-in: the programs emit them only when `check_map` is requested. This is distinct from `runtime_requirement`, which records whether a product is consumed during model execution. The v5 basin utility no longer writes separate `bifmod.bin` and `bpoint.bin`; those names belong to the unchanged v4 workflow. The legacy v4 `set_bifparam.F90` continues to write `bifdph.bin`, while v5 does not create or replace it. `biftag.bin` is excluded from the v5 product registry; any package or legacy occurrences remain untouched. The registry uses two variable rows per multi-record diagnostic file, preserving record indexes and order.

The registry contains one MPI-region variable definition, `mpireg.bin` / `mpireg`
(Int32, NX,NY, one record, missing -9999). Positive numbered standard files
`mpireg-N.bin` reuse it in the Binary-to-NetCDF s01/s02 workflow; N names the
process count, never the array dimensions or inferred values. The Mekong 4/8/16
examples, generation/reader provenance, validation rules and CTL reference
support are described in the [format conversion guide](../map/tools/script_format_conv/README.md#standard-numbered-mpi-region-maps).
No other variable receives an automatic numbered-name rule. Explicit
`--reference-binary` still requires an exact registered key; `mpireg-N.bin`
is not itself a reference key. Workflow stage and common scientific metadata
are retained from the former numbered rows.

The v5 MPI basin-aggregation step writes `bifcol_mpi.bin`, a visualization of the MPI-aggregated basin IDs. It is created by `param_mpi_set_basin` independently of the requested region count N; its colors may vary with `normal` versus `MaxMPI` aggregation mode. The subsequent partition step writes one persistent model input, `mpireg-N.bin`, for each configured count. Each is a single int32 `NX × NY` direct-access record; `-9999` marks cells outside an assigned MPI region. No unnumbered `mpireg.bin` alias is written. The standalone `analysis_mpi_region_color` reads a selected `mpireg-N.bin` and `params.txt`, then writes a one-record int32 `NX × NY` `bsncol_mpi-N.bin` display-color map for its region IDs. Its `-9999` cells are outside assigned regions; values 1–10 are visualization indices, not MPI rank IDs. This optional non-runtime utility is run manually for any existing numbered partition; the x01 wrapper does not invoke it. The v5 serial and MPI preprocessing consumers use authoritative `bifprm.csv`. The simulation reader accepts CSV and legacy TXT in standard builds, and also accepts the equivalent `<MAPDIR>/bifprm.nc` in NetCDF-enabled builds. NetCDF is a representation of the finalized CSV, not a separately calculated table. The visible `bifbsn_mpi.tmp` is an intermediate basin-group raster removed after partition generation and is not a registry product. The registry distinguishes `bifcol_mpi.bin` (MPI-aggregated basins, independent of N) from `bsncol_mpi-N.bin` (optional visualization of the N-region map). The v5 registry does not catalog v4-only products such as separate `bifbsn_mpi.bin`, `bifmod_mpi.bin`, `bpoint_mpi.bin`, `bifprm_mpi.txt`, or `bifprm-<N>.txt`. The unchanged historical implementations remain under `map/src/`.

With the explicit `check_map` argument, the v5 `param_mpi_set_basin` writes `check_bif_bsnmod_mpi.bin` before assigning individual MPI regions. It contains two int32 `NX × NY` direct-access records: `bifmod_mpi` (record 1) classifies original basin cells as unchanged (`0`), absorbed (`1`), or expanded by merging (`2`); `bpoint_mpi` (record 2) classifies both endpoints of original inter-basin pathways that remain between aggregated basins (`1`), were incorporated as a floodplain path (`2`), or as a river-channel path (`3`). Both records use `-9999` for not-applicable cells. The output is optional, not required for model execution, and is not created or overwritten without `check_map`. Its classifications can change with the `normal` versus `MaxMPI` aggregation mode, but not with the later MPI region count. This pre-partition aggregation diagnostic is distinct from `analysis_check_mpi_bifurcation`, which evaluates pathway connectivity for a selected `mpireg-N.bin`; that report depends on the partition. The standalone analysis wrapper can optionally write a dropped-path CSV.

## Bifurcation parameter tables

The maintained v5 parameter workflow reads `bifori.csv`, a named-column FLOW source table with one path per data row and no leading count record. Required columns are `path_id,ix,iy,jx,jy,length,elevtn,riv_width,start_lat,start_lon`; optional overland widths are named consecutively `ovl_width_1...ovl_width_N`, and additional named columns are passed through by regional cropping. `BIF_OVL_LAYER` specifies the number of overland width fields selected during Map generation; it excludes `riv_width`. Thus `BIF_OVL_LAYER=5` selects `riv_width` plus `ovl_width_1...ovl_width_5`, and `BIF_OVL_LAYER=0` retains channel bifurcation only. The migrated Mekong sample has 687 paths and 21 total width fields. Its original `bifori.txt` is retained unchanged as legacy reference data, but maintained v5 Python readers require `bifori.csv` and do not fall back to TXT. FLOW owns production of this source format; this repository migration does not alter FLOW or convert other external map datasets.

The v5 parameter workflow writes `bifprm.csv` from `bifori.csv` after applying the configured `BIF_OVL_LAYER` source-field selection and existing parameter calculations. It preserves the existing retained row order; the standard generator has no separate path sort. `pth_id` is a consecutive one-based row index for that particular map configuration, not a permanent global path ID. Match paths across configurations by `(ix,iy,jx,jy)`. `start_lat/start_lon` retain the pathway-source coordinates; `end_lon/end_lat` come from the unit-catchment outlet-coordinate records 1/2 of `lonlat.bin` at `(jx,jy)`. The four geographic coordinate columns are written to three decimal places (0.001°). The legacy `bifori.txt` sample header labels its final coordinate pair `(lon,lat)`, while the legacy reader assigned those values as `(lat,lon)`. The explicit `start_lat/start_lon` columns in `bifori.csv` preserve the established data interpretation without the ambiguous header. The basin identifiers `ibsn/jbsn` are stored in ascending numeric order, not as directional endpoint labels. `<MAPDIR>/bifprm.csv` is the authoritative parameter table. Its `riv_width` field is the river-channel bifurcation width; consecutive `ovl_width_1...ovl_width_N` fields are overland widths only. The channel width is not overland layer zero. Additional unknown diagnostic columns may be ignored by scientific readers.

The independent `map/tools/code/convert_bifprm_csv_to_netcdf.py` converts the finalized CSV without filtering, recalculation, or reordering. The s02 workflow writes `<MAPDIR>/bifprm.nc`, the standard NetCDF-4 representation of the authoritative `<MAPDIR>/bifprm.csv`: it contains the same pathway IDs, endpoint coordinates, and scientific parameters. Per-path variables, including `riv_width(path)`, use the `path` dimension; `ovl_width(layer,path)` contains overland layers only. The `layer` dimension is omitted when there are no overland layers, while `riv_width(path)` remains required. Numeric variables are int32 or float32 and use shuffle/deflate level 3. At the model I/O boundary, `riv_width` maps to internal `PTH_WTH(:,1)` and `ovl_width` layers map to `PTH_WTH(:,2:)`; the internal first layer is channel and subsequent layers are overland. Map generation selects the number of overland layers with `BIF_OVL_LAYER`, and `CPTHOUT` selects the resulting bifurcation parameter file. The model reads every layer in that file; no separate run-time layer limit is specified. To run with fewer overland layers, generate a matching `bifprm` product and select it through `CPTHOUT`. The model simulation reader accepts the authoritative CSV, the equivalent NetCDF table in a NetCDF-enabled build, and legacy `bifprm.txt`. The legacy v4 map-preparation tools remain unchanged.

## Maintenance rules

When changing a map reader, writer, producer, or map-related model interface:

1. Search for the product in the source tree and inspect its actual inputs, outputs, types, records, and dimensions.
2. Update this CSV for introduced, changed, or removed products. Keep package distribution, package sample availability, and user-generated/derived status distinct.
3. Mark unresolved semantics or layouts as provisional; do not fill gaps by guessing from filenames.
4. Update the responsible module README for workflows or assumptions a human user needs. Keep detailed variable metadata in the CSV rather than copying the entire inventory into README files.
5. Check `map/README.md` and `docs/map_data_inventory.md` for references that became inaccurate. Run the CSV parser and verify changed links.

The CSV is an evolving source-linked inventory. Category 11 now has the machine-readable record metadata used by the initial CTL and NetCDF tools. Other categories remain an inventory, not a promise that every field is complete enough for conversion. Dataset-specific byte order, row orientation, sentinel values, coordinate interpretation, and file paths belong in a separate dataset config, not the shared variable rows.

## Development/test repository sample

Migration note: source_reader entries beginning with src/ cite the historical v4 readers now preserved under legacy/src/. Current model development is under src_main/; this cleanup does not reinterpret registry values or change workflow_stage.

`map/mekong_15min/` is the official GitHub development/test sample. Its regionalization scripts are maintainer-operated sample-preparation tools used to create or update this distributed sample from source data supplied separately in CaMa-Flood distribution packages. They are not automated tests and do not run in GitHub Actions. Sample inclusion does not establish scientific validation or production suitability. The sample includes the 1-minute high-resolution subdirectory and prepared channel, input-matrix, bifurcation, auxiliary, and MPI-preparation products. Its dimensions and geometry are dataset-specific (`NX=80`, `NY=120`, `NLFP=10`, 0.25°, 90–110°E, 5–35°N); they do not define the general map format.

GitHub-only validation checks the tracked sample's geometry, registered binary types/layout sizes, and base/high-resolution inventory with `map/tests/validate_mekong_sample.py`. `map/tools/tests/test_mekong_ctl_integration.py` invokes the CTL wrapper using a temporary copy of sample inputs, so it never regenerates the tracked CTLs. The Python generator has separate synthetic unit tests. GitHub Actions runs these checks without the distribution package or a model simulation. These checks validate the sample files and CTL metadata/layout consistency, not the river network's scientific correctness.

The package-preparation workflow copies the source archive into the user package, so the tracked `map/mekong_15min/` directory is inherited once; it must not be copied into a second package location.

## Common binary conventions

The current model binary readers use unformatted, direct-access records of `4 × NX × NY` bytes. `JPIM` is a signed 4-byte integer and `JPRM` is a 4-byte real; these are the kinds used by the inventoried map fields. `JPRB` is switchable: 4-byte under `SinglePrec_CMF`, otherwise 8-byte. Arrays are shaped `(NX,NY)` in Fortran, so x is the first and fastest-varying index. Multi-variable/profile files place each field or profile layer in its own record.

- `nextxy.bin`: record 1 is `nextx`; record 2 is `nexty`; each is an `NX × NY` signed int32 array.
- Scalar real files: one `NX × NY` float32 record.
- `fldhgt.bin`: records 1 through `NLFP`, one `NX × NY` float32 profile layer per record.
- `nextx` and `nexty` use Fortran-style 1-based grid indices: positive `nextx` values are 1 through `NX`; positive `nexty` values are 1 through `NY`. Preserve those indices in any conversion. The reference package contains `-9` (river mouth), `-10` (inland termination), and `-9999` (ocean/undefined), as described in the v4.20 manual; runtime sequence construction treats negative non-missing x codes as endpoints.
- The inspected package stores `-9999` in real map cells outside the network. Model constants also include `RMIS=1.E20`, which is not automatically substituted for the binary sentinel by the map reader.

Byte order and row orientation are dataset properties, not properties of a variable. The inspected `glb_15min` CTLs specify `little_endian` and `yrev`; the model's `LMAPEND` controls byte conversion and defaults to false. `params.txt` does not encode either setting. Do not assume every regional or future dataset shares the reference package's binary byte order or orientation.

## Current map tools and model reader contract

The current shared map utilities are under `map/tools/`. `map/tools/code/generate_ctl.py` reads registered binary products from this CSV and combines their variable-level metadata with authoritative `params.nml` (or a temporary legacy `params.txt`) or high-resolution `location.csv` (legacy Binary `location.txt` at the conversion boundary). The category-11 core runtime products are `nextxy.bin`, `ctmare.bin`, `elevtn.bin`, `nxtdst.bin`, `rivlen.bin`, and `fldhgt.bin`; category IDs describe workflow order and are not a file-selection API for every utility.

The CaMa-Flood v4 reader contract is verified in `src/cmf_ctrl_maps_mod.F90`:

- `READ_MAP_CDF` reads `nextx`, `nexty`, `lon`, and `lat` from the `CRIVCLINC` file.
- `READ_TOPO_CDF` reads `ctmare`, `elevtn`, `nxtdst`, `rivlen`, and `fldhgt` from that same file.
- Horizontal variables have Fortran array bounds `(NX,NY)`; `fldhgt` is read one layer at a time into `(NX,NY)` for each `1..NLFP`. This describes the model reader interface, not a binary-to-NetCDF converter layout.
- The 1-D `lon` and `lat` coordinate variables are required by `READ_MAP_CDF`; coordinates are cell centers derived from the dataset bounds in `params.txt`.

The current CTL generator follows the legacy `little_endian` and `yrev` convention and reads geometry from the target map directory. The inspected `glb_15min` CTLs and Mekong sample are reference evidence; byte order and row orientation remain dataset properties and must not be generalized without evidence.

The v5 model now supports individual-file Binary/NetCDF inputs in addition to the legacy consolidated NetCDF reader. `map/tools/code/convert_map_binary_to_netcdf.py` converts supported registered raster files, using the existing `dtype`, `dimensions`, `record_index`, `record_count`, and metadata fields. This implementation establishes a practical individual-file convention for the supported v5 map inputs; it does not define a replacement for legacy consolidated containers or a universal conversion contract for every optional map product.

## Confirmed facts and proposed attributes

The model names in the CSV are established variable names. English `long_name` text and some unit strings are proposed conventions, distinct from attributes verified in existing binary maps. The existing CTLs often have generic labels/titles; they are not an authoritative semantic dictionary. No CF `standard_name` is added where no applicable name has been verified.

- The maintainer confirmed that `elevtn` uses the EGM96 vertical datum; this fact is currently stated in its `physical_description` and evidence, because the CSV has no dedicated `vertical_datum` column. Elevation units are metres.
- `rivman` is the river-channel Manning roughness coefficient. The maintainer previously stated its SI dimensional unit as `s m-1/3`; the current inventory task explicitly directs that the CSV `units` cell remain blank. The field is intentionally blank and does not mean dimensionless. That blank is deliberate and does not mean dimensionless; do not auto-fill it without a revised maintainer decision.
- Core network/topography inputs `nextxy`, `ctmare`, `elevtn`, `nxtdst`, `rivlen`, and `fldhgt` are provided in the standard distributed map package.
- Channel parameters `rivwth`, `rivhgt`, and `rivman` are intended to be generated or checked by users for the target map with tools under `map/src/src_param/`, rather than assumed to be universal inputs. The v4.30 `glb_15min` package contains precomputed copies; this does not make them guaranteed standard files for every map.
- The original global maps were developed in Yamazaki Laboratory. The public methodological overview is [Yamazaki et al. (2011)](https://doi.org/10.1029/2010WR009726). Detailed original production procedures are not public. Repository regional extraction programs are not the original global-map generators.

## Metadata and configuration files

These file types have different scopes. Their structures below are verified from the v4.30 reference examples and repository readers/writers; numeric example values in a particular map must not be mistaken for common definitions.

### Legacy `params.txt` — map-dataset geometry

The inspected format has one formatted value per record, often followed by a comment:

| Record | Field | Meaning | Units/scope |
| --- | --- | --- | --- |
| 1 | `NX` | Map columns | count; dataset-specific |
| 2 | `NY` | Map rows | count; dataset-specific |
| 3 | `NLFP` | Floodplain profile layers | count; dataset-specific |
| 4 | `GSIZE` | Regular map-grid spacing | degrees in the inspected geographic maps; dataset-specific |
| 5 | `WEST` | Western map edge | degrees in inspected geographic maps |
| 6 | `EAST` | Eastern map edge | degrees in inspected geographic maps |
| 7 | `SOUTH` | Southern map edge | degrees in inspected geographic maps |
| 8 | `NORTH` | Northern map edge | degrees in inspected geographic maps |

This eight-record format is the legacy representation of map-dataset geometry, not a simulation namelist. Current v5 tools use the `params.nml` schema documented above and retain TXT-only input compatibility. If both files exist, they must agree numerically. Older Fortran and map-local workflows still read TXT, so the compatibility copy remains in affected datasets; `s09-write_ctl.sh` can generate `binary/params.txt` from the authoritative root metadata. The standard model map reader does not open either geometry file; model array dimensions come from configured dimensions/`diminfo`.

For a regular geographic grid, cell-center coordinates are longitude = `WEST + (i - 0.5) × GSIZE` and latitude = `NORTH - (j - 0.5) × GSIZE`. The inspected `glb_15min` values are 1440 × 720, 10 layers, 0.25°, and global; those values belong only to that reference dataset.

### `mapdim.txt` — external map-generation parameter

The package example contains three records: `NX`, `NY`, and `NLFP`. The maintainer confirmed that external algorithms use this auxiliary parameter file when generating fundamental river-network maps such as `nextxy`. CaMa-Flood simulation code does not read it. Its dimensions overlap with records 1–3 of `params.txt`, but it serves the external generation workflow and does not replace the richer map geometry file.

The external algorithm's source is not included in this repository. The repository therefore has no in-tree reader/writer for this file; the distributed map package is the reference for its observed three-record representation.

### `diminfo_<ROFFTAG>.nml` — Simulation dimension information

The maintained v5 dimension descriptor is a native Fortran Namelist with
exactly two groups, in the order `&DIMINFO` then `&INPUTDIM`:

```fortran
&DIMINFO
  ! CaMa-Flood model grid
  NX    = 40
  NY    = 32
  NLFP  = 10
  WEST  = 3.0
  EAST  = 13.0
  NORTH = 53.0
  SOUTH = 45.0
/

&INPUTDIM
  ! Runoff input grid and mapping
  INPMAT_FILE = 'inpmat_event.nc'
  NXIN    = 111
  NYIN    = 91
  INPN    = 30
  WESTIN  = 5.6
  EASTIN  = 10.0
  NORTHIN = 52.9
  SOUTHIN = 49.5
  OLATIN  = 'NtoS'
/
```

| Group | Field | Type | Meaning |
| --- | --- | --- | --- |
| DIMINFO | `NX`, `NY` | integer | CaMa-Flood model-grid dimensions, east-west and north-south |
| DIMINFO | `NLFP` | integer | Floodplain layer count |
| DIMINFO | `WEST`, `EAST`, `NORTH`, `SOUTH` | real | Model-grid outer edges in degrees |
| INPUTDIM | `INPMAT_FILE` | character | Paired input-matrix filename; descriptive only |
| INPUTDIM | `NXIN`, `NYIN` | integer | Runoff/input-grid dimensions |
| INPUTDIM | `INPN` | integer | Maximum input-grid contributors per model cell |
| INPUTDIM | `WESTIN`, `EASTIN`, `NORTHIN`, `SOUTHIN` | real | Runoff input-grid outer edges in degrees |
| INPUTDIM | `OLATIN` | character | Input-grid latitude row order: `NtoS` or `StoN` |

The `IN` suffix denotes input-grid properties. Bounds are geographic outer
edges, not first/last cell centers. `OLATIN` records the order used to build the
matrix. These coordinates document the input grid; runtime mapping continues
to use stored `inpx`, `inpy`, and `inpa` values without a new transformation.
`ROFFTAG` identifies the runoff mapping configuration; `HIRES_TAG`
independently selects high-resolution lookup data such as `1min` or `15sec`.

`INPMAT_FILE` does not override the independently configured `inpmat_file` or
`CINPMAT` path. The mapping matrix remains separate. Its variables/records are
`INPN` x-index levels, `INPN` y-index levels, and `INPN` float32 overlap-area
levels, each covering `NX × NY`. `params.nml` describes the base map geometry;
`diminfo_<ROFFTAG>.nml` combines those destination dimensions/bounds with the
runoff-grid mapping shape.

Both runtime readers use native Fortran Namelist input. The model
initialization path `NDIMTIME/CDIMINFO` populates the global simulation
dimensions. Separately, the per-input path `input_conf_class` →
`get_inpmat_index` → `load_inpmat_files` → `read_inpmat_diminfo` reads each
configured `diminfo_file`, checks `NX, NY, NLFP` against the model shape, and
stores `NXIN`, `NYIN`, and `INPN` with that input mapping. They may point to
the same file but are independent interfaces. `INPMAT_FILE` is not used to
select the matrix; each interface retains its established explicit path.

Python tools read and write the same two-group schema through the shared
`f90nml` dependency and `map/tools/code/map_metadata.py`. Parameter input-matrix
generation is the authoritative producer because it has the actual input-grid
edges and row order. The `txt2meta` converter intentionally excludes DIMINFO:
the legacy positional TXT form does not contain the input-grid provenance
required by `&INPUTDIM`. Regenerate it with `s01-inpmat_default.sh` or the
appropriate configured Parameter wrapper; do not infer these fields from the
model grid. The reverse `meta2txt` conversion emits the legacy fields needed by
v4, but that format cannot represent input-grid bounds/order. Maintained v5
readers require the new two-group schema and do not accept the former
single-group Namelist.

### GrADS `.ctl` files — binary visualization metadata

CTL files are read by GrADS to describe a binary dataset. The CaMa-Flood binary model readers inspected here do not read them.

- Structural interpretation fields include `dset`, `xdef`/`ydef`, `zdef`, `vars` and record order, and storage `options` such as `little_endian` and `yrev`.
- `undef` tells GrADS which value to treat as missing. The generator reads the numeric `missing_value` column. For a blank field it uses a type-specific provisional fallback and reports the affected file; this does not update the registry or confirm that fallback scientifically.
- `title`, variable names, and comments/descriptions are descriptive. They do not establish correct physical meaning or units. The inspected package uses the generic title `Flow Direction` even for scalar variables, and has `rivman.bin` without a same-directory `rivman.ctl`.

The CSV supplies variable names, proposed long names/units, data types, symbolic dimensions, the numeric stored `missing_value`, descriptive `special_values`, and binary record layouts. `special_values` remain in the registry; the generator does not append them to CTL variable descriptions. Dataset geometry is read from `params.nml` (or a TXT-only legacy `params.txt`) for base-map files and from the selected high-resolution directory's `location.csv` for its files. The tile inventory uses ordered columns `iarea,carea,west,east,south,north,nx,ny,csize`; each row is one tile, so no count field is stored. Aligned CSV padding is stripped by readers. Missing geographical tiles are not inferred or synthesized. Neither geometry inventory is duplicated in the variable registry.

The legacy `wrte_ctl_map.F90` and `wrte_ctl_hires.F90` writers both emit `options yrev little_endian`; both start `xdef` and `ydef` at the southwest cell center (`west + spacing/2`, `south + spacing/2`). `yrev` accounts for the north-to-south row order of the Fortran direct-access arrays. The v5 generator follows this established convention for current CaMa-Flood workflow products and does not detect other byte orders or row conventions.

For blank `missing_value` entries, the v5 generator uses provisional CTL-only defaults: `float32=-9999`, `int32=-9999`, `int16=-9999`, and `int8=-9`. It prints a warning per affected binary and includes a fallback count in the summary. Explicit numeric values must be finite, integral for integer types, and in range for the declared signed storage type. Logical variables in the same binary must resolve to the same missing value; otherwise CTL generation skips the incompatible file. A default is a practical visualization assumption, not a verified binary convention; fill known values into the registry only after verification.

GrADS' documented `-1,40` non-float formats include 1-byte unsigned chars (`-1,40,1`), 2-byte unsigned (`-1,40,2`), 2-byte signed (`-1,40,2,-1`), and 4-byte integers (`-1,40,4`). No signed 1-byte format is documented in the referenced variable-format table. CaMa-Flood `int8` files are signed, so CTLs use the unsigned-byte reader and convert a signed missing sentinel such as `-9` to its byte value `247` in `undef`. Binary bytes are not changed. This allows GrADS to mask that byte value but means other negative `int8` codes are displayed as unsigned values (for example, `-1` appears as `255`); use a signed-aware reader for their original scientific code values. See [GrADS Variable Formats](https://sources.debian.org/data/main/g/grads/3%3A2.2.1-1/doc/variableformats.html) and [GrADS Data Descriptor File: non-float data](https://sources.debian.org/data/main/g/grads/2%3A2.0.2-3/doc/descriptorfile.html#VARS).

The current `map/tools/code/generate_ctl.py` reads the common CSV, scans only the selected directory, validates supported layouts and binary sizes, and writes CTLs beside supported binaries. For standard high-resolution NetCDF files it reads `location.csv`; each data row gives `iarea`, `carea`, bounds, `nx`, `ny`, and `csize`, and `<AREA>` in a registry path is matched to `carea`. When explicitly invoked on a legacy Binary directory it may read the retained `location.txt` descriptor. It recognizes the layered `fldhgt` layout, input-matrix blocks, and independent per-variable records. It applies per-type defaults with warnings for blank sentinels and rejects conflicting resolved missing values across logical variables in a file.

## Channel-parameter generation workflow

The repository provides tools for deriving channel geometry for a target map. They are separate from the distributed core river-network maps.

1. **Runoff sample:** the repository tracks `map/data/ELSE_GPCC_clm-1981-2010.nc`, a 360 x 180, single-record NetCDF runoff field in mm/s. The legacy one-record float32 Binary file (`.one`) is retained for explicit compatibility testing. The source CTL comment calls the field a "daily runoff climatology," while the standard workflow uses it as annual-mean runoff; this is an existing metadata inconsistency. The package manual identifies ELSE_GPCC (Kim et al., 2009). The maintainer directed that these samples be tracked for reproducible channel-tool testing; upstream terms for other ELSE_GPCC products or derivatives have not been established.
2. **Annual mean discharge:** the v5 [`s02-channel_params.sh`](../map/tools/script_params/README.md) runs `param_channel_calc_outclm` with NetCDF runoff and input-matrix interpolation by default. The Python program uses the runoff grid metadata and existing standard input matrix, maps runoff to map catchments, and accumulates flow downstream using `nextxy` and cell area. It writes/replaces `outclm.nc`, a NetCDF mean discharge product in m³/s. `--runoff-binary`, `--interp-near`, and `--map-binary` explicitly select supported legacy modes.
3. **Empirical channel parameters:** the v5 script passes its required coefficients and minima to `param_channel_calc_rivwth`. The formulas are `H = max(HMIN, HC × Q̄^HP + HO)` and `W = max(WMIN, WC × Q̄^WP + WO)`, where `Q̄` is mean discharge. The standard wrapper values are `HC=0.1`, `HP=0.50`, `HO=0`, `HMIN=1`, `WC=2.50`, `WP=0.60`, `WO=0`, and `WMIN=5`; they are preserved from the legacy sample workflow, not universal constants or executable defaults. The program writes/replaces NetCDF `rivhgt.nc`, `rivwth.nc`, `rivman.nc`, and `rivhgt_inf.nc`. It assigns `rivman=0.03` on network cells and `-9999` elsewhere. The standard NetCDF path also writes supplementary `rivpar.nc`; `--no-rivpar-netcdf` suppresses it.
4. **MERIT Hydro width merge:** v5 `param_channel_set_merit_width` reads power-law `rivwth.nc`, MERIT Hydro width `width.nc`, and `nextxy.nc`, then writes the separately named `rivwth_merit.nc`. It preserves the legacy width-merging rules and thresholds; it does not replace `rivwth.nc` or `rivhgt.nc`. The v4 `set_gwdlr.F90` remains unchanged and continues to write `rivwth_gwdlr.bin`. The current model reader selects the established `rivwth` product and does not automatically select the v5 alternate output.
5. **Workflow scope and locality:** the v5 `s02-channel_params.sh` runs only these three operations in order: annual mean discharge → empirical channel parameters → MERIT Hydro width merge. It runs from map-root CWD and may overwrite the listed products. Bifurcation, permanent-water, and MPI preparation are assigned to separate workflow scripts. The historical `calc_outclmday.F90` daily/maximum-30-day approach is retained only under `map/src/`; the maintainer reports later evaluation favored annual mean runoff. This migration does not scientifically revalidate either method.

### Permanent-water area

The v5 `script_params/s04-permanent_water.sh` migrates `map/src/src_param/calc_prmwat.F90` to the shared `map/tools/code/param_water_calc_prmwat.py` program. It reads base-map `params.nml` (or legacy `params.txt`), `nextxy.nc`, and `ctmare.nc`, then processes the non-tiled high-resolution areas listed in `<HIRES_TAG>/location.csv` using `catmxy`, `rivwth`, and `flddif`; `grdare` is optional. An explicitly selected legacy Binary run reads its Binary-side `location.txt`. The generated `prmwat.nc` is one float32 `NX x NY` product in m2. It represents estimated permanent-water surface area aggregated per unit catchment, not a high-resolution mask. Outside-network cells contain `-9999`; valid network cells with no selected pixels contain 0. The present CaMa-Flood simulation core does not read this product; it is intended for post-processing such as excluding permanent water when estimating newly inundated area.

The `flddif` cutoff keeps `prmwat` within terrain where CaMa-Flood can reproduce inundation. A permanent lake isolated high on a hill is outside the modeled flood extent; counting it would incorrectly subtract it as pre-existing simulated floodwater during post-processing. The maintainer confirms the inclusive criterion: pixels with `flddif <= 5 m` are selected, including values exactly equal to 5 m, provided `flddif` is not the `-9999` missing-value sentinel. Positive `rivwth` marks channel-centerline width and `rivwth == -1` marks water-surface pixels outside the centerline. The 5 m cutoff is an empirical filter; its historical numerical derivation and calibration have not been established. The `-9999` sentinel is excluded before the numeric elevation comparison (KG-0010). Selected high-resolution pixel areas (km2) are converted to m2, accumulated by catchment, and capped at the corresponding `ctmare` value. When `grdare` is absent, the legacy `rgetarea` fallback remains: it estimates a pixel's area from a rectangle 10 times larger in both dimensions and divides by 100. The maintainer identified this scaling as a way to reduce round-off fluctuations at very fine resolutions; its numerical accuracy has not been independently quantified. This migration does not claim scientific validation from successful generation or sample regression. See [`script_params/README.md`](../map/tools/script_params/README.md#permanent-water-area) and the `prmwat` row in [`map_variables.csv`](map_variables.csv).

The script also proceeds to bifurcation and ancillary products after channel parameter generation; these are outside this initial variable metadata scope.

### Existing partial NetCDF output

The channel utility `param_channel_calc_rivwth.py` writes supplementary `rivpar.nc` by default in the standard NetCDF workflow; `--no-rivpar-netcdf` suppresses it. It contains `lon`, `lat`, `rivwth`, and `rivhgt`, but not `rivman`. It sets NetCDF `missing_value=1.e20` while the arrays contain `-9999` outside the network. This partial utility output is distinct from the module-level `CRIVCLINC`/`CRIVPARNC` files expected by the model reader. **Maintainer decision:** defer adding `rivpar.nc` to `map_variables.csv` until the NetCDF map product design is considered; do not treat this utility output as a finalized map product or infer its future container/layout from the current writer.

The maintainer confirmed that the module-level files were previously generated at ECMWF, are absent from the current distribution, and that code to reproduce this generation workflow is planned. Do not infer a finalized file grouping, dimension order, coordinate convention, or missing-value policy from the current partial writer.

## Future use and limitations

### GrADS CTL generation

The v5 generator is implemented at `map/tools/code/generate_ctl.py`. It combines variable metadata from `map_variables.csv` with dataset-specific geometry read from `params.nml` (or a temporary legacy `params.txt`) or `location.csv` (or retained Binary `location.txt`). The CSV registry describes reusable products and record layouts, not sample-map dimensions. It accepts explicit independent-record layouts (including one row per variable with record indices), the documented `NLFP` layered-variable layout, and the regionalization input matrix paired with its dimension description. In a v5 input-matrix filename pair, the shared suffix identifies the runoff-data/configuration variant: `inpmat_<ROFFTAG>.nc` pairs with `diminfo_<ROFFTAG>.nml`. The description supplies `NX`, `NY`, `INPN`, bounds, and the paired matrix filename; map dimensions and bounds are checked against the selected map geometry. Positional `.txt` descriptions are not accepted by the v5 generator. Unknown dimensions/types and unrecognized record descriptions are skipped; blank missing values use the per-type fallback with a warning; invalid values, conflicting declarations, and binary size/layout mismatches are rejected. It scans one selected directory at a time and does not recurse.

The tool follows the existing legacy CTL convention `yrev little_endian` and cell-center coordinates. The standard regional input matrix has three logical variables (`inpx`, `inpy`, `inpa`) with `INPN` levels, matching the two integer-index blocks and one floating-point overlap-area block written by `region_default_inpmat.F90`; unused slots initialized to zero are represented by `undef 0`. This is the distributed mapping for the standard annual runoff climatology used in channel cross-section parameter estimation. It is distinct from the general-purpose `generate_inpmat.F90` utility for user-selected runoff grids. The generator does not read the runoff dataset itself. The CTL tool does not infer or validate alternative endianness or row order.

### NetCDF map support

The two model input routes are separate. `LMAPCDF=.TRUE.` selects the legacy consolidated NetCDF containers (`CRIVCLINC`, `CRIVPARNC`, `CMEANSLNC`, and `CMPIREGNC`) and preserves their historical reader path. `LMAPCDF=.FALSE.` selects individual map files, where the `.bin` or `.nc` suffix chooses the format independently for each input; mixed formats are allowed. Individual NetCDF support is limited to map variables handled by the legacy Binary path. ECMWF-specific `elevslope` (`LSLOPEMOUTH`) and `mask_slope` (`LSLPMIX`) remain consolidated-NetCDF-only; enabling either with `LMAPCDF=.FALSE.` causes an explicit initialization error. No individual-file contract or new namelist setting is defined for those special inputs; any future support is a separate task.

The `netcdf_variable` column retains its historical meaning: names looked up by the legacy consolidated reader. It has not been repurposed as an individual-file mapping. In individual mode (`LMAPCDF=.FALSE.`), the reader determines the expected variable from the logical input role, independent of basename: ordinary rasters use their logical names, and the two records of `nextxy` use `nextx` and `nexty`. The converter derives these from the registry's `name` and record metadata; for `nextxy`, record 1 maps to `nextx` and record 2 maps to `nexty`.

The current implementation writes NetCDF-4 files with `lon` and `lat` coordinate dimensions, float32 or int32 map variables, and `(lat,lon)` CDL order for 2-D rasters. `fldhgt` uses `(layer,lat,lon)` and preserves the source layer order. These are presented by the NetCDF Fortran interface as `(NX,NY)` and `(NX,NY,NLFP)`. Longitude centers increase from west to east; latitude centers descend from north to south. Stored missing and special index values are retained and corresponding `_FillValue`/`missing_value` attributes are supplied where the registry specifies them. `nextx`/`nexty` remain 1-based integer indices; no index translation is performed. The Mekong conversion and model-input comparison are documented in `docs/model_source_workflow_plan.md`. Optional groundwater delay, mean-sea-level, MPI, and legacy consolidated inputs are not all runtime-tested; the individual-file slope-option rejection is tested, but the legacy consolidated slope routines remain untested and have source-observed NetCDF-handle defects.

## High-resolution source semantics

### Outlet coordinates and aggregated catchment assignments

`outlon` and `outlat` preserve the geographic locations of outlet pixels
defined on the source river network at its original spatial resolution. They
are distinct from computational grid-cell centers. They are also distinct
from catchment assignments stored by a high-resolution raster product such as
`catmxy`, whose assignments represent catchments at that raster's spatial
resolution. When the source river network and catchment raster have different
spatial resolutions, the raster pixel containing an outlet coordinate is not
required to carry the same unit-catchment assignment as the outlet's source
grid cell. Exact outlet-to-pixel correspondence across resolutions is not a
map-data contract; a mismatch alone does not indicate an error in either
product. Do not move outlet coordinates or reinterpret cell centers to force
such correspondence.

For the Mekong 15-minute map and its 1-minute `catmxy` product, the outlet
coordinates retain locations defined on the original 3-arcsec river network,
while `catmxy` is a catchment-assignment product at a coarser spatial
resolution. The existing whole-domain comparison found 143 mismatches among
6,507 outlet locations inside the 1-minute domain. This is consistent with
the resolution-dependent relationship described above; the specific
upscaling algorithm is not specified here.

FLOW source distinguishes `catmxy=-9999` for sea from `catmxy=-999` for a pixel without an assigned unit catchment. Raw profile-grid initialization distinguishes `catmzz` / `catmz100` values -99 for sea and -9 for unassigned catchments. FLOW `merge_hires` sets profile values to -9 whenever `catmxy <= -900`, collapsing both cases. The v5 regional combiner copies available profile-layer values unchanged and uses -9 as the fill value only when an input layer is unavailable. The Mekong sample confirms this merged behavior: both `catmxy=-9999` and `catmxy=-999` pixels have profile value -9. These are different layers and processing stages, not conflicting encodings. `catmzz` contains 10 profile bands (1 nearest the channel, 10 farthest); `catmz100` contains 100 ranks and adds a small downstream-distance term to distinguish equal elevations. FLOW maps `flwdir` 1–8 to N, NE, E, SE, S, SW, W, NW; 0 is a river mouth and -1 an inland sink. Its high-resolution `visual` layer is signed int8 with missing value `-9`; FLOW `upscale_flwdir.f90` assigns `0` sea, `1` land without an assigned unit catchment, `2` land assigned to a unit catchment, `3` grid line, `5` unit-catchment boundary, `7` small stream, `10` main stream, `20` outlet, and `25` river-mouth outlet (source category assignment, approximately lines 4026–4119). Code `7` is formally Small stream and may be visualized as a tributary, but is not defined as Tributary. The CTL `undef 247` is only the unsigned-byte representation of the stored signed-int8 missing value `-9`; it does not replace the binary value. The maintainer confirms that `flddif` is relative height above the unit-catchment reference river pixel in metres, `hand` is Height Above Nearest Drainage in metres relative to a river with upstream area >=0.5 km2, and high-resolution `uparea` is contributing area in km2. High-resolution `grdare` is land area per grid cell in km2, including only land pixels in coastal cells; FLOW area-generation code labels the result km2 and `generate_inpmat` converts positive values to m2 with a factor of 1e6. The base-resolution `uparea` remains in m2.

High-resolution `downxy` stores two signed 16-bit relative offsets on the high-resolution grid, not absolute destination indices: for source pixel `(ix, iy)` with Fortran-style 1-based indices, the downstream pixel is `(ix + downx, iy + downy)`. FLOW adjusts the x offset to take the shorter periodic route across the global longitude seam. It writes `-999` in both records for a river mouth and `-1000` in both for an inland termination. The arrays are initialized to `-9999`, which remains wherever no downstream offset is assigned. The maintainer confirms that `-9999` means sea in the low-resolution layer, but high-resolution land pixels without an assigned unit catchment may use a different code; the exact high-resolution encoding is not yet confirmed. CaMa-Flood high-resolution parameter tools treat any `downx <= -900` as a stopping condition. The v5 regional combiner copies these records without coordinate adjustment. See the [regional workflow guide](../map/tools/script_region/README.md#high-resolution-downstream-links) and the `downx` / `downy` rows for `<HIRES>/<AREA>.downxy.nc` in [`map_variables.csv`](map_variables.csv).

## Open Questions

1. **Blocking before implementing the ECMWF-equivalent NetCDF generator:** confirm the expected contents of `CRIVCLINC`/`CRIVPARNC`, variable types/dimensions/order, coordinates, and attributes. Proceeding without this contract risks incompatibility. The binary inventory, CSV, and existing reader analysis can proceed independently.
2. **Important for non-legacy binary datasets:** the v5 CTL generator follows the `little_endian` and north-to-south storage convention confirmed in legacy CTL writers. If a future map source uses another byte order or row orientation, the format must be established and represented explicitly before that dataset can be supported; the current generator cannot detect it from file size.
3. **Documentation-level provenance:** the external algorithm that consumes `mapdim.txt` is not present in the repository. Its purpose and role are confirmed, so this does not block the CSV or metadata specification; details can be added if the algorithm becomes available.
4. **Documentation-level high-resolution sentinel:** the maintainer confirms `-9999` means sea in the low-resolution `downxy` layer. The FLOW producer initializes high-resolution offsets to `-9999` where it assigns no downstream offset, but this value's exact high-resolution pixel classes are not established; land pixels without an assigned unit catchment may use a different code. The registry and guide distinguish the two resolutions without guessing the high-resolution code.

## Evidence and source references

- Variable definitions and common product mappings: [`map_variables.csv`](map_variables.csv).
- Map-specific geometry and input-matrix workflow: [`params.txt` readers/writers and general input matrix](../map/src/src_param/generate_inpmat.F90), [input-matrix shell configuration](../map/src/src_param/s02-generate_inpmat.sh), [regional default climatology matrix](../map/tools/code/legacy_fortran/region_default_inpmat.F90), and [regional extraction](../map/src/src_region/cut_domain.F90).
- Model binary and NetCDF readers: [`cmf_ctrl_maps_mod.F90`](../legacy/src/cmf_ctrl_maps_mod.F90#L232); dimension config: [`cmf_ctrl_nmlist_mod.F90`](../legacy/src/cmf_ctrl_nmlist_mod.F90#L180).
- Binary kind definitions: [`parkind1.F90`](../legacy/src/parkind1.F90#L20), including the precision switch for `JPRB`.
- Channel workflow: [`s02-channel_params.sh`](../map/tools/script_params/s02-channel_params.sh), [`calc_outclm.F90`](../map/src/src_param/calc_outclm.F90), [`calc_rivwth.F90`](../map/src/src_param/calc_rivwth.F90), and [`set_gwdlr.F90`](../map/src/src_param/set_gwdlr.F90).
- Historical map-method overview: [Yamazaki et al. (2011)](https://doi.org/10.1029/2010WR009726).
- Package examples, inspected read-only: `glb_15min/params.txt`, `glb_15min/mapdim.txt`, CTLs, `diminfo*.txt`, channel maps, `map/data/ELSE_GPCC_clm-1981-2010.one`, and `map/data/width.bin`.

Current automation status: the previous source/map GitHub Actions workflow is removed pending a redesigned v5 suite. The validation scripts cited above remain manually executable; see [the migration audit](../docs/migration_consistency_audit.md#manual-checks-retained-from-the-retired-workflow).


## Standard definitions and experimental Binary names

CSV is the sole definition of variable meaning, type, dimensions, record order,
units and missing/special values. Shell owns specific experimental filenames.
`--reference-binary` in the [existing raster converter](../map/tools/code/convert_map_binary_to_netcdf.py)
selects all rows for an exact registered base filename. Variant input/output stems
do not rename its variables; `nextxy.bin` remains `nextx` and `nexty`, and the
legacy `nextxy_noedge` output aliases remain compatible. Full reference layout
and input size are checked even for a `--variables` subset. Only NX,NY and
NX,NY,NLFP layouts are supported. See the [variant guide](../map/tools/script_format_conv/README.md#variant-binary-conversion-s90).

Input matrices require a future, separate
`map/tools/code/convert_inpmat_binary_to_netcdf.py`, still driven by this CSV:
NX,NY,INPN, mixed inpx/inpy/inpa blocks and diminfo input-grid geometry do not
fit the ordinary raster engine. This is a design decision, not an implemented
converter. High-resolution conversion and other sample registry rows are unchanged.


The NetCDF-to-COG planner also reuses the positive numbered `mpireg-N` rule.
For single-variable variant filenames, an exact match between the NetCDF raster
variable and a unique canonical same-name CSV definition is sufficient; filename
suffixes are not interpreted. Full storage/geometry validation still applies.
Unknown multivariable/ambiguous variants remain unsupported. See the
[COG discovery contract](../map/tools/script_format_conv/README.md#consolidated-csv-definitions-and-variant-netcdf-names).


CTL generation accepts explicit `--input` with `--reference-binary` or
`--variables` to reuse a complete standard definition. Positive numbered MPI
files resolve automatically; sample/station filenames remain s99 Shell settings.
Unlike NetCDF output selection, CTL must retain every record in the selected
layout, including companions of a requested variable. See the
[CTL variant contract](../map/tools/script_params/README.md#standard-definitions-for-ctl-variants).
