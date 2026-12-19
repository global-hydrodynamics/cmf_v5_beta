# Development status

Development policy: [AGENTS.md](../AGENTS.md). The regular v5b03 GitHub Source Release (not marked pre-release) tag targets main commit
5b18dd555fa9555494abf08c5c36d0872cacdf54; its merge-back is present on
feature/package-builder at cf478b7d14284b19eabf88462a3792ef784d959e. This branch
is the β04 development baseline. New branch-local status updates remain
proposals until published to main. V4 maintenance is separate.

## Current v5 work

### Reservoir source-data NetCDF integration (DT-0310; implementation complete, package sync pending)

GRSAD and ReGeom source archives and ready-to-use NetCDF products are
registered as four separately selectable Package Additional Data files.
Git-managed converters read archive members directly; reservoir s04 uses the
NetCDF products, and the Tutorial does not require learners to run conversion.
Full source-value/missing-mask checks and the existing Mekong s04/s05 workflow
passed; output CSVs matched the preserved CSV-based reference records exactly
(244 storage estimates, 234 selected parameter rows). All four large data
files remain ignored by Git. The external Package Additional Data store was
not changed; synchronization and package installation/distribution checks
remain pending. See the [survey](reservoir_source_netcdf_survey.md), [work
report](reservoir_source_netcdf_work_report.md), [DT-0310](../research/records/DT-0310.md), and VR-0356 in [validation records](../research/validation_runs.csv).

### Reservoir operation source organization and documentation (DT-0311; implementation complete)

The reservoir-operation module was renamed to `CMF_EXT_DAMOUT_MOD` in
`src_main/cmf_ext_damout_mod.F90` to identify it as an optional extension.
Its six public lifecycle procedures are grouped before private
`DAMOUT_UTIL_*` input, routing-mask, and diagnostic helpers. Module and
procedure comments now document scientific purpose, units, state coupling,
Restart behavior, and diagnostic meaning. The NetCDF-enabled model build
passed, and a focused 48-hour Mekong run matched the saved pre-refactor
executable exactly for gridded outputs, reservoir CSV/NetCDF diagnostics, and
NetCDF Restart values. This is source-organization and runtime-equivalence
evidence for one representative setup, not new scientific validation. See
the [work report](reservoir_operation_code_quality_work_report.md),
[DT-0311](../research/records/DT-0311.md), and its validation record in
[validation_runs.csv](../research/validation_runs.csv).

### Reservoir parameter-estimation Python readability (DT-0313; implementation complete)

The five shared parameter-estimation modules now document current input/output
contracts, scientific methods, empirical assumptions, units, and known
limitations. Same-cell selection was separated from parameter assembly
without changing tie priorities or report ordering; duplicate numeric CSV
formatters now use the common formatter. Existing focused tests passed. The
four CSV products were byte-identical to saved pre-change outputs, and the
discharge-statistics NetCDF had identical dimensions, variable/global
attributes, data values, and missing masks. Existing naturalized outputs were
reused; no model simulation or source dataset was regenerated. The Selection
Report continues to show source storage estimates while the final parameter
file contains the effective fallback capacity; this distinction and the
undocumented rationale for the legacy GRSAD repeat filter are recorded as
follow-up considerations, not changed by this readability task. See the
[Work Report](reservoir_parameter_estimation_code_quality_work_report.md),
[DT-0313](../research/development_tasks.csv), and VR-0358 in
[validation records](../research/validation_runs.csv).

Dated entries identified as historical snapshots below report the state at
their milestone; they do not mean publication is still pending.

### MPI Module Refactoring (DT-0292–DT-0296; current approved scope complete)

The approved MPI module refactoring is implemented for its current standalone scope: precision-neutral collectives and VEC2MAP interfaces, local-vector ROOT restoration for Output/Restart, preserved Path/Forcing behavior, and focused failure handling. Focused validation includes MPI/non-MPI builds at default and single precision, Mekong Output/Restart comparisons, Restart continuation, region-count rejection, VEC2MAP scope and sentinel checks, and invalid-scope termination. DT-0291 and DT-0296 have maintainer completion confirmation. KG-0044 is closed for the vector-ownership and restoration contract. IFS/MPL runtime behavior, other Maps, and full Forcing interpolation with distinct missing sentinels remain untested; these are validation boundaries, not open decisions about the implemented contract. See [the specification](mpi_module_refactoring_spec.md), [plan](mpi_module_refactoring_plan.md), [KG-0044](../research/records/knowledge_gaps/KG-0044.md), [DT-0292](../research/records/DT-0292.md), [DT-0294](../research/records/DT-0294.md), [DT-0295](../research/records/DT-0295.md), [DT-0296](../research/records/DT-0296.md), and [VR-0338](../research/records/validation_runs/VR-0338.md), [VR-0340](../research/records/validation_runs/VR-0340.md), [VR-0341](../research/records/validation_runs/VR-0341.md), [VR-0342](../research/records/validation_runs/VR-0342.md). No IFS/MPL or broad multi-Map validation is claimed.

### ext02 MPI Mekong — User Guide complete (DT-0280–DT-0291; maintainer-confirmed)

On `feature/package-builder`, the MPI setup probe, isolated MPI build,
two-region Tutorial map, dropped-bifurcation diagnostic, and 40-day MPI2-OMP1
Mekong run using `nextxy.nc` completed on macOS arm64. The Phase 1 follow-up
standardized Tutorial01 and the maintained mek01 reference on the same
`nextxy.nc` network, verified a 40-day Tutorial01 run and isolated mek01 run,
and added an optional, tested 2-rank × 2-thread MPI/OpenMP/NetCDF setup probe
plus a shared, saved local Launcher mechanism. Both MPI sample rank logs report
two regions with 3,283 river cells each; the five daily NetCDF outputs have 40
records and an end-of-run NetCDF Restart exists. The setup's existing normal
and MPI build configurations were preserved. Phase 2 then prepared both 2- and
4-region maps, retained the aggregation products, and created Figure 01 showing
original/aggregated basin categories, MPI regions, main channels, and
retained/dropped/invalid bifurcation paths. The existing diagnostic found 21
dropped paths for N=2 and 30 for N=4, with no invalid paths. These checks
demonstrate map preparation, rendering, and operational execution on macOS
only, not hydrologic accuracy, performance, or partition quality.
Linux/WSL/HPC remains untested. Phase 3a then ran the OMP1 baseline followed
by OMP4, MPI2-OMP2, and MPI4-OMP1 once each, sequentially, using the existing
executables and configured Launcher. The measured times were 2.502, 4.323,
3.460, and 1.235 seconds,
respectively, for the historical 40-day runs. The Phase 3a follow-up
extended all four comparisons to the leap year 2000 using the same daily
`repo-mek_1deg` runoff series in annual NetCDF form; the Binary fixture's first
60 days were compared exactly with the annual file. The 60-day follow-up kept the annual NetCDF input and changed only the period.
The one-year extension retained the same relative tendency, so the shorter
period was selected for Tutorial lightness. Final times were 3.512, 6.345,
4.560, and 1.476 seconds, with 60 daily `outflw` records and an end Restart
for each. Forty-day and one-year timings remain historical in prior reports
and metadata. These single-run macOS timings are descriptive, not a general
parallel-efficiency claim. Phase 3b added a reproducible CSV summary from the
four structured logs and elapsed-time/speedup figures. Phase 4 completed the
English learner User Guide, its supporting Manual Design, two conceptual
schematics, and copied reference outputs for Figures 01 and 06. The guide
explains the setup and execution sequence and clearly limits the timing and
scientific conclusions. Package assembly/distribution validation,
cross-configuration hydrologic comparison, and Linux/WSL/HPC validation remain
future work. The β03 merge-back includes this work. Maintainer confirmation for DT-0291 is
recorded in EV-1093; package assembly and distribution validation remain
separate future work. See the [ext02 User Guide](../tutorial/ext02-mpi_mekong/README.md),
[Manual Design](../tutorial/ext02-mpi_mekong/design/manual_design.md), and
[authoring record](../tutorial/ext02-mpi_mekong/design/manual_authoring_record.md),
as well as
[DT-0280](../research/records/DT-0280.md),
[DT-0281](../research/records/DT-0281.md),
[DT-0285](../research/records/DT-0285.md),
[DT-0286](../research/records/DT-0286.md),
[DT-0287](../research/records/DT-0287.md),
[DT-0288](../research/records/DT-0288.md),
[VR-0326](../research/records/validation_runs/VR-0326.md),
[VR-0327](../research/records/validation_runs/VR-0327.md),
[VR-0331](../research/records/validation_runs/VR-0331.md),
[VR-0332](../research/records/validation_runs/VR-0332.md),
[VR-0333](../research/records/validation_runs/VR-0333.md),
[VR-0334](../research/records/validation_runs/VR-0334.md),
[DT-0290](../research/records/DT-0290.md),
[VR-0336](../research/records/validation_runs/VR-0336.md), and the
[Phase 3a Work Report](../tutorial/ext02-mpi_mekong/design/work_report_phase3a.md) and
[one-year follow-up report](../tutorial/ext02-mpi_mekong/design/work_report_phase3a_followup.md) and
[final 60-day report](../tutorial/ext02-mpi_mekong/design/work_report_phase3a_final_60day.md).

### Tutorial series and Workflow 01 organization (DT-0289; merged in β03)

Tutorial entries now use four purpose-based series with independent two-digit
sequences: `tutorialNN` (Basic), `extNN` (Extension), `workflowNN` (Research
Workflow), and `largeNN` (Large-scale). The event-based Rhine study has moved
from `tutorial/tutorial11-event_evaluation/` to
`tutorial/workflow01-event_based/`; active paths, the tutorial index and
registry, and current user-facing links were updated. Historical reports,
research records, and immutable commit links retain the name/path used at the
time. `large01-mpi_global` is a future large-scale MPI/OpenMP study; it has not
been created. Package Builder source has no Tutorial-specific selection or
path dependency, so no package code or dataset registration changed. Static
path/catalog checks and the separate ext02 L1 runs are recorded in DT-0289,
VR-0335, and VR-0334. This organization is part of the β03 development baseline.

### NetCDF coordinate metadata standardization (DT-0275; merged in β03)

Active v5 NetCDF coordinate writers now add CF `units`, `standard_name`,
`long_name`, and axis metadata for unambiguous longitude, latitude, and time
coordinates. A reusable read-only check / metadata-only update utility was
added, and 109 repository-managed NetCDF files were inspected; 681 missing
coordinate attributes were added without changing arrays, dimensions, types,
compression settings, or existing attributes. Five existing analysis samples
still lack explicit `calendar`; their original time basis was not inferred or
modified. The Tutorial 11 third-party Qobs observation file was excluded. A
clean NetCDF-enabled build, one-day Mekong output/NetCDF-Restart run, and
focused metadata-preservation checks passed. GrADS could not open the local
NetCDF files in this environment; details are in
[VR-0322](../research/records/validation_runs/VR-0322.md). This work is included in the β03 development baseline.

### Package Additional Data coordinate metadata (DT-0276; merged in β03)

The same metadata-only convention was applied to 173 CaMa-Flood-managed
NetCDF files in the authoritative Additional Data store: 32 ELSE_GPCC runoff,
45 global-map, 43 Japan-map, and 53 Mekong-backup files. A total of 870
attributes were added to 169 files; four already complied. All 641 variable
array hashes, dimensions/order, types, existing attributes, chunking,
compression and file formats matched before/after. GrADS opened representative
global, Japan, high-resolution and runoff files. The external Mekong backup
remains unregistered in `package_data.csv` and was not synchronized with the
Git-managed map. The Git-managed and external Package Data READMEs now
distinguish that backup and document this update. No package selection,
dataset values, or distribution package was changed or rebuilt. See
[DT-0276](../research/records/DT-0276.md),
[VR-0323](../research/records/validation_runs/VR-0323.md), and its
[preservation manifest](../research/records/evidence/VR-0323-package-data-manifest.json).
The metadata update is included in the β03 development baseline. Additional
Data provenance/licensing and release validation remain separate work.

### Legacy `etc/` component migrations recorded complete

The maintainer moved three replaced v4 component trees into
`etc/legacy_migrated/`. This archive preserves their historical code and
scientific-method references; it is not a source of standard v5
implementations. Current v5 work should use the maintained counterparts:

- **Flood-depth/duration downscaling:** `tools/downscale_flddph/`, the
  Guide01 local example, and Workflow 01 Step 24. The Python package has
  representative reference comparisons; other maps and resolutions remain
  outside its demonstrated validation envelope. See [the package plan](downscale_flddph_python_port_plan.md)
  and [VR-0209](../research/records/validation_runs/VR-0209.md).
- **Upstream inflow:** `src_main/cmf_ext_upsinf_mod.F90`, `inflow/`, and
  `tutorial/ext01_inflow_scheme/`. Scheme design and implementation,
  representative Daily CSV/NetCDF experiments, L1 validation, Tutorial
  visualizations, human-readable CSV compatibility, Manual Design, and the
  general-user User Guide are complete; the maintainer has completed the
  Guide's scientific and educational review. Package assembly/distribution
  validation, learner-owned Q modification, broader scientific assessment,
  and MPI runtime support are future work, not blockers. See
  [DT-0274](../research/records/DT-0274.md) and
  [VR-0321](../research/records/validation_runs/VR-0321.md).
- **Observation-based validation:** Workflow 01 Steps 22–24 contain
  event-specific discharge, impact-timing, and inundation analyses. A generic
  v5 WSE comparison equivalent to the archived validator was not found; this
  is a documented scope limitation, not a dependency on the old code.

The [archive index](../etc/legacy_migrated/README.md) maps these trees to the
current v5 workflows. This records the maintainer's migration and relocation;
it does not claim new compilation, simulation, or scientific validation.
One legacy package-assembly reference remains for separate review:
`doc/make_package.sh:102` copies `${DAT}/etc/validation/obs_sample` into the
package tree. The repository archive does not contain `obs_sample`; the script
uses an external data-package layout. This task did not change or execute that
package workflow.

### Upstream Inflow Scheme development and User Guide complete (DT-0274; merged in β03)

The maintainer has approved the implementation, representative Mekong Tutorial, human-readable CSV compatibility work, and English general-user User Guide through commit `7d8a772e`. The User Guide's scientific and educational review is complete. The scheme design, Map preprocessing, CSV/NetCDF dataset tools, Fortran runtime, representative experiments and L1 validation, Tutorial visualizations, Manual Design, explanatory schematics, and User Guide are complete for this development stage. The current Tutorial uses a 731-record Daily SEQ Q dataset and daily `outflw`, `rivdph`, and `pthflw`; the runtime still supports Hourly and other fixed intervals plus all four partitions. See [DT-0274](../research/records/DT-0274.md) and [VR-0321](../research/records/validation_runs/VR-0321.md) for the earlier Phase 5 and experiment evidence. Tutorial package assembly and distribution validation, the learner-owned modified-Q activity, detailed network-wide flow analysis, detailed water-budget assessment and observational validation, and MPI runtime support remain future independent work. They do not block completion of this development stage. No package or distribution validation is claimed; those remain separate from
the completed implementation and reviewed User Guide.

### Upstream inflow Phase 3 Fortran runtime (DT-0270, 2026-12-08; historical snapshot)

Implemented the opt-in CSV/NetCDF inflow reader, four file partitions, fixed-interval time selection, restart handling, river injection, and supply/output diagnostics. Focused L1 checks passed for eight format/partition combinations, default-off behavior, Serial/OpenMP, restart continuation, and supply-volume totals. At the Phase 3 milestone, the CTRL-derived Tutorial datasets covered 2000 spin-up and 2001 target hourly periods. Phase 4 later replaced the current reference dataset with Daily records and completed the annual MASK/INFLOW experiments plus an initial comparison; detailed hydrological interpretation remains untested. See [DT-0270](../research/records/DT-0270.md), [VR-0318](../research/records/validation_runs/VR-0318.md), and [p04](../tutorial/ext01_inflow_scheme/design/development_prompts/p04-inflow_runtime.md).

The Phase 3 follow-up unified CSV/NetCDF interval selection, removed unused cache state and repeated Q updates, tightened NetCDF units/missing-value checks, and made the runtime validation reproducible with a temporary-data eight-case runner. Exact pre-change/refined `outflw`/`runoff` agreement for CSV/SEQ, equality across CSV/NetCDF × SEQ/YEAR/MON/DAY, and focused invalid-input rejection passed; binary-only and MPI-guard compilation passed. This remains a focused Mekong runtime check, not annual scientific validation. See [DT-0271](../research/records/DT-0271.md), [VR-0319](../research/records/validation_runs/VR-0319.md), and [p04b](../tutorial/ext01_inflow_scheme/design/development_prompts/p04b-inflow_runtime_refinement.md).

At Phase 3 completion, a final localized review had corrected a model-time/CF-time basis mismatch in the inflow interval-crossing guard. The NetCDF build, format/partition matrix, exact-end case, in-interval Restart parity, and explicit crossing rejection passed focused L1 checks. Phase 4 was still unstarted at that milestone; its current status is recorded above. See [DT-0272](../research/records/DT-0272.md), [VR-0320](../research/records/validation_runs/VR-0320.md), and [p04c](../tutorial/ext01_inflow_scheme/design/development_prompts/p04c-inflow_runtime_boundary_refinement.md).

### Upstream inflow Phase 2 follow-up: full Base Map routing and dataset convention (DT-0269, 2026-12-08; historical snapshot)

The representative CTRL now uses the full `map/mekong_15min/nextxy.nc` network;
the `nextxy_noedge.nc` comparison found 3,113 edge-connected cells masked to
`-9999`. The run was regenerated from a fresh 2000 spin-up through hourly 2001
output. CTRL-derived CSV values use one decimal place, generic CSV conversion
does not impose decimal-place rounding, and NetCDF time uses CF `standard`
calendar. The refreshed CSV/NetCDF and Figure passed focused verification. See
[DT-0269](../research/records/DT-0269.md),
[VR-0317](../research/records/validation_runs/VR-0317.md), and the
[Phase 2 workflow](../tutorial/ext01_inflow_scheme/design/development_prompts/p03-inflow_dataset_preparation.md).

### Upstream inflow Phase 2 CTRL and dataset preparation (DT-0268, 2026-12-08; historical snapshot)

Ran a Tutorial-local CTRL on the Mekong 15-minute Base Map with a 2000 spin-up and 2001 target year. Generated the 8760-hour point discharge dataset in standard CSV and optional CF NetCDF, plus a hydrograph Figure. Extracted values match source `outflw`; interval labels are documented as interval starts. Phase 2 L1 checks passed. This does not implement or validate the Fortran inflow reader, MASK/INFLOW runs, Restart selection, water-budget integration, or hydrological accuracy. See [DT-0268](../research/records/DT-0268.md), [VR-0316](../research/records/validation_runs/VR-0316.md), and the [confirmed design](upstream_inflow_scheme_design.md).

### Upstream inflow Phase 1 preprocessing and mask visualization (DT-0267, 2026-12-08; historical snapshot)

Added Tutorial point-inspection and scenario-map Shell workflows, a reusable
NetCDF nextxy_inflow.nc producer, and a focused validation on the current
Mekong Map. The overlay stores nextx, nexty, and diagnostic upst_mask;
Base Map and bifprm are unchanged. No Fortran runtime, inflow time series, or
simulation was implemented or run. The follow-up clarified Shell purposes,
delegated NetCDF output to the shared Map writer, and kept representative
output data and metadata unchanged. Added a native-grid diagnostic mask Figure
and confirmed point-cell correspondence on the existing overlay. Remaining
bifurcation runtime and water accounting checks belong to later integration.
See [DT-0267](../research/records/DT-0267.md),
[VR-0315](../research/records/validation_runs/VR-0315.md),
[DT-0266](../research/records/DT-0266.md),
[VR-0314](../research/records/validation_runs/VR-0314.md),
[DT-0265](../research/records/DT-0265.md),
[VR-0313](../research/records/validation_runs/VR-0313.md), and the
[Phase 1 design status](upstream_inflow_scheme_design.md).

### Upstream inflow Phase 0 specification finalized (DT-0264, 2026-12-08; historical snapshot)

Maintainer-confirmed scientific, fixed-interval time-series, Map/mask,
bifurcation, data-format, Serial/OpenMP, and Tutorial design is documented.
The ext01 Tutorial now also has Phase 1 point/Map preprocessing and mask
visualization implementations. No inflow runtime, build, or model run was
performed. KG-0042 and
KG-0043 are formalized; runtime, restart, bifurcation endpoint, water-budget,
and current-map checks remain implementation evidence requirements, not open
specification decisions. See [DT-0264](../research/records/DT-0264.md),
[HI-0017](../research/records/human_interventions/HI-0017.md),
[VR-0312](../research/records/validation_runs/VR-0312.md), [the confirmed
design](upstream_inflow_scheme_design.md), and [the Tutorial outline](../tutorial/ext01_inflow_scheme/tutorial_design.md).

### Initial upstream inflow survey and proposal (DT-0263; superseded by Phase 0 specification)

Reviewed the retained CSV-based legacy scheme and current v5 map/runtime
interfaces, and drafted a design covering scientific/data contracts, isolated
NetCDF routing overlays, processing interfaces, tutorial experiments, and
staged validation. No implementation, map/data change, tutorial run, or model
simulation was performed. Input time/boundary semantics and routing-cut/mask
behavior remain open maintainer decisions (KG-0042, KG-0043). The existing
Mekong point-info sample could not run because the active Python lacks NumPy;
no fresh allocation result is claimed. See [DT-0263](../research/records/DT-0263.md),
[VR-0311](../research/records/validation_runs/VR-0311.md), and the
[design proposal](upstream_inflow_scheme_design.md).

### β02 pre-release documentation review (DT-0250, 2026-11-29; historical snapshot)

Current user guidance now describes the maintainer-reported β02 operational
acceptance scope and separates it from scientific validation, platform/optional
feature coverage, Tutorial11/Guide01 development, and public release approval.
Current package/docs state recognizes implemented Developer Import, read-only
Diff, clean-source extraction and beta directory assembly; external dataset
provenance and redistribution conditions remain unresolved. No workflows,
simulations, or package builds were run for this documentation update. See
[DT-0250](../research/records/DT-0250.md) and
[VR-0298](../research/records/validation_runs/VR-0298.md).

### Guide01 downscaler visualization reads NetCDF-first Map data (DT-0248, 2026-11-28; historical snapshot)

The shared flood-depth visualizer now reads `params.nml`, `location.csv`, and
the high-resolution NetCDF `flddif`, `elevtn`, and `catmxy` layers while keeping
its legacy Binary path. Guide01 and its sample contain physical copies refreshed
from shared commit `04b8e112ba46b78a0789eec170c795d8dfe6810a`; those copies use
local reader modules and do not update automatically. A representative Control
event was downscaled and rendered identically by both copies. The complete
paired Guide01 figure set remains unverified because Deep Channel products were
unavailable. See [DT-0248](../research/records/DT-0248.md) and
[VR-0296](../research/records/validation_runs/VR-0296.md).

### Guide01 uses current NetCDF-first Map data and a local downscaler copy (DT-0247, 2026-11-28; historical snapshot)

Guide01 experiment and one-event workflows now use `params.nml`, map-root
NetCDF, paired NetCDF INPMAT/DIMINFO, and `1min/location.csv`. The maintained
depth downscaler is physically copied into Guide01 with local metadata readers;
its calculation is not imported from the repository at runtime. Focused checks
loaded the current Mekong map, preserved the valid/missing `rivhgt` mask for
the +3 m variant, and processed and visually reviewed one event. Guide01's
paired Control/Deep Channel outputs were absent, so the complete sensitivity
run and comparison figures remain unverified. See
[DT-0247](../research/records/DT-0247.md) and
[VR-0295](../research/records/validation_runs/VR-0295.md).

### Visualization readers use current NetCDF Map metadata and placement (DT-0238, 2026-11-28; historical snapshot)

River Map and output-analysis scripts now use the shared `params.nml` geometry
reader, current root-level map NetCDF files, and `location.csv` inventories.
High-resolution catchment readers also use the standard `catmxx`/`catmyy`
NetCDF variables. Mekong f01 and focused current-map paths were exercised; the
full p01-f04 workflow still stops at a separate `bifprm.nc` endpoint/outlet
coordinate consistency error. See [DT-0238](../research/records/DT-0238.md)
and [VR-0285](../research/records/validation_runs/VR-0285.md).

### Define Development Levels by their guarantee boundary (DT-0237, 2026-11-28; historical snapshot)

The `large-model-refactoring` Skill now distinguishes local edits (L0), target
functionality (L1), related-component impact (L2), and the distributed product
and supported workflows (L3). Scientific risk adjusts validation depth without
automatically widening component scope. Root `AGENTS.md` remains authoritative
for explicit L0 limits. See [DT-0237](../research/records/DT-0237.md) and
[VR-0284](../research/records/validation_runs/VR-0284.md).

### Map Explorer L1 follow-up: Mekong COG and p01-f04b rendering (DT-0236, 2026-11-28; historical snapshot)

The current Mekong `location.csv` and `catmxy`/`visual` COGs load and pass the
Gallery missing-product check. The paired NetCDF reference now follows the
declared tile directory; the Explorer also checks supplementary bifurcation
outlet coordinates at their stored three-decimal precision. The real p01-f04b
frame and PNG export were rendered and visually reviewed. See
[DT-0236](../research/records/DT-0236.md) and
[VR-0283](../research/records/validation_runs/VR-0283.md).

### Root Fortran setup readiness uses current Mekong map files (DT-0235, 2026-11-28; historical snapshot)

The mek01/mek02 readiness checks now point to `params.nml`, map-root NetCDF
products, and NetCDF INPMAT while retaining each experiment's runoff format.
Only Bash syntax, whitespace, and referenced-file existence checks were run;
no setup, build, or simulation was started. See
[DT-0235](../research/records/DT-0235.md) and
[VR-0282](../research/records/validation_runs/VR-0282.md).

### Map Explorer uses the shared high-resolution location.csv reader (DT-0234, 2026-11-28; historical snapshot)

Explorer tile discovery already preferred `location.csv`; its CSV row parsing
now delegates to Map's shared metadata reader, which validates the standard
inventory fields and geometry. Legacy TXT discovery remains for older
Binary-only maps and is skipped when a sibling CSV exists. Only syntax/diff
checks were run under L0; Gallery/runtime validation remains with the user.
See [DT-0234](../research/records/DT-0234.md) and
[VR-0281](../research/records/validation_runs/VR-0281.md).

### mek02 uses common Shell infrastructure (DT-0233, 2026-11-28; historical snapshot)

`mek02-2year_netcdf.sh` now requires `CMF_V50_ROOT`, uses the shared
`cmf_check_*` functions, and reports preparation plus per-year configuration
and execution with sequential step numbers. Its Fortran NAMELIST key remains
`CMF_BASE`, populated from the root variable. Only Shell syntax/diff checks
were run under L0; user functional validation remains pending. See
[DT-0233](../research/records/DT-0233.md) and
[VR-0280](../research/records/validation_runs/VR-0280.md).

### Bifurcation layer count separates channel and overland widths (DT-0232, 2026-11-28; historical snapshot)

`BIF_OVL_LAYER` now counts overland fields only; `riv_width` remains the
separate channel field. Zero is accepted, requests beyond the fields in
`bifori.csv` produce an error, and the default value five selects five
overland columns. Only syntax/diff checks were run under L0; functional
validation remains with the user. See [DT-0232](../research/records/DT-0232.md)
and [VR-0279](../research/records/validation_runs/VR-0279.md).

### Map Explorer reads v5 params.nml geometry (DT-0231, 2026-11-28; historical snapshot)

Map Explorer now resolves geometry from `params.nml` first and reuses the
maintained `map_metadata.py` reader for `&GRID`/`&DOMAIN`; legacy TXT is used
only when NML is absent. Launch validation, dataset discovery, map switching,
reader geometry and high-resolution alignment use the shared path. `f90nml`
was added to each app dependency profile; launcher setup behavior is unchanged.
Only syntax/diff checks and source review were performed under L0; user
functional validation remains pending. See [DT-0231](../research/records/DT-0231.md)
and [VR-0278](../research/records/validation_runs/VR-0278.md).

### mek01 shared Shell reporting and explicit L0 user-validation rule (DT-0230, 2026-11-28; historical snapshot)

`mek01-default_run.sh` now uses the common Shell error/progress/success
functions, `CMF_V50_ROOT` for Shell paths, and consistent 5-step Binary / 4-step
NetCDF progress numbering. The generated Fortran NAMELIST still assigns its
unchanged `CMF_BASE` variable. The root `AGENTS.md` now defines explicit L0 as
a minimal local fix with functional validation left to the user; Skills and
workflow/component guidance link to that rule. Only Shell syntax and record
structure checks were run, as functional checks are excluded by L0. See
[DT-0230](../research/records/DT-0230.md) and
[VR-0277](../research/records/validation_runs/VR-0277.md).

### Model output and Restart CTLs use v5 map metadata (DT-0229, 2026-11-28; historical snapshot)

Both tools/scripts CTL generators now use a shared reader that prefers
params.nml GRID/DOMAIN, checks paired DIMINFO, and derives square-grid spacing
from DIMINFO only when needed. INPUTDIM is excluded from map axes; legacy
params.txt remains supported. Five focused tests and actual Mekong
output/Restart CTL checks pass. The isolated sample passed CTL generation, then
the available copied model executable stopped reading NML DIMINFO; the current
src_main/MAIN_cmf was unavailable. See [DT-0229](../research/records/DT-0229.md)
and [VR-0276](../research/records/validation_runs/VR-0276.md).


### Generic user-map format converters (DT-0204, 2026-11-26; historical snapshot)

Added registry-reference `conv_nc2bin.sh` / `conv_bin2nc.sh`; simplified s08/s18
as user-facing examples and aligned generated subbasin NetCDF names with the
registry. Temporary Mekong Binary-to-NetCDF values/names, shell syntax, registry
and sample validators passed. Actual NetCDF-to-Binary validation is pending:
Python `netCDF4` is unavailable in this environment. No map data were changed.
See [VR-0248](../research/records/validation_runs/VR-0248.md).

### All-map local script synchronization (DT-0202, 2026-11-26; historical snapshot)

Maintainer authorizes accumulated fixes in local glb/TE-Japan copies too.
48 scripts and3 READMEs synchronized;15 obsolete local scripts backed up and
retired. tools/Mekong/Rhine already current; local data/lists and ignore policy
retained.127 syntax checks/441 spacing checks pass; no conversion. TE-Japan
still needs legacy data-layout migration before NetCDF-first processing.
See [VR-0246](../research/records/validation_runs/VR-0246.md).

### s02 overwrite setting simplification (DT-0201, 2026-11-26; historical snapshot)

Shared/Mekong/Rhine s02 replace Shell flags with editable NO_OVERWRITE and one
Python call; both modes and all selection/validation remain intact. Direct
usage docs updated. Three syntax checks and six capture-only two-file checks
pass; no conversion. See [Work Report / VR-0245](../research/records/validation_runs/VR-0245.md).

### Map workflow message spacing (DT-0200, 2026-11-26; historical snapshot)

Root AGENTS defines one blank line before workflow init/step/success calls.
79 maintained map Shell scripts now conform at279 calls; nonblank lines are
unchanged. Syntax and spacing/diff checks pass; no workflow execution or new
linter. See [VR-0244](../research/records/validation_runs/VR-0244.md).

### Simplified MPI_COUNTS handling (DT-0199, 2026-11-26; historical snapshot)

Shared/Mekong/Rhine x01 use argument count and numeric sort for the largest MPI
count, then loop over the original configuration. Defensive normalization is
removed; only an empty-list check remains. Settings, diagnostic frequency,
progress and cleanup are unchanged. Three syntax checks and10 stubbed workflow
tests pass; no map generation. See [VR-0243](../research/records/validation_runs/VR-0243.md).

### Interactive multi-resolution format conversion (DT-0198, 2026-11-26; historical snapshot)

Shared/Mekong/Rhine s03/s13 use a conversion-only selector with source-aware
multi-tag discovery, one TTY confirmation and explicit non-TTY settings.
Preprocessing's single selector is unchanged. Reverse CLI needed only multi-tag
dispatch; algorithms and worker pools are preserved. Redundant t03 wrappers are
retired; external maps use copied s13 with CMF_V50_ROOT.45 focused tests plus6
subtests pass, including real small jobs2 roundtrips; no global conversion.
See [Work Report / VR-0242](../research/records/validation_runs/VR-0242.md).

### Map-local legacy NetCDF wrapper defaults (DT-0197, 2026-11-26; historical snapshot)

Shared/Mekong/Rhine t01 wrappers select the parent map, standard nextxy.nc and
MERIT width; headers/READMEs name rivclim.nc/rivpar.nc outputs. Existing --force
and Python code remain unchanged. Three syntax and three configuration-only
checks pass; no map processing. See [VR-0241](../research/records/validation_runs/VR-0241.md).

### nc2bin wrapper argument fix (DT-0196, 2026-11-26; historical snapshot)

Removed unsupported `--force` from shared/Mekong/Rhine s02-nc2bin wrappers;
default overwrite and `--no-overwrite` remain unchanged. Three syntax checks,
six temporary wrapper/CLI cases and two existing converter tests pass.
No converter change. See [VR-0240](../research/records/validation_runs/VR-0240.md).

### Single-area high-resolution selection and allocation NetCDF I/O (DT-0194, 2026-11-26; historical snapshot)

The three maintained allocation wrappers in the shared template, Rhine, and
Mekong now use `cmf_select_hires_tag "$HIRES_TAG" --single-area`. The selector
checks the one-row `location.txt` structure and resolution-prefixed NetCDF or
legacy Binary filenames; Python continues to validate required scientific
layers and reject multi-area inputs. The existing Python readers already
resolved their logical `.bin` paths to standard NetCDF, so no allocation
algorithm or reader change was needed. Focused selector tests (20), real Mekong
NetCDF allocation parity tests (3), legacy allocation regression (1), Shell
syntax, and diff checks pass. See [VR-0238](../research/records/validation_runs/VR-0238.md).

### Map parameterization workflow names and order (DT-0193, 2026-11-26; historical snapshot)

Maintained template, Rhine, and Mekong `script_params/` wrappers now use
`s01`–`s05` for the recommended standard run sequence, `i01` for the alternate
ERA5-Land input matrix, and `x01`/`x02` for optional MPI/upstream-basin tools.
Only the input-matrix → channel-parameter → bifurcation chain is a processing
dependency; the guide explains supplementary products and independent analysis.
The 21 renamed wrappers are byte-identical to their prior versions. Focused
tests (24), Shell syntax, and diff checks pass. No map processing was run.
See [VR-0237](../research/records/validation_runs/VR-0237.md).

### Shared Shell functions and interactive high-resolution map selection (DT-0192, 2026-11-26; historical snapshot)

The common Shell functions now have a public import entry point at
`tools/cmf_shell_functions.sh`, with sourceable implementations under
`tools/shell_functions/`. Maintained map workflows that imported the old
error-check path now use the public entry point. The s03/s05 matrix and
permanent-water wrappers share `cmf_select_hires_tag`, which proposes an
available map tag, allows interactive selection, and returns only the chosen
tag on stdout. Focused tests (43), POSIX Shell syntax checks across map Shell
files, Bash syntax checks, and diff checks pass. No map processing or scientific
calculations were run. See [VR-0236](../research/records/validation_runs/VR-0236.md).

### Shared Shell error reporting (DT-0189, 2026-11-25; pushed branch-local update)

Maintainer authorized the small POSIX library and adoption only by the Mekong
channel-parameter workflow and its maintained template. The direct
`CMF_V50_ROOT` unset check stays in each caller before sourcing. Eight focused
tests passed; the original and refactored workflows produced exact matching
values in six NetCDF outputs on isolated Mekong copies. Other workflows were
not migrated. Commit 7cedfe1a is pushed to origin/feature/package-builder. See [VR-0233](../research/records/validation_runs/VR-0233.md).


### CMF v5-series root configuration (DT-0188, 2026-11-25; pushed branch-local update)

Maintainer authorizes this bounded configuration utility on the existing
feature/package-builder branch. Codex owns the root s00 helper, focused
temporary-HOME tests, and root setup documentation/records. CMF_V50_ROOT is
the approved v5.00–v5.09 variable; existing CMF5_ROOT integrations are
explicitly untouched for separate migration tasks. Fifteen focused tests,
sh/Bash/zsh syntax and activation checks, plus diff checks, pass; no personal startup files were modified.
See [VR-0232](../research/records/validation_runs/VR-0232.md).

### NetCDF-first `script_format_conv` end-to-end validation (DT-0187, 2026-11-25; historical snapshot)

The maintained conversion sequence (`s01`–`s04`, `s09`, `s11`–`s14`, `s21`)
was exercised through its map-local Shell entry points against an isolated copy
of `map/mekong_15min/`; the tracked source map was preserved. All ten workflows
completed after fixing multi-layer record counting, `nextxy_noedge` variable
selection, INPMAT metadata pairing, and non-geographic COG exclusions. The
round-trip check found 53/53 Binary products byte-identical; 57 base/highres
NetCDF products preserved variable values, shape, dtype, missing values and
attributes (coordinates differed by at most 6e-13 degrees). INPMAT variables
and geographic metadata matched. COG conversion reported 49 PASS, 8 expected
SKIP, and no failures. Focused unit tests (36) and Shell syntax checks passed.
Six pre-existing map Binary files differ from their NetCDF counterparts; the
NetCDF-to-Binary conversion faithfully reflects the NetCDF source, and no source
map data was changed. Details: [VR-0231](../research/records/validation_runs/VR-0231.md)
and the [format-conversion guide](../map/tools/script_format_conv/README.md).


### Python map-tool Shell migration and rerun behavior (DT-0185, 2026-11-25; historical snapshot)

On the maintainer-selected `feature/package-builder` branch, maintained
`script_params/`, `script_region/`, and `script_format_conv/` Shell workflows now
call their Python programs directly; original Fortran references remain under
`map/tools/code/legacy_fortran/`. Python programs replace their owned outputs by
default on rerun; optional no-overwrite behavior is preserved where useful.
Inputs and unrelated outputs are not deleted. Scientific calculations and data
formats were not intentionally changed. 93 focused tests, Shell syntax checks,
60-file Python compilation, and diff checks passed. No global map processing or
simulation was run. See [VR-0229](../research/records/validation_runs/VR-0229.md)
and [migration status](../map/tools/python_migration_status.md).


### Parallel Python map tools (DT-0184, 2026-11-25; historical snapshot)

Maintainer authorizes independent Python equivalents and systematic Fortran
comparisons on existing `feature/package-builder`, with calculation-order rounding
allowed and concise/efficient code preferred. Codex owns new map/tools Python
sources, focused tests, migration/performance docs and supporting records. No open
overlapping current-repository Issue/PR found; no new branch or production switch.
Original Fortran, Makefile/configuration, Shell workflows and scientific data stay
unchanged. Scope/usage: [migration status](../map/tools/python_migration_status.md).

23 standalone ports and3 shared equivalents plus an I/O helper are implemented.
All23 pairs/32 final benchmark cases and13 focused tests PASS;21A/2B at measured
workloads. Larger native synthetic crops save memory; whole-tile copies and coarse
edge tracing retain performance limits. No actual3sec/global30sec production claim.
See [benchmark](../map/tools/python_migration_benchmark.md) and
[VR-0228](../research/records/validation_runs/VR-0228.md).15 historical research
validation errors are preserved. This status proposal does not alter the main
registry's other project assignments or authorize a production migration.


### Tutorial11 reusable Prompt convention (DT-0183, 2026-11-24)

Maintainer authorizes documentation-only standardization and focused commit/push
on existing `feature/package-builder`. Local AGENTS owns the full-file reuse
rule;16 of17 pXX add configuration/delivery guidance and case/history labels.
p21 already complies and is unchanged. Original procedure/command preservation,
usage and scoped-document checks pass (VR-0227);15 historical registry errors
persist. No scientific execution or implementation/data/result changes.
See the [development record](../tutorial/workflow01-event_based/development_log/development_log.md).


### Tutorial11 Step31 scientific synthesis (DT-0182, 2026-11-24)

Maintainer authorizes reusable p31 and one scientific-writing execution on
existing `feature/package-builder`. New English Markdown and21-page Word report
combine16 individual Step reports into nine chapters,14 figures and7 tables.
Previous English synthesis is unchanged; prior chat context limits a blinded
independence claim. Focused evidence/links, Word content and all-page visual
checks pass;15 unrelated research errors persist. No scientific execution,
source/data/figure changes or comparison with older synthesis. The Step 31
deliverables are committed in `f4eb97ce` on `feature/package-builder`. This
branch-local ledger is not the published record: `origin/main:docs/dev_status.md`
remains the publication source of truth until separately updated.
See [Step31 work and limitations](../tutorial/workflow01-event_based/AI_work_report/31_scientific_results_synthesis.md).

### Tutorial11 Step24 scientific assessment completion (DT-0173, 2026-11-24)

Maintainer corrects the scope to complete interpretation within Step24 on
`feature/package-builder`; Codex owns existing Step24 Prompt/Survey/Work Report,
workflow overview and supporting records. Four parts cover time matching,
downscaling, visualization and assessment. No separate assessment-step files
had been created; useful reviewed findings are integrated without deletion.
River-aligned depth is not evidence of underestimation or quantitative skill;
model/forcing/downscaling/observation limits and future options remain distinct.
Calculations, NetCDF and Fig24 are retained; no rerun or new metric. Evidence:
[VR-0216](../research/records/validation_runs/VR-0216.md).

### Tutorial11 Step24 preliminary one-acquisition downscaling (DT-0172, 2026-11-24)

Maintainer authorizes Step24 on `feature/package-builder`: only S1A orbit038784,
nearest model timestep and existing 1min terrain-based downscaling. Codex owns
Step24 scripts, local generated output, diagnostic Figure and related docs/records.
Exact five-scene midpoint05:50:39.8965UTC selects06UTC (+560.1035s). One180×240
NetCDF and reviewed map generated; grid/depth/missing-mask checks pass. Existing
0.1m permanent-water floor and clipped regional buffer limit interpretation.
No GFM comparison, metrics, other acquisition, finer resolution or model rerun.
Evidence: [VR-0215](../research/records/validation_runs/VR-0215.md).

### Tutorial11 Fig23b readability (DT-0171, 2026-11-24)

Maintainer authorizes focused Fig23b improvement on `feature/package-builder`;
Codex owns summary drawing/settings/Shell and directly related docs/provenance.
Configurable July14–16 UTC display, shared Fig1 basin-color indicators, short
labels/UTC-peak emphasis and compact M/U/P/N/C notes preserve all 22 rows.
Halen's outside peak keeps its actual time. Event interpretation is settings
based. Default/alternate/neutral-fallback, source/color/order/bounds/visual checks
pass; Fig1, Fig23a and peak CSV hashes are unchanged. No extraction, peak
recalculation or Gallery change. Evidence:
[VR-0214](../research/records/validation_runs/VR-0214.md).


### Tutorial11 Step23 final-allocation rerun (DT-0170, 2026-11-24)

Maintainer authorizes rerunning Step23 on `feature/package-builder` after impact
allocation changes. Codex owns the extraction/Figure outputs, minimal proxy-note
presentation changes, current reports/status and supporting records. Final cells
produce 10 × 168 = 1,680 samples and all 22 comparison rows; saved values and
peaks agree with source NetCDF. Inputs/allocations are unchanged. Fig23a/b were
regenerated and reviewed; fingerprint metadata resolves the stale-output notice.
Three shared-cell Ahr lags (+6/+2/−0.5 h) remain provisional; water-level/unknown
times are not scored. No model or allocation rerun. Evidence and remaining
limits: [VR-0213](../research/records/validation_runs/VR-0213.md).


### Catchment-first / upstream-proxy integration (DT-0169, 2026-11-24)

Maintainer authorizes integrating local `8871bcfa` with remote `d3016eac` on
`feature/package-builder`, choosing direct catmxy by default with reviewed
one-step tributary correction for mainstem-catchment cases. Codex owns Step21
selection/metadata/Figures/docs, minimal Step23 selector compatibility and merge
resolution; preserve prior history, maps/simulation inputs and unrelated edits.
Final selection: 16 direct points, 5 verified immediate-upstream Ahr proxies,
1 missing-coordinate record. Geographic/raw/final/prior records remain separate.
Prüm uses its verified direct 580.627 km² candidate. Step23 implementation and
old outputs are retained; five changed selections require re-extraction, marked
in 23_handoff_status.json. No peak comparison/model run was performed. Three
focused tests and real-data/preservation/visual checks pass; see
[VR-0212](../research/records/validation_runs/VR-0212.md). Exact lower-Ahr reach
support remains open in KG-0039 despite the approved proxy selection procedure.


### Tutorial 11 Step 21 catchment review (DT-0168, 2026-11-24)

Maintainer authorizes the resumed bounded review on `feature/package-builder`
after restoring local map/simulation data. Codex owns Step21 processing/figures,
impact metadata, Prompt/reports/process/log and supporting records; preserve
old geographic fields, the gauge CSV, reference methods and unrelated edits.
The completed L1 review assigns 21/22 reports using one-minute catmxy (11 changed),
adds complete nextxy/source-fingerprint metadata and an Ahr–Erft companion Figure.
Blessem moves to a 1,450 km² tributary candidate; five lower-Ahr reports share
a 140,561 km² model cell and remain unresolved (KG-0039). Gauge CSV and regional
Figure remain byte-identical. No Step23, simulation or map regeneration.
Evidence: [VR-0211](../research/records/validation_runs/VR-0211.md) and Step21 reports.


### All-available high-resolution Binary restoration (DT-0167, 2026-11-24)

Maintainer authorizes the bounded s04 default change on `feature/package-builder`,
including minimal converter selection support, all repository working copies,
external Additional Data copies, README updates, L1 checks and commit/push.
Codex owns these changes. `VARS="all"` now resolves registered high-resolution
products and skips absent optional NetCDF inputs; explicit subsets, existing
Binary protection, force, geometry, record layouts and workers are preserved.
Five restoration tests and one real 1-minute six-pixel four-product case pass.
Five repository working script copies and three external copies were updated
without replacing environment settings. No global conversion or model run.
Evidence and limitations: [VR-0210](../research/records/validation_runs/VR-0210.md).


### Tutorial 11 Step 01 flood timing update (DT-0166, 2026-11-24)

Maintainer authorizes bounded enrichment of the existing Rhine 2021 Step 01
impact-location evidence on the already registered `feature/package-builder`
branch. Codex owns the timing/location CSV, Step 1 Figure settings/rendering,
Step 1 Prompt, Survey/Work Reports, process document and Tutorial development
log. Preserve the original 14 impact IDs and town-marker coordinates; do not
perform gauge allocation, model comparison, simulation, Gallery publication or
wide literature review. Acceptance is source-linked timing with time type and
uncertainty, exact time conversion only where source timezone is explicit, a
visually reviewed Figure 1 legend, and updated handoff documents.

DT-0166 complete: 14 locality records plus 8 distinct gauge/outlet timing
records are in `01_reported_flood_timing.csv`. Explicit LfU MESZ times were
converted to UTC; sources without stated zone remain unconverted. Figure 1 was
regenerated and visually reviewed. Original 14 map positions remain unchanged;
most town-specific flood onset/peak times remain unverified. No model comparison
or allocation was done; retain these limits in subsequent analysis.


### Tutorial 11 Step 22 hydrograph comparison (DT-0165, 2026-11-23)

The maintainer authorizes the bounded Tutorial 11 Step 22 exploratory
model–observation hydrograph workflow on the existing `feature/package-builder`
branch, including the reusable Prompt, extraction/plotting scripts, handoff
CSV/JSON, Figure, Survey/Work Reports, process/development-log updates, focused
real-data execution and normal commit/push. Consume Step 21 gauge cells without
reallocation; preserve native model/observation cadence and values. No model run,
performance metrics, unit/timezone assumption for observations, or Gallery
publication is authorized.

DT-0165 complete: extracted 120 hourly model samples and 20 supplied observation
labels per gauge for Lobith, Speyer and Maxau; generated and visually inspected
the shared-axis Figure. Model `outflw` declares m³/s and `time: mean`; its CF-style
time units omit timezone and are interpreted as UTC by the CF default. Observation
units and timezone remain unspecified, so the Figure is a provisional overlay.
No averaging, interpolation, unit conversion, model run or performance metric
was performed. Outputs and limits are recorded in Tutorial 11 Step 22 reports.

### Tutorial 11 Step 21 gauge allocation (DT-0164, 2026-11-23)

The maintainer authorizes the bounded Tutorial 11 Step 21 allocation check on
the existing `feature/package-builder` branch, including the reusable Prompt,
processing and Figure scripts, three-gauge CSV and Figure, Survey/Work Reports,
process/development-log updates, focused real-map checks, and normal
commit/push. Use the current `Rhine_15min` map and verify the supplied ECMWF
candidate cells; do not modify map/source/model data, extract model flows,
calculate performance metrics, or publish a Gallery item. Source area units
must remain explicitly qualified where undeclared.

### Shared tools directory reorganization (DT-0162, 2026-11-23)

The maintainer authorizes restructuring `tools/` on the existing
`feature/package-builder` branch, including the standalone downscaler move,
Python `igetday`, catalog/docs, direct references, focused validation, and
commit/push. Preserve calculation and CTL behavior, historical v4 materials,
and the legacy `etc/` implementation. `tools_list.csv` is the manual catalog
source of truth; do not add automatic generation or a generic runner.

DT-0162 complete: standalone `igetday.py` replaces the tools-local Fortran
helper; the CTL utilities now live under `tools/scripts/`; the Python
downscaling package is at `tools/downscale_flddph/`; and current callers,
catalog, documentation, and executable modes are aligned. Focused tests and
the relocated Mekong sample passed; exact evidence is in VR-0208. The remote
branch status could not be fetched by local Git, but GitHub API reported the
same branch head before the change. No model simulation or CTL specification
change was made.

### Flood Duration extension to the downscaling package (DT-0163, 2026-11-23)

The maintainer authorized adding the old Fortran-based Flood Duration
calculation and `flddif` lookup to `tools/downscale_flddph/` on this existing
branch. Flood Depth behavior and the legacy Fortran sources remain unchanged.
The sample's 365 CF records run from 2001-01-02 through 2002-01-01; the
maintainer confirmed these end-time records represent the 2001 simulation year.
The work adds separate `t01`/`t02` entry points, stores permanent water in a
separate mask, ignores sample `out/`, and verifies output against both Fortran
programs. The 401 × 120 × 80 Duration table matches the unchanged Fortran
reference exactly. On the high-resolution grid, all 84,184 non-permanent
valid pixels match the Fortran result, all 11,359 permanent-water cells match
its 999 marker, and the NoData mask matches. The regenerated Depth sample is
pixel-identical to its committed baseline. Evidence and limits are in
DT-0163 and VR-0209.


### Map Explorer macOS wheel installation (DT-0152, 2026-11-20)

Maintainer authorizes environment-only repair on existing feature/package-builder.
Codex owns Explorer launcher/setup requirements/tests/README and supporting records;
no open overlapping Issue/PR found. No scientific GUI, data, package artifacts or
other-platform installer behavior changes. Dedicated macOS wheel-only requirements
let pip select compatible older rasterio, and NumPy <2 (Python <3.13) avoids the
older netCDF4 wheel ABI mismatch. Runtime/OS/CPU diagnostics, subprocess pip/Python
isolation and import-failure repair preserve existing environments. python.org
and versioned optional Python locations are recognized without requiring Homebrew.

37 tests plus17subtests PASS;1existing real-Windows SKIP;10cross-target complete
wheel graphs PASS. Actual macOS13.7.8 arm64/CPython3.12.3 temporary clean-venv
first launch, normal restart, failed install and recovery PASS with gdal-config
absent. Real browser renders Mekong/p01-f04b. Native app automation unavailable:
Finder double-click/default-browser auto-open and clean-OS acceptance remain
unverified. 14pre-existing research-link errors are preserved. See
[VR-0198](../research/records/validation_runs/VR-0198.md) for diagnosis, harness
iterations, exact supported setup envelope and validation limits.

#### Cross-platform profile setup extension (DT-0226, 2026-11-28)

The current branch extends this scope to native Windows and WSL and adds ordered
standard → 2024 → 2022 isolated fallback profiles. WSL now uses a Linux-home
environment and offers consent-based setup by default, with an explicit no-setup
option. Full 2022 GUI compatibility remains deferred to Cloud. Local macOS
CPython 3.12.3 / 13.7.8 arm64 completed a clean 2024 wheel-only installation,
`pip check`, compiled imports, synthetic-map GUI initialization, and loopback HTTP
startup. The checkout's Mekong map now has `params.nml`, while this Explorer code
expects `params.txt`; therefore the default-map launch could not be verified in
this task. Native Windows/WSL execution was not available. See [DT-0226](../research/records/DT-0226.md)
and [VR-0273](../research/records/validation_runs/VR-0273.md).


### CTL standard references and s99 variants (DT-0151, 2026-11-19)

Maintainer supplies Japan s99 skips and requests a NetCDF-like variables option.
Codex owns generate_ctl, shared/Mekong s99 copies, tests/docs/research on existing
feature/package-builder; preserve prior package/README/COG edits. Explicit --input
with --variables or exact --reference-binary selects one complete file layout.
CTL retains companion records; standard positive mpireg-N resolves automatically.
Shell VARIANTS owns sample subbsn/subcol and station upbasin patterns. Default
scan, high-resolution layout checks, dry-run and overwrite policy are preserved.

24 CTL/integration tests PASS on Python3.14;23 generator/Shell cases PASS on
Python3.11. Integer default sentinel portability fixed in the affected path.
Actual six Japan Binary copies generate correct CTLs with1500x1320/int32 layouts;
all original Binary hashes unchanged. Shared/Mekong copies and4Shell syntax
checks pass; local Global/Japan wrappers updated only after confirming no local
custom edits. No actual CTL regeneration or scientific processing;no commit/push.
Evidence/limits: [VR-0197](../research/records/validation_runs/VR-0197.md).


### COG discovery after registry consolidation (DT-0150, 2026-11-19)

Maintainer reports five unsupported Global NetCDFs after MPI/sample CSV cleanup
and requests a fix on existing feature/package-builder. Codex owns shared COG
planner/tests/docs/evidence; preserve concurrent README/package changes.
Reuse standard positive MPI name resolution; resolve single-variable variants
by exact canonical NetCDF-variable/CSV identity. No filename-suffix guessing,
CSV duplication, scientific data, raster/Overview or high-resolution changes.

40 COG regression cases PASS, including the five reported names, skip/force,
unknown/bad inputs, registered pairs/layers, high-resolution and memory checks.
Actual Global five-file copies converted through s05 with exact native Int32
pixel agreement and six original input hashes unchanged. The five missing local
Global COGs are generated separately without force; NetCDFs remain read-only.
Unknown multivariable variants stay unsupported; no new material science gap.
See [VR-0196](../research/records/validation_runs/VR-0196.md). No commit/push.

### Distribution-source consistency fixes (DT-0149, 2026-11-19)

Maintainer authorizes fixing the four source-distribution audit findings while
excluding tests and existing packages. Setup input paths now match maintained
runners; build/input docs and current matrix note corrected; historical records
remain labeled. Static path/syntax/diff and 80 document-link confirmations only.
No test/model/compiler/setup execution, data generation, CSV change or main merge.
See [resolved audit](repository_consistency_audit_20261119.md).


### Distribution-source consistency audit (DT-0148, 2026-11-19)

Maintainer narrows whole-repository review to material intended for distribution;
existing generated artifacts, tests and research records are excluded from the
verdict. Static source audit identified four current-use findings (resolved in DT-0149): stale setup input
paths, removed compiler-wrapper instructions, deleted Japan sample references,
and obsolete matrix tag in the current model-plan intro. No implementation/data
repair or main merge. See [source audit](repository_consistency_audit_20261119.md).


### Guide01 shared executable and current setup (DT-0147, 2026-11-19)

Maintainer requests aligning Guide01 fixes with Tutorial02. Codex owns active
runner/reference MODEL paths, setup/manual/design notes and research on existing
feature/package-builder. Reuse Tutorial01-built NetCDF-enabled src_main/MAIN_cmf;
update v5 beta acquisition/main integration note. Preserve Python .venv interface,
Binary visualization/downscaling, historical authoring records and learner tasks.
No compilation, install, model execution or data modification in this task.

DT-0147 complete: 6 syntax / 4 path-resolution / 31 local-link checks PASS.
Runner bodies exact after normalizing MODEL path/comment. Repository .venv
setup remains required; no runtime claim. See [VR-0193](../research/records/validation_runs/VR-0193.md).


### Tutorial02 shared executable (DT-0146, 2026-11-19)

Maintainer confirms Tutorial02 reuses the executable already compiled in
Tutorial01; repository target is src_main/MAIN_cmf. Codex owns Default/three
reference EXEC_CMF paths and README/design notes on feature/package-builder.
No compiler invocation, Binary visualization change or learner-manual authoring.
Keep scientific Namelists and annual execution/restart behavior unchanged.

DT-0146 complete: 4 syntax / 8 prefix path-resolution checks PASS; all remaining
script text exact after normalizing path/comment/error text. No compile/model
execution. See [VR-0192](../research/records/validation_runs/VR-0192.md).


### Tutorial01 v5 acquisition and beta assembly documentation (DT-0145, 2026-11-19)

Maintainer requests correcting manual/design acquisition paths and beta-package
status, then confirms one main merge once v5b01 package preparation is ready.
Codex owns Tutorial01 manual/two design docs, T01 remaining-issues note and
status/research on feature/package-builder. Current beta route remains the approved
branch; default main is the route after integration. No merge is performed here.
No experiment script, scientific setting, generated data or learner acceptance
status changes; general beta assembly is distinct from a learner-package run.

DT-0145 complete: v5 acquisition, pre/post-main-merge distinction and optional
beta assembly documented; 8 local links and remote source paths checked.
T01 acceptance statuses/science/script unchanged. No merge/model/package run.
See [VR-0191](../research/records/validation_runs/VR-0191.md).


### Variant conversion overwrite confirmation (DT-0144, 2026-11-19)

Maintainer requests s90 summary and y/n overwrite-all behavior like s02.
Codex owns shared/Mekong s90 copies, focused tests/docs/records on existing
feature/package-builder with standing commit/push scope. Keep reference mapping,
converter, registry, science and real datasets unchanged. Declining all asks
per file; noninteractive mode skips existing; --force retains explicit overwrite.

DT-0144 complete: 23 conversion/workflow tests PASS, including five PTY response
scenarios; both syntax/shared-copy checks PASS. No real data changes. See
[VR-0190](../research/records/validation_runs/VR-0190.md).



### Standard numbered MPI-region conversion (DT-0143, 2026-11-19)

Maintainer authorizes this bounded follow-up on existing feature/package-builder,
including tests/docs/research and normal commit/push. Owner: Dai Yamazaki;
Codex implements. Keep DT-0142 variants and all scientific Binary/MPI generation,
Fortran, visualization, high-resolution and package-builder code unchanged.
Initial commit 39ca9bd0, clean and equal to fetched upstream; no open v5 Issue/PR.

DT-0143 complete: three numbered CSV rows consolidated into one mpireg.bin/mpireg
standard definition, preserving common metadata/workflow_stage. s01 discovers
actual positive numbered MPI files through its existing Python delegate; shared
and Mekong s02 explicitly reference mpireg.bin. No general numbered-variant rule.
22 conversion/workflow, 20 CTL on Python 3.14 and 8 Mekong checks PASS; registry valid.
Existing MPI outputs were compared before replacement; all three regenerated
NetCDFs match every Binary cell/params coordinate; 78 protected inputs/other
outputs unchanged. Numbered CTL auto-discovery is outside this conversion scope
and now skips the three former literal rows; existing CTLs are preserved.
See [VR-0189](../research/records/validation_runs/VR-0189.md). This project-branch
status is a proposal until integrated into main.


### Registry-based Binary variant conversion (DT-0142, 2026-11-19)

Maintainer authorizes the supplied bounded variant-conversion request on existing
`feature/package-builder`, including tests/docs/research, the two generated
Mekong NetCDF samples, commit and normal push. Owner: Dai Yamazaki; Codex implements.
No branch creation/switch, main publication, scientific computation, Binary/data
regeneration, high-resolution/COG/Explorer/Fortran/inpmat/package-builder changes.
No overlapping open v5 Issue/PR found. This branch-local row is a publication
proposal; main registry has no current package-builder registration row.

DT-0142 complete: existing converter accepts exact `--reference-binary` definitions,
validates full records before optional variable selection, preserves standard
names/layout/values/compression and publishes verified outputs atomically.
Shared and Mekong s90 settings own variant names; only the two sample-specific
CSV rows were removed. Both generated samples exactly match all 9,600 Binary
cells and params coordinates; 79 protected existing files equal Git baseline.
18 conversion/workflow, 20 CTL (Python 3.14) and 8 Mekong tests PASS; registry valid.
Original/new standard outputs match in four cases. Existing CTL/Python 3.11
fallback error and 12 historical research-link errors remain out of scope.
Evidence and knowledge-gap review: [VR-0188](../research/records/validation_runs/VR-0188.md).

### Beta package assembly (DT-0141, 2026-11-19)

Maintainer authorizes assembly from existing clean source and catalog-selected
Additional Data, tests/docs/research and commit/push on feature/package-builder.
Codex owns new make_package entry/helper/tests and package/design/status records.
Default ../../cmf_v5_package_data resolves from the script's package/ directory;
absolute paths and linked store root supported. Keep Import/Diff, catalog and
archive tool unchanged. No conversions, model execution or public distribution.

DT-0141 complete: 45 package tests PASS. Actual assembly from existing clean
source plus 433 selected Additional Data files yields 1,718 entries and
4,099,509,554 bytes including SHA-256 manifest. Inputs unchanged during assembly;
package-relative/default/absolute/linked-root and output protection checks PASS.
No model runtime/public-release claim. See [VR-0187](../research/records/validation_runs/VR-0187.md).


### Clean beta Git source extraction (DT-0140, 2026-11-19)

Maintainer authorizes package/archive_clean_repo.sh on existing feature/package-builder,
including tests, actual HEAD extraction, documentation, commit and push. Codex owns
new archive entry/helper/exclusion list/tests and package/design/status/research docs.
Scope: committed HEAD only, safe staged publication, exact source bytes/modes,
explicit development/Git exclusions; keep beta developer docs/legacy/tests/samples.
No additional-data overlay, final assembler, conversion or model/Explorer changes.

DT-0140 complete: 35 package tests PASS; real committed source a39f4ea1
retains 1,284 files (252,573,268 bytes) plus build provenance. Exact blob/mode
checks, symlink containment, output protection and ignore checks PASS. No final
distribution/model validation. See [VR-0186](../research/records/validation_runs/VR-0186.md).


### Map migration consistency and tracking (DT-0139, 2026-11-18)

Maintainer approves accumulated map-tag/registry/hires-wrapper changes and
publication on existing `feature/package-builder`. Global ELSE_GPCC uses
`test-1deg`; Mekong-specific mapping uses `repo-mek_1deg`. Whole Global/Japan
local installations are ignored, while the complete Mekong sample includes
COG. ERA5land_global replaces the E2O registry example. Resolution-selection
and confirmation policies are described in the map workflow guides.

Final focused checks:34 tests and75 subtests PASS; both registries valid;
renamed matrix bytes unchanged. Existing11 historical research-link failures
remain. No global calculation, package build or scientific equivalence claim.
Evidence: [VR-0185](../research/records/validation_runs/VR-0185.md).
This project-branch status is a proposal until integrated into main.


### Zoom-aware endpoint markers (DT-0138, 2026-11-17)

Maintainer requests subdued -10 markers at wide zoom and subtle blue -9 mouth
markers. Codex owns Explorer endpoint scene/renderers/tests/docs on existing
feature/package-builder. Both endpoint types appear only within60coarse cells on
each axis; smaller7px red diamonds/6px blue circles. Preserve raw paired-code
validation,scientific positions,river links,guides,settings and source data.

DT-0138 complete: 76 targeted regression tests PASS; Global world markers hidden,
Nile region 30 paired -10 / 26 paired -9 positions agree with stored data. Actual
browser and PNG visually checked; 147 source stats unchanged. See VR-0184.


### Stored terminal markers and bounded headwater guides (DT-0137, 2026-11-17)

Maintainer reports missing-looking river vectors/headwater guides, then requests
markers at stored nextxy=-10 endpoints. Regional cutting also uses this code;
labels must not assert an inland-mouth interpretation. Codex owns Explorer scene/network
annotation/renderers/tests/docs on existing feature/package-builder. Check stored
links independently, mark paired(-10,-10) without inventing downstream links,
restore explicitly labeled native-window centroid guides without global scans.
Scientific inputs and river-link topology remain unchanged.

DT-0137 complete:402 tests plus3subtests PASS;1existing Windows SKIP. Reported
Global region retains235stored links,with18paired-10 markers and97native-window
guides. Real browser terminal-cell Inspector/PNG verified;147source stats unchanged.
See VR-0183;registry scientific fields/workflow_stage unchanged.


### Large-map sparse display limits (DT-0136, 2026-11-17)

Maintainer reports Global load blocked by uncached exact P5/P95 and explicitly
permits sparse sampling for visualization. Codex owns Explorer native-stat helper,
labels/cache/tests/docs on existing feature/package-builder. Large tiles use a
fixed bounded native sample, identified as approximate; smaller exact statistics,
manual limits, scientific assignments and source data remain unchanged.

DT-0136 complete:399 tests plus3subtests PASS;1existing Windows SKIP. Actual
Japan-to-Global cold-cache load succeeds without full-stat workspace/high-res NC
opens. Browser native Catchment/Inspector/PNG verified; original catmxy point
oracle agrees;147scientific file stats unchanged. See VR-0182.


### Automatic distributed COG resolution (DT-0135, 2026-11-17)

Maintainer requests copy-and-run s05 defaults: MERIT Hydro-derived distributed
high-res1min; J-FlwDir-derived distributed high-res15sec. Codex owns COG task
selection, shared/Mekong shell copies, focused tests and docs on existing
feature/package-builder. Default auto selects the first existing1min_nc,30sec_nc,15sec_nc directory,
coarse to fine, as the maintainer subsequently simplifies the policy. Explicit
resolutions remain authoritative; no map-name/source-family inference.
No raster algorithm, source data, COG generation or package-definition changes.

DT-0135 complete:32 tests PASS;1 unchanged memory test deselected. Copied templates
select1min/30sec/15sec and preserve explicit overrides. Actual plans choose
Global1min,Mekong1min,Japan15sec;147/149/132 source file stats unchanged. Four
shell syntax checks PASS. No actual scientific raster conversion. See VR-0181.


### Explorer COG integration (DT-0134, 2026-11-17)

Maintainer explicitly approves COG display/native interaction integration on
existing feature/package-builder, including tests/browser/benchmarks/docs and
commit/push. Codex owns Explorer reader/Tile/Scene/controller/selection/Pins
integration and tests. Preserve model-grid NetCDF science, exact assigned native
P5/P95, Gallery methods and source data. No converter/package changes or COG
regeneration. Automatic Grid for overview/decimated display; Catchment only for
compatible non-decimated native COG with catmxy. Window-only native boundaries;
bounded caches and explicit fallback. No overlapping open Issue/PR found.

DT-0134 complete:396 tests plus3 subtests PASS;1 existing Windows SKIP. Actual
Japan native7products/3pixels exact;0normal high-res NC accesses;22source SHA256
and stat snapshots unchanged. Actual browser/PNG/Mekong switch and single-trial
NetCDF baseline benchmark verified. Explicit global-stat/visible-window/centroid
limits documented. See VR-0180; unrelated user data/deletions remain excluded.

### COG known non-target skips (DT-0133, 2026-11-17)

Maintainer confirms bifprm.nc and legacy rivclim/rivpar containers are outside
conversion scope and must skip without ERROR. Codex owns converter planning,
focused tests/docs/records on existing feature/package-builder with commit/push.
Explicit exclusion reasons avoid opening or generating these inputs, even with
--force; count as SKIP and successful exit when no target errors exist. Unknown
or malformed conversion-target rasters retain failure behavior.28 focused tests
PASS;1 unchanged large-memory case deselected. Actual Mekong shell:0 PASS/50 SKIP/
0 UNSUPPORTED/0 FAIL, SUCCESS/exit0;47 COGs and source file stats unchanged.
No numeric conversion/mask/Overview algorithm changes. Details:VR-0179.

### Map format tools and NetCDF-to-COG (DT-0132, 2026-11-17)

Maintainer explicitly approves format-tool rename and new numeric COG generator
on existing feature/package-builder, including commit/push. Codex owns tracked
script_format_conv templates/Mekong copy, common converter, focused tests,
reference paths, registry usage/docs/research. Preserve untracked map workflows,
scientific values, Binary/NetCDF algorithms and all workflow_stage fields.
No Explorer COG reader, Package Builder behavior/catalog change or full Japan
conversion. Acceptance: exact chunk read-back, coordinates, multiband/NoData,
average-vs-nearest overviews, atomic/overwrite/memory and existing conversion
regressions.54 related tests plus10 subtests PASS; actual Japan four small-window
COGs pass strict validation/native bytes and preserve source hashes. Metadata-only
inspection accepts46 installed raster files; bifprm table is explicitly unsupported.
512MiB artificial plane passes320MiB RSS guard (observed162.5MiB). No concurrent
agent claims/open Issues/PRs found. Details and knowledge-gap review:VR-0178.

### gosh_test mek01/mek02 maintenance (DT-0131, 2026-11-17)

Maintainer explicitly approves minimal upkeep on existing feature/package-builder,
including commit/push. Codex owns only the two maintained Mekong runners, their
README/isolated tests and records. Keep mek01 nextxy_noedge.bin versus mek02
nextxy.nc intentionally different; retain test-mek_1deg matrices and all scientific
Namelist settings. Resolve mek01 root from script location; derive exact mek02
annual NetCDF cleanup names from CVARSOUT and configured years. Existing Restart,
log and bookkeeping cleanup unchanged. Three isolated tests PASS; before/after
Namelists byte-identical; no real model execution or data deletion. See VR-0177.

### Explorer all-or-none grid lines (DT-0130, 2026-11-17)

Maintainer requests all native computational edges below30 cells on both axes,
and no grid when either axis spans30 or more. Codex owns scene/UI/tests/docs on
approved feature/package-builder; existing commit/push scope retained. Disable
unrelated adaptive degree graticules; keep axes, selection and catchment outlines.
54 related tests PASS; real Japan29/30/31 spans and browser29/30 verified;
PNG29/30 visually inspected. Data and unrelated user changes excluded.
Details and knowledge-gap review:VR-0176.


### Explorer equal value-range classes (DT-0129, 2026-11-17)

Maintainer explicitly replaces population quartiles/sextiles with4/6 equal
intervals between min/max in selected Linear/Log space. Codex owns shared River
styles/UI/config/preset wiring/tests/docs on approved feature/package-builder;
commit/push scope retained. Separate River Area Scale; full-reference native area
extrema; manual color ranges separated from full-reference width; physical legend
labels and cache population isolation. Legacy IDs retained with disclosed new
meaning; no source-data, model, Background, static Gallery or bifurcation changes.
376 tests plus3 subtests PASS;1 Windows SKIP. Actual Japan all4 scale/class
combinations, native-value invariance, browser Linear4/Log6 and PNG verified.
Details and knowledge-gap review:VR-0175.

### Map Explorer automatic river detail (DT-0128, 2026-11-17)

Maintainer correction supersedes area-based ranking as too aggressive. Auto now
caches native zero-incoming-nextxy source-cell flags and omits only their outgoing
links when visible headwater count > threshold5000. Every non-headwater link stays;
no area ranking, recursive pruning or remaining-link target. All links opt-out and
same JSON keys retained. Native Japan oracle:52142 heads omitted;79528/131670
retained, versus previous5000. Zoom562/562 restored with255 heads.48 related tests
PASS. Scope stays Explorer display/tests/docs on feature/package-builder; data,
Inspector, selection and scientific classifications unchanged. Details VR-0174.

### Map bin2nc overwrite and high-resolution coverage fixes (DT-0127, 2026-11-17)

Maintainer reports s02 interactive y followed by converter exists/--force error.
Bounded follow-up on existing feature/package-builder: Codex fixes only per-file
Shell overwrite authorization in template/Mekong and the current untracked local
Japan copy; no scientific conversion/format change or data overwrite performed.
7 tests plus2 subtests PASS including real temporary NetCDF overwrite and skip.
Maintainer follow-up adds full-list existence preflight/count summary and one
Overwrite all prompt: Yes approves selected outputs; No/Enter retains per-file
confirmation.8 tests plus4 subtests PASS including27-file bulk overwrite and
unselected-output preservation. Updated stale CWD test fixtures and a stub that
previously ignored the converter's existing-output guard. See research/records/validation_runs/VR-0173.md.

### Map Explorer dataset switching (DT-0126, 2026-11-17)

Latest Explorer UI follow-up adds independent Channel Pixels Opacity (0–100%,
5% steps; default100%) to Overlay Display Settings, JSON and shared browser/PNG
RGBA.77 related tests PASS; actual Mekong browser100/50/0% verified. User source
products are unchanged/excluded; existing feature/package-builder publication
scope retained. Details/knowledge-gap review VR-0172.

Latest maintainer follow-up: every loaded/switched supported map defaults to
p01-f04b; only bundled Mekong uses the Gallery extent. Other maps retain their
full native extent; missing preset inputs keep usable coarse fallback/status.
19 related tests PASS; actual Japan/global/Mekong switch sequence PASS with
all3 required overlays ON. Observed loads9.52s/28.47s/0.55s; no source-data edits.
Existing feature/package-builder scope/publication retained; details VR-0172.

Follow-up: regenerated visual.nc was present but rejected because the reader
expected units1 rather than canonical CSV units code. Accept code only for visual
while retaining legacy1; assignment validation remains strict. Three installed
maps now report p01-f04b missing=[]; Mekong startup applies p01-f04b. Native
classes match direct NetCDF reads; tests/record in VR-0172. Source data unchanged;
newly user-generated NetCDFs and unrelated scripts/deletions excluded from commit.

Maintainer follow-up: place infrequently used Load Map controls behind a header
Map dataset toggle beside Settings panel; initially hidden and independent of
Visualization/Inspector modes. Existing branch and publication scope retained.

Maintainer approves in-session Map Dataset controls, bundled Mekong no-dialog
startup across launchers, coherent Explorer replacement with Pins confirmation,
JSON mismatch rejection, tests/browser/real-map checks, docs and commit/push on
existing feature/package-builder. Codex owns Explorer controller/launcher/config
and associated tests/docs/research records. No scientific data/model changes,
new branch, new server per switch or real-data generation. Start clean61dfe5f2,
equal to refreshed remote; main coordination and open Issues/PRs checked with no
overlap. Acceptance: synthetic dimensions/extents/failure/state/session tests,
actual installed TE-Japan/coarse/Inspector/PNG/browser and return to Mekong;
optional high-resolution checks with the actual products. Subsequent maintainer
steering explicitly requires high-resolution NetCDF in Japan, Mekong and global
maps. Extend native block readers/selection to prefer validated NetCDF, preserving
Binary compatibility for legacy/missing optional fields and lazy I/O; no restoration
or scientific-data changes.
Implementation complete:345 tests plus3 subtests PASS,1 real-Windows SKIP;
actual browser/Japan native17-pixel selection/Inspector/PNG/OSM/Pins/return and
lazy global coarse startup verified.433 map metadata entries unchanged.12 unrelated
inp deletions excluded. Details and knowledge-gap review: VR-0172.

### Package Additional Data Import / Diff (DT-0125, 2026-11-17)

Maintainer explicitly approves implementation, tests, documentation and commit/push
on existing `feature/package-builder`. Codex owns `package/` tools/tests/catalog,
package/design documentation and task research records. Use one catalog with an
optional exclude_patterns column; preserve six existing fields. Shared read-only
selection/comparison, one-time ordinary-file Import, two-stage conflict approval,
Git/ignore/path protections and atomic verified copies. No real-data Import,
external-store edits, assembler, scientific conversion or model changes. Acceptance:
small temporary fixtures for selection/status/interaction/safety, plus actual
read-only store Diff when available. No overlapping open repository Issues/PRs
were found; starting tree clean at3199920e, equal to refreshed project remote.
Implementation complete:28 tests PASS; real symlinked-store read-only Diff and
Dry-run select273 source-only files (1811422147 bytes); independent inventory
and330 source metadata checks pass. No real Import or assembler. See VR-0171.

### Explorer UI and statistics (DT-0120, 2026-11-17)

Maintainer authorizes the six UI/Inspector/P3-P97/selection refinements, automated
and actual browser/PNG validation, commit and push on existing feature/package-builder.
Owner Dai Yamazaki; Codex implements. Starting93e425d0 matches fetched origin;
open Issue/PR searches found no overlapping work. Scope: visualization/map_explorer,
related documentation and research evidence. Scientific input/model/Gallery scripts
remain unchanged. Implementation106a41aa published to feature/package-builder.
All six changes implemented;283 tests +3 subtests PASS, actual
Mekong/browser/PNG verified,248 protected hashes unchanged. Explicit Gallery/legacy
exceptions and10 pre-existing research-link failures documented. Design/acceptance:
Explorer DESIGN.md DT-0120; [VR-0166](../research/records/validation_runs/VR-0166.md).


### Explorer background, selection and view (DT-0119, 2026-11-17)

The maintainer explicitly assigns subsequent Explorer work to the existing
feature/package-builder branch after main integration and requests commit/push
at completion, overriding the attachment's no-publication instruction. Owner:
Dai Yamazaki; Codex implements/tests/publishes. Bounded scope:
visualization/map_explorer background/overlay/Inspector/view controls, relevant
map-reader usage metadata, documentation and research evidence; no scientific
data, core-model, Gallery-script or additional-data-store changes. Starting
1a734f7b equals fetched project branch; open GitHub Issue/PR overlap searches
returned none. Acceptance: synthetic contracts, complete Explorer regression,
actual Mekong native comparison, browser rendering and PNG inspection.

Implementation 60fcbee7 published to feature/package-builder; 277 tests and 3
subtests PASS, actual Mekong/browser/PNG verified, source data unchanged. Known 10
pre-existing research-link failures are documented. Evidence: [VR-0165](../research/records/validation_runs/VR-0165.md).
This branch's status remains a proposal until integrated/published through the
maintainer workflow; main is not a push target.


### Parallel research-log integration (2026-11-16)

The maintainer authorizes reconciliation of university main and local
feature/package-builder research records. Integrate main into the existing
feature branch without rewriting either history. Retain main IDs;
runoff records become DT-0118, VR-0164 and EV-0526..EV-0531. Both full histories
and measured narratives are preserved; see the commit-scoped
[ID mapping](../research/records/decisions/ADR-0013-reconcile-parallel-research-ids.md).
After reviewing the resolved state, the maintainer explicitly authorized the
merge commit and push to feature/package-builder (EV-0533). Main is not a push
target. No model/scientific or additional-data changes are part of conflict
resolution.


### Scientific Unit Catchment Inspector (DT-0117, 2026-11-16)

Maintainer authorizes Inspector redesign plus orange solid native / subdued
dashed computational highlights, and explicitly requests commit/push of completed
accumulated Explorer work on main (starting75bc362f). This supersedes prior
no-publication requests for DT-0113–0116; retain their historical work/evidence.
Owner Dai Yamazaki; Codex implements/publishes. No branch, scientific-data or
core-model changes. Added2x2 native outlet/area/Fortran-ID/click summary,
geometry/fldhgt profile, cached regional graph counts/true optional IDs,
renderer-deduplicated bifurcation incidence and persistent collapsed diagnostics.
204 PASS/0 FAIL/0 SKIP; actual browser/PNG, all10 Mekong layers and independent
1049 total/1 direct upstream check pass;251 protected hashes unchanged.
Three registry rows gain reader-usage evidence; workflow_stage unchanged.
Published implementation and accumulated DT-0113–0116 work in
[47cf2574](https://github.com/global-hydrodynamics/cmf_v5_beta/commit/47cf257492f9af53846358bbd6bc12172be972aa); origin/main verified. Existing SSH authentication used; no force-push. See
[guide](../visualization/map_explorer/README.md),
[design](../visualization/map_explorer/DESIGN.md),
[VR-0163](../research/records/validation_runs/VR-0163.md).


### Selected catchment visibility (DT-0116, 2026-11-16)

Maintainer requests double selected boundary width and yellow outlet/link with
endpoint arrow. Implemented on same main retaining prior dirty work:3px dashed
pink native boundary, yellow selected ring/link and15px downstream endpoint
triangle. Browser and PNG use same stored endpoints; no selection/data changes.
16 targeted tests PASS; Mekong228-pixel selection and PNG visually verified.
No commit/push. See [VR-0162](../research/records/validation_runs/VR-0162.md).


### Channel Pixels placement and preset labels (DT-0115, 2026-11-16)

Maintainer requests Channel Pixels in Overlays and removal of duplicate preset
ID prefixes. Codex implemented on current main retaining DT-0113/0114 work;
no commit/push. Same saved key and high-resolution rendering conditions; one
widget after Unit Catchment Boundaries, with disabled-state explanation.
Canonical Gallery text unchanged; f03c/f05f dropdown names have one ID prefix.
3 targeted tests PASS and actual browser verified. See
[VR-0161](../research/records/validation_runs/VR-0161.md).


### View controls, River gradients and seven Gallery choices (DT-0114, 2026-11-16)

Maintainer authorizes all five requested groups on current main75bc362f, equal
to freshly fetched origin/main; retained uncommitted DT-0113 work. Owner Dai
Yamazaki; Codex implements. No branch change, commit/push or scientific/Gallery
input edits. Added three River gradients (eight visible palettes), visibility-
first Overlay controls, Square/Landscape/Portrait plus Custom and exact-span
center navigation, seven visible presets with legacy IDs callable, and muted
pink dashed native / light-gray cased solid computational selection styling.
Center translation letterboxes undistorted geography when latitude changes;
old JSON retains exact extent. Inspected Gallery code and actual seven renders,
including f01d context, f02a curves and f03c continuous shade/four width groups.
186 PASS/0 FAIL/0 SKIP; actual browser menus/colors/layout/center/navigation and
PNG styles/legend verified; native64/98=228 pixels versus coarse64/97=287 pixels
independently confirmed;251 protected digests unchanged. Windows/global
performance unclaimed; existing direction-head/sampling budgets remain explicit.
See [guide](../visualization/map_explorer/README.md),
[design](../visualization/map_explorer/DESIGN.md),
[VR-0160](../research/records/validation_runs/VR-0160.md).
Local review proposal; no publication. Supersedes DT-0113's five-choice menu and
prior selected-style presentation while retaining its Overlay/height behavior.

### Overlay styles, map height and River palette menu (DT-0113, 2026-11-16)

Maintainer authorizes autonomous Overlay/UI improvements plus exact five River
palettes on current main75bc362f; initial worktree clean, equal to fetched origin/main.
Owner Dai Yamazaki; Codex implements. No commit/push, branch change, scientific
inputs, Gallery assets/scripts or model/preprocessing changes.
Implemented ordinary catchment-boundary color, explicit Channel dashed/Overland
dotted styles, Outlet0–20px, Uniform/Channel Width selector retaining stored-width
quartiles, and actual viewport-bounded geographic frame with legend below.
River menu is exactly Shades_rainbow/Turbo/Blues/YlGnBu/plasma; old palettes stay
rendered/named until replaced, Gallery colors and Background menus unchanged.
165 PASS /0 FAIL /0 SKIP; actual Mekong browser all5 palettes, mixed styles,
Outlet0/4/10/20, width modes, native295-pixel selection, pan/wheel/box/reset/tap,
tall/wide/zoom/small desktop and PNG/JSON checked. Legend bottom721px within760px
small desktop;251 protected hashes unchanged. Windows/global performance unclaimed;
extremely thin map longitude labels may crowd. See
[guide](../visualization/map_explorer/README.md),
[design](../visualization/map_explorer/DESIGN.md), and
[VR-0159](../research/records/validation_runs/VR-0159.md).
Local review proposal; changes remain uncommitted.

### River display controls (DT-0112, 2026-11-16)

Maintainer authorizes autonomous River refactoring on current main f78591bd;
Dai Yamazaki owns scope, Codex implements over retained dirty DT-0109/0110/0111.
No commit/push, branch, scientific-input, model/preprocessing or Gallery changes.
Implemented conditional color controls;9 palettes; independent color-only limits
and full-reference area widths; clearer Continuous/Quantiles/Six Log/Fixed mapping;
fresh continuous-log/area-width defaults; numerical main Arrow Size0–20px with
pixel-consistent PNG and old boolean7px migration. JSONv2/CSV presets retain
explicit historical quartile blues and continuous shade-rainbow/six-width styles.
144 PASS /0 FAIL /0 SKIP; actual Mekong browser modes/limits/classes/arrows0/5/10/20,
base width, Gallery presets, PNG and numerical JSON confirmed. All12 pre-change
Gallery main coordinate/color/width arrays exact;251 protected hashes unchanged.
See [guide](../visualization/map_explorer/README.md),
[design](../visualization/map_explorer/DESIGN.md), and
[VR-0158](../research/records/validation_runs/VR-0158.md).
Windows/global performance remain unclaimed. Local review proposal; uncommitted.

### Working Background display controls (DT-0111, 2026-11-16)

Maintainer authorizes all four corrective controls on current main f78591bd;
Dai Yamazaki owns scope, Codex implements over retained uncommitted DT-0109/0110.
No commit/push, branch, source-data, model/preprocessing or Gallery-script changes.
Implemented raster-only opacity0–100%, high-res-only visual10/7 channel image,
10 inherited-uparea/terrain palettes and Gallery/Linear/Log with automatic/manual
physical limits. Gallery defaults remain exact; native selection stays unchanged.
JSONv2 gains optional active highres_style/background_opacity; older files load.
116 PASS /0 FAIL /0 SKIP; actual Mekong browser100→30, all four requested
catchment palettes, channel restriction/restoration, elevation Linear0–50m and
Log1–50m, independent styles, GUI PNG/JSON checked. 251 protected hashes unchanged.
Windows execution/global performance remain unclaimed. See
[design](../visualization/map_explorer/DESIGN.md),
[guide](../visualization/map_explorer/README.md), and
[feature matrix/evidence VR-0157](../research/records/validation_runs/VR-0157.md).
Changes remain uncommitted for review; status is a local proposal.

### Background-dependent Grid selection (DT-0110, 2026-11-16)

Maintainer authorizes this explicit rule change on current main f78591bd with
DT-0109 still uncommitted and retained; owner Dai Yamazaki, Codex implements.
No commit/push, branch, scientific-data or model/preprocessing changes.
Coarse Raster/No Background now select geographic containing grid; every
High-resolution Raster selects native catmxy. Both use that selected cell's
native catchment, rectangle, attributes and downstream link. Inspector separates
method/geographic grid/raw assignment/selected grid. Background-rule and tile
changes reassess the last click; high-res missing assignments never fall back.
80 tests pass; actual Mekong and browser switch without re-click verified:
coarse ix64/iy97 (287 pixels) versus assigned ix63/iy97 (295 pixels). PNG geometry
matches browser selection; 251 protected files unchanged. See
[design](../visualization/map_explorer/DESIGN.md),
[guide](../visualization/map_explorer/README.md), and
[VR-0156](../research/records/validation_runs/VR-0156.md).
Changes remain uncommitted for review; this status is a local proposal.

### Map Explorer Background hierarchy (DT-0109, 2026-11-16)

Maintainer authorizes autonomous work on current main f78591bd; Dai Yamazaki
owns the scope, Codex implements. Scope: map_explorer Background UI/configuration,
existing CSV presets, tests/docs and evidence. No commit, push, branch change,
scientific renderer/data, model/preprocessing or Gallery changes.

Implemented two-stage Coarse / High-resolution Raster variable selection,
retained independent choices and session styles, applicable common Color Settings,
tile availability/fallbacks, legacy JSON projection and p01-f05e preset. Existing
native assignment selection/overlays stay independent. JSON remains version 2
with optional background_ui; active style/choices persist, inactive style profiles
remain session-local. 74 tests pass; actual Mekong modes, browser switching,
PNG and browser JSON save/reload reviewed. 251 protected files unchanged.
See [design](../visualization/map_explorer/DESIGN.md),
[guide](../visualization/map_explorer/README.md), and
[VR-0155](../research/records/validation_runs/VR-0155.md).
Changes remain uncommitted for review; this status is a local proposal.

### Map Explorer v3 UI refinement (DT-0108, 2026-11-16)

Maintainer authorizes autonomous work on current main bb36a2ec; owner Dai
Yamazaki, Codex implements. Scope: existing map_explorer app/scene/selection,
related tests, README/DESIGN and evidence. No branch change, commit, push,
Gallery/data changes or numerical preprocessing/model execution.

Implemented fixed Lon/Lat without pointer tooltip, explicit Bifurcation labels,
background-independent native assignment selection and ordinary boundary overlay,
separate dashed assigned coarse-cell rectangle in browser/PNG, and 1-based
(Fortran) inspector labels. Existing JSON keys/presets/readers remain unchanged.
61 tests pass; actual Mekong coarse/None/elevation clicks, selection retention,
Overlay labels, Inspector and exported PNG reviewed. Tile mosaics/global-scale
performance and Windows execution remain outside this validation. See
[design](../visualization/map_explorer/DESIGN.md),
[guide](../visualization/map_explorer/README.md), and
[VR-0154](../research/records/validation_runs/VR-0154.md).
Changes remain uncommitted for maintainer review; this status is a local proposal.

### Map Explorer v2 Gallery integration (DT-0106, 2026-11-16)

Maintainer authorizes autonomous extension on current `main`, starting at
`78bf975f`; Dai Yamazaki owns the project and Codex implements. Scope is the
existing map_explorer app, tests/docs and evidence. No branch change, commit,
push, Gallery modifications, map writes or model/preprocessing execution.

Implemented independent Background / River Network / Overlay controls,
metadata-discovered high-resolution tiles, inherited unit catchments, terrain
and native-neighbor elevation difference, outlet vectors, stable full-network
area quartiles/six log classes/continuous/fixed styles, direction heads,
channel/overland bifurcations, outlets, regional centroid guides and true
assignment boundaries. PNG uses the same scene; v2 JSON retains v1 loading.
Mac/Windows launchers and existing coarse-map functionality are preserved.

34 tests pass, including the original 23 and actual Mekong/Gallery comparisons.
Browser combined views, resizing, native inspection and PNG/JSON saving checked;
exported PNG visually reviewed. All 250 protected map/Gallery hashes unchanged.
Mekong has 382 unique valid bifurcations (77 channel, 305 overland). A single
local check measured startup 0.154 s, first difference/vector view 0.285 s,
and cached rendering 0.008 s; these are not global performance guarantees.
Automatic tile mosaics, bifurcation picking and periodic global centroid guides
remain deferred. See [design](../visualization/map_explorer/DESIGN.md),
[user guide](../visualization/map_explorer/README.md), and
[VR-0152](../research/records/validation_runs/VR-0152.md).
Changes remain uncommitted for maintainer review.


### Interactive Map Explorer (DT-0105, 2026-11-16)

Maintainer-requested autonomous specification/implementation/testing on the
existing `main` checkout; owner: Dai Yamazaki (maintainer), Codex implements.
Starting revision: `fc97d485`. Scope: independent read-only local browser app
under `visualization/map_explorer/`, a concise visualization-index link and
project/research evidence. No branch creation/switch, commit, push, model/map
changes or existing Figure-workflow changes. The request explicitly authorizes
proceeding from design into implementation without another approval gate.

Implemented Panel/Bokeh GUI: lazy Binary/NetCDF rasters, stored nextxy/noedge
selection, local/flexible links, pan/zoom and extent controls, 1-based native
cell inspection, area styling, Matplotlib PNG and JSON settings save/load.
The design precedes application implementation; see [DESIGN](../visualization/map_explorer/DESIGN.md)
and [user guide](../visualization/map_explorer/README.md). An ignored app-local
virtual environment is provisioned without changing the shared environment.
Mekong and synthetic tests: 23 pass. Actual browser interaction and exported
PNG were visually inspected; 105 source/data hashes remain unchanged. GUI
locking and image-color issues found during browser checks were fixed.
High-resolution rasters, bifurcations, basin tracing and global-scale performance
validation are deferred. Evidence/limits: [VR-0151](../research/records/validation_runs/VR-0151.md).
Follow-up at maintainer request: Mac `.command` and Windows `.bat` desktop
launchers select a map folder, use existing Python environments and choose an
available loopback port. Mac wrapper startup and folder-dialog console fallback
were checked; Windows execution remains unverified on this macOS workstation.
Implementation and this status proposal remain uncommitted for maintainer review.


### Repository migration consistency cleanup (DT-0104, 2026-11-15)

Maintainer-approved working branch: `main`; owner: Dai Yamazaki (maintainer),
Codex implements. Starting revision: `8d557898`. Scope: classify migration
references, correct confirmed active path/navigation errors, distinguish
historical records, remove the obsolete GitHub Actions configuration and
retain manual checks. Preserve the existing README edit. No physics, data,
reference outputs, new test framework, directory reorganization, package
assembler, commit or push is authorized. Acceptance: focused path/syntax and
existing component tests; local-link and history/data preservation checks;
no active workflow files. Implementation appeared in an external commit
`9f08956e` during validation; the agent did not commit/push. Focused root checks
and 29 existing unittest cases pass; completion records are appended for review.
Findings and manual checks are in
[the migration audit](migration_consistency_audit.md); evidence is in
[VR-0150](../research/records/validation_runs/VR-0150.md).

## Published migration baseline

Root src/gosh/adm relocation to tracked legacy/ and util consolidation into
tools/ were published in `29b889c4` (v5beta_initial_setup), inherited by current
main at `8d557898`. DT-0102 and DT-0103 documentation/research files are tracked.
Those completed moves are not pending work. Current model/configuration/run
paths are src_main/, config/, gosh_test/ and tools/. Optional etc/ and
map/src/ workflows remain legacy or require individual v5 review.

Automated GitHub Actions is temporarily disabled by this cleanup pending a
small, reproducible v5 regression suite. Tests and their reference inputs
remain; use [manual validation](migration_consistency_audit.md#manual-checks-retained-from-the-retired-workflow).

## Historical project and status snapshots

The following inherited task descriptions, old branch assignments, v4 Issues,
master refs and publication proposals describe their original coordination
context. They do not register current work on old feature branches or imply
that formerly uncommitted migrations or CI remain pending/active. Preserve
this evidence; current assignments and automation status are above.

### Development and distribution design documentation (DT-0103, 2026-11-15)

Maintainer-assigned bounded documentation task on the current `main` checkout;
owner: Dai Yamazaki (maintainer), Codex implements. Scope: install the supplied
[maintained design](development_and_distribution_design.md), align current
README/policy links and write concise external contribution guidance; append
evidence under research. Acceptance: preserve the supplied specification,
separate planned/current behavior, verify documented existing test commands,
check changed links and research records. No model/workflow implementation,
package assembler, data relocation, new tests, commit or push is authorized.
The pre-existing directory relocation and DT-0102 utility changes are preserved.
Documentation is prepared for review: original specification body preserved;
19 CTL and eight Mekong checks pass, map registry valid, local links and research
records checked. Packaging/regression acceptance choices remain in KG-0036.
See [ADR-0010](../research/records/decisions/ADR-0010-development-and-distribution.md)
and [VR-0149](../research/records/validation_runs/VR-0149.md).

### Shared utility consolidation (DT-0102)

Maintainer-assigned bounded v5-beta task on the current `main` checkout after
repository migration; owner: Dai Yamazaki (maintainer), Codex implements.
Scope: move root `util/Makefile` and `util/igetday.F90` directly into `tools/`,
update dependent tracked paths and documentation, preserve calendar logic and
research IDs, and record evidence. No commit or push is authorized. Acceptance:
compile with v5 `config/Mkinclude`, compare pre/post stdout and calendar results,
check dependent shell calls, clean/ignore behavior and stale path references.
Untracked legacy relocation and other existing work remain outside this task.
This is a task-specific work claim, not a re-registration of historical projects.
Completed implementation and focused validation: 108 exact pre/post cases and
eight actual caller invocations passed; executable cleaned; no commit/push.
Unmanaged legacy callers retain historical paths and remain outside scope.
See [the utility guide](../tools/README.md) and
[VR-0148](../research/records/validation_runs/VR-0148.md) for findings and validation.

### p02-f04 flood-depth visualization (2026-11-14)

The maintainer assigned this bounded addition to the existing
`manual-automation` branch. Owner: Dai Yamazaki (maintainer); Codex implements.
Scope: add f04a `flood_depth-raster` and f04b `flood_depth-downscale_1min` for
the 2001-09-01 `flddph` snapshot over 102–108°E, 9–15°N, reusing the existing
Tutorial guide01 downscaling workflow and displaying the 1-minute `flddif`
background in gray. Main files: `visualization/output_analysis/` f04 entry
point, plotting implementation, project README, catalog, and project-local
figures; no model or map-data generation changes. Acceptance: verify units,
time, dimensions, masks, output orientation, and the downscaler inputs; render
and visually inspect the two panels and assembled Figure. Gallery publication
is outside this assignment unless separately authorized.

Completed 2026-11-14: reused the existing 2001-09-01 `flddph` sample and ran
`downscale_flddph_trib.F90` for 102–108°E, 9–15°N at 1-minute resolution.
Saved the assigned 360 × 360 result as a dated NetCDF sample and rendered the
two panels plus a side-by-side Figure. Native and downscaled valid depths range
from 0 to 17.878 m and 0 to 17.526 m, respectively; the common 0–20 m scale
contains all values. Both panel PNGs have identical map and colorbar bounds;
the combined Figure was visually inspected. The existing downscaler compiled
with four REAL(8)-to-REAL(4) conversion warnings in coordinate calculations.
The maintainer subsequently authorized Gallery publication of p02-f01 through
p02-f04; the selected combined Figures and their README/catalog references
were synchronized.

### Subbasin Color and basin/network context (2026-11-13)

The maintainer assigned this bounded addition to `manual-automation` and
requested commit/push on completion. f01d reads the prepared Mekong
`subcol-30000.bin` directly with the same pastel palette as f01c; f01 defaults
to a four-panel 2x2 grid using the existing physical sizing/layout helpers.
The follow-up adds thin black original-basin-ID boundaries and a gray
`nextxy_noedge` missing-cell overlay, retaining finite terminal codes.
README/catalog describe display indices versus IDs and the upstream-area
increment threshold. Binary orientation/masks, categorical palette and layout
checks pass; the final Figure was visually reviewed. f01a-c scientific scripts,
f02, map generation, tutorials and Gallery snapshots are unchanged. Owner:
Dai Yamazaki (maintainer); Codex implements. See
[VR-0146](../research/records/validation_runs/VR-0146.md).

### Headless f02b trial (2026-11-12)

Maintainer requested this bounded trial on `manual-automation`, owned by
Dai Yamazaki with Codex implementation. f02b omits both local and curved
flexible arrowheads; thickness scaling, endpoints and extent are preserved.
The b panel and composite are regenerated; a/c PNGs remain byte-identical.
Five sizing scenarios pass. See
[VR-0144](../research/records/validation_runs/VR-0144.md).

### f02 option naming update (2026-11-12)

Maintainer-assigned naming follow-up on `manual-automation`, owned by Dai
Yamazaki with Codex implementation: a `connect_type`, b `enhance_tickness`,
c `enhance_color` (exact requested spelling). Filenames, titles, wrapper,
README/catalog and active examples now agree; all PNGs regenerated. Plotting
content is unchanged, verified by exact non-title pixel/source comparisons
and five three-panel sizing scenarios. See
[VR-0143](../research/records/validation_runs/VR-0143.md).

### Three-panel line river map revision (2026-11-12)

The maintainer assigned p01-f02's three-panel revision to the current
`manual-automation` branch, owned by Dai Yamazaki with Codex implementation,
and explicitly authorized commit/push after verification. Scope: f02 wrapper,
panel scripts/helpers, tracked project figures, README/catalog and necessary
naming examples; no Gallery publication. Acceptance: all panels use
102–109°E, 10–17°N; f02a has stronger black local/orange flexible arrows;
f02b has black area-scaled enhanced thickness; f02c uses shade-rainbow arrows
over categorical dark-gray bsncol; aligned canvases and readable exports.
All four PNGs are generated; five sizing scenarios pass across three panels,
including exact extent, full-link counts, foreground encodings and aligned
geometry. The composite was visually reviewed. See
[VR-0141](../research/records/validation_runs/VR-0141.md).

The maintainer's follow-up retains the current **99–109°E, 9–19°N** extent,
superseding the initial bounds above. Targeted refinements reduce orange
flexible-arrow heads and increase f02a curvature, keep f02b shaft scaling with
standard-size heads, and darken f02c's categorical background. All four PNGs
are regenerated; exact prior width/color/coordinate comparisons and five
three-panel sizing scenarios pass. See
[VR-0142](../research/records/validation_runs/VR-0142.md).


### Three-panel raster river map revision (2026-11-12)

The maintainer assigned this bounded task to `manual-automation`, owned by
Dai Yamazaki with Codex implementation, and requested commit/push after checks.
f01 now contains Upstream Area (`uparea`), original Basin IDs (`basin`), and
soft Basin Color indices (`bsncol`); the elevation and width panels are removed.
All three panels reuse the verified explicit colorbar-slot layout and have
identical map geometry. The README and catalog distinguish original IDs from
display indices and reference the actual regional-map preparation code.
Three f01 sizing scenarios and five f02 scenarios pass; f02 PNGs regenerated
byte-for-byte unchanged. Gallery and map/model sources remain unchanged. See
[VR-0139](../research/records/validation_runs/VR-0139.md) for evidence and limits.

The maintainer's follow-up requests a display-only pseudo-log categorical legend
for f01b: IDs 1–20 have individual expanded slots; higher IDs have compressed
intervals and representative labels. Map colors, raw IDs and geometry remain
unchanged. Three sizing checks pass with no overlapping legend labels; the map
pixels exactly match the prior Figure. See
[VR-0140](../research/records/validation_runs/VR-0140.md).

### Visualization method naming and discovery (2026-11-12)

The maintainer assigned this bounded refactor to `manual-automation`, owned by
Dai Yamazaki with Codex implementation, and requested commit/push on completion.
The development guide now defines stable method/option identifiers and semantic
discovery; the catalog, river-map entry points, six panels, titles, and eight
PNGs use consistent names. Both workflows and five f02 sizing scenarios pass;
six-panel baseline comparisons preserve scientific content and axes geometry.
Gallery, model/map tools, and historical evidence remain unchanged. See
[VR-0137](../research/records/validation_runs/VR-0137.md) for naming mappings,
semantic-discovery review, and validation details.

The maintainer subsequently clarified that f02 is **Line River Map**
(`line_river_map`); vector visualization is a distinct future method. Active
resources, titles, catalog and naming examples now use this corrected name;
the implementation and virtual-colorbar layout are unchanged. See
[VR-0138](../research/records/validation_runs/VR-0138.md).

### Bounded p01-f02 layout experiment (2026-11-12)

The maintainer explicitly assigned this task to `manual-automation`, owned by
Dai Yamazaki with Codex implementation, and authorized commit/push after checks.
Scope: shared f02 map/colorbar layout, river-map README, and three regenerated
project PNGs; preserve scientific plotting, Gallery, and the shared guideline.
The virtual-colorbar experiment passes five real-panel sizing/export scenarios:
both default map rectangles are 968x968 pixels on identical 1393x1188 canvases,
with aligned real/hidden colorbar axes. See
[VR-0136](../research/records/validation_runs/VR-0136.md) for evidence and limits.
This records the bounded assignment, not a change to other registered projects.

After reviewing the successful alignment, the maintainer approved promoting
virtual colorbars to the common visualization rules on 2026-11-12, on the same
`manual-automation` branch. The guideline and f02 documentation now agree;
plotting behavior and generated images are unchanged. See
[ADR-0009](../research/records/decisions/ADR-0009-virtual-colorbar-layout.md).

### Tutorial01 manual-authoring milestone (2026-11-08)

Tutorial01 now has a standalone educational GOSH script and beginner manual at [`tutorial/tutorial01-get_started/`](../tutorial/tutorial01-get_started/); manual design, reset tooling, assessment, original drafts, and developer-only manual-generation evidence are separated under `design/`. The standard beginner build command is `make all` from `src_main/`, for either a new or existing executable. The 40-day Mekong simulation completed in a disposable checkout, and reset preserved `config/Mkinclude`. The manual defines `cmf_root`, shows verified repository and data listings, explains setup prompts and required actions, and introduces the map/runoff/matrix before their GOSH settings. Tutorial01 now uses `PROJ` and isolates results under `out/${PROJ}/`; rerun and developer-reset checks preserved sibling projects, input data, and configuration. The shared agent instructions remain evolving defaults. Python package installation remains optional; the setup script was tested in diagnosis/decline mode. This is not release-package validation, scientific validation, or Linux portability evidence. See the [tutorial collection](../tutorial/README.md), [contributor guide](../tutorial/how_to_develop_tutorials.md), [development plan](tutorial_development_plan.md), DT-0083–DT-0088, and VR-0126–VR-0131.

The documentation reorganization project was completed and merged to `master` in PR #121; it is no longer active. Map modernization continues under Issue #122. Research logging is a separate, cross-project case-study activity; its current framework edits use `feature/map-data-tools` by maintainer instruction, but the research activity is not tied to that feature branch and has no dedicated Issue. Historical work is not reconstructed in this status table.

| Project / scope and coordination record | Owner | Persistent working branch | Main modules or files | Current progress | Potential conflicts | Next actions |
| --- | --- | --- | --- | --- | --- | --- |
| Python Flood Depth and Duration downscaling package — retain the tributary-aware Depth method, port the legacy Duration workflow, and provide a copyable Mekong sample. | Dai Yamazaki (maintainer); Codex implements | `feature/package-builder` | [Project plan](downscale_flddph_python_port_plan.md); `tools/downscale_flddph/`; `visualization/output_analysis/`; `tutorial/guide01_workflow_example/`; DT-0159 / VR-0205, DT-0160 / VR-0206, DT-0161 / VR-0207, DT-0162 / VR-0208, DT-0163 / VR-0209. | The standalone Python Depth package and independent Mekong sample are complete; active p02-f04 and Guide01 runtime paths use Python/NetCDF. Flood Duration is ported alongside Depth and matches unchanged Fortran references on the 2001 Mekong case. The regenerated Depth sample remains pixel-identical to its baseline. Both workflows and their sample products are documented and cataloged. | Preserve the legacy Fortran reference and scientific behavior; keep the sample package self-contained and ignore regenerable `out/` inputs/intermediates. | Test other maps/resolutions and calendars before making broader compatibility claims; these are separate validation tasks. |
| CaMa-Flood v5 model source and simulation workflow modernization — isolate legacy v4 code and establish independently buildable v5 model/run examples; no GitHub Issue by maintainer direction. | Dai Yamazaki (maintainer); Codex implements approved stages | `feature/gosh-refactor` | [Phase 0/1 plan and validation](model_source_workflow_plan.md); `src_main/`; `gosh_test/`; `inp/test-mek_1deg_nc/`. | Phase 0 and Phase 1A–1D plus individual Binary/NetCDF map-input support are implemented and locally validated on macOS. Separate Binary-only and NetCDF-enabled builds work. Mixed-map 40-day Mekong tests (one variable NetCDF, network-only NetCDF, and all nine core map inputs NetCDF) completed; all five output variables matched the all-Binary baseline bitwise. Converter output was read back and verified exactly. The clarified contract limits individual NetCDF input to variables already read through the legacy Binary path; ECMWF-specific `elevslope` / `mask_slope` remain consolidated-NetCDF-only and produce explicit errors in individual-file mode. The two legacy consolidated slope-reader handle defects have now been corrected: each read uses an open `CRIVPARNC` handle, without changing equations or the individual-file contract. These checks were rerun after the clarification. In three 40-day comparisons, Binary versus NetCDF runoff and Binary versus NetCDF output matched bitwise for `outflw`, `storge`, `sfcelv`, `flddph`, and `fldfrc`. The annual-NetCDF workflow completed 2000 (366 records) and 2001 (365 records), carrying the Binary restart into year two; 731 records total. Runoff conversion is exact for all 731 source float32 fields. Model output metadata was corrected for `cell_methods` and dimensionless `fldfrc` units. Restart variables are now documented in `variable_table/restart_variables.csv`; a separate two-year NetCDF-Restart run completed with exact `outflw`, `storge`, and `sfcelv` agreement against Binary-Restart output. Binary Restart CTLs are generated from the current Namelist and registry; Float64 files use an explicitly lossy Float32 visualization copy because standard GrADS Binary CTLs read 32-bit floats. Synthetic checks cover Float32/Float64, normal/storage-only, and optional restart fields. GrADS runtime reading could not be verified because the local OpenGrADS executable lacks a required dynamic library. These are operational/I/O checks, not scientific validation or broad platform support. Interactive workstation setup is now available through root `s01-setup_fortran.sh` and `s02-python_setup.sh`; both diagnose first, require confirmation for local changes, and leave `adm/Mkinclude` untouched. See the setup section in the project plan and VR-0119. The tutorial plan now requires interactive researcher review between source/data investigation and specification approval. Tutorial 02 has a researcher-approved four-experiment design at [the experiment spec](../tutorial/tutorial02-mekong_netcdf_4exp/tutorial_design.md): Default, No Bifurcation, Kinematic Wave, and No Floodplain; `DT=600`; adaptive stepping for Local Inertial and fixed stepping for Kinematic Wave. All four required annual runoff files (2000–2003) are Git-tracked; the branch currently tracks 2000–2005. Hydrograph and annual-maximum daily-mean discharge comparisons are specified. All four experiment scripts and visualization tools are implemented; all 16 annual segments (2000–2003) completed on macOS with NetCDF runoff, maps, output, and Restart handoffs. Each experiment produced 1,461 daily records with continuous represented dates; the selected-site hydrograph and annual-maximum figures were generated. Simulated reverse flow occurs at Prek Kdam in both Local Inertial cases; the Can Tho Default/No-Bifurcation series differ throughout 2001–2003. No observed discharge validation is claimed. The updated source evidence, result summaries, figures, and unresolved scientific interpretation questions are in [the experiment specification](../tutorial/tutorial02-mekong_netcdf_4exp/tutorial_design.md), DT-0078, DR-0062, and VR-0123. The beginner README and package assembly remain future work.| Legacy `src/` and `gosh/` remain unchanged. NetCDF build has only been exercised on macOS/Homebrew; Linux portability, MPI, `heatlink/`, `sediment/`, and `ICI/` remain unvalidated. The derived NetCDF sample's inclusion in a future v5 downloadable package is undecided because a v5 packaging workflow is not established. No suitable consolidated NetCDF fixture is available, so runtime use of `LSLOPEMOUTH` / `LSLPMIX` in legacy mode remains unverified despite the handle fixes. The current-outflow reader discrepancy was corrected in commit `87abfddf`; the post-fix diagnostic effect has not been runtime-validated (KG-0029). | Retain a fixture-based test of the legacy consolidated route and optional groundwater, mean-sea-level, and MPI paths for a later task (KG-0027); review the Float32 visualization-copy behavior for Float64 Restart (KG-0030); no separate post-fix runtime check is planned per maintainer decision; source-level alignment is documented in KG-0029; decide whether to include `inp/test-mek_1deg_nc/` in a future downloadable v5 package; validate the build on Linux when available. Future Driver/Coupler design goals and open execution-order questions are recorded in [the model-source plan](model_source_workflow_plan.md#future-work-driver-and-coupler-architecture); no interface change is authorized. |
| Runoff input data tools modernization ([Issue #126](https://github.com/global-hydrodynamics/CaMa-Flood_v4/issues/126); [PR #127](https://github.com/global-hydrodynamics/CaMa-Flood_v4/pull/127)) — improve runoff workflow reproducibility, metadata, tests, and usability. | Dai Yamazaki (maintainer); Codex implements explicitly assigned phases | `feature/runoff-data-tools` | ERA5-Land workflow: `inp/ERA5-Land_download/`; product registry: `inp/runoff_datasets.csv`; user guide: `inp/README.md`; phase evidence: `docs/runoff_data_inventory.md`; model contract: `src/cmf_ctrl_forcing_mod.F90`. | The approved Runoff Input Data Tools changes from `feature/runoff-data-tools` were merged to `master` in PR #127. The registry, reproducible ELSE_GPCC Mekong sample workflow, ERA5-Land download/conversion tools, and associated examples are integrated. Follow-up local v5 work adds the derived annual NetCDF Mekong sample under `inp/test-mek_1deg_nc/`; it is registered separately and reuses the `test-mek_1deg` grid/input matrix. End-to-end model validation of new products is recorded in the model-source project, not treated as completion of every runoff science question. KG-0019 and the ERA5-Land source/metadata questions KG-0022–KG-0024 remain as recorded. | Historical `feature/runoff-data-tools` work is merged; current v5 model I/O work is tracked under `feature/gosh-refactor`. Scientific interpretations in the open knowledge gaps remain unresolved unless explicitly stated in their records. | Resolve the open runoff source/metadata questions when authoritative evidence is available; decide v5 distribution packaging for the derived annual NetCDF sample with the model-source project. |
| Map data/tools modernization ([Issue #122](https://github.com/global-hydrodynamics/CaMa-Flood_v4/issues/122)) — map metadata, conversion, and processing tools. | Dai Yamazaki (maintainer); Codex implements assigned tasks | `feature/map-data-tools` | Map project plan: `docs/map_data_tools_plan.md`; migration details: `docs/map_params_migration_plan.md`; map metadata and conversion files under `map/`. | Standard channel parameter, permanent-water area, non-MPI bifurcation, and MPI map-preprocessing workflows are implemented in v5 `map/tools/`; the permanent-water migration preserves legacy output on the Mekong sample and is intended for post-processing, not current simulation input. `standard`/`small_basins` preserve the former `normal`/`MaxMPI` Mekong basin groups and 4/8/16 region maps byte-for-byte. The renamed dropped-bifurcation diagnostic follows model-local vector membership; x01 runs it once on the largest requested count and cleans the temporary basin map on success and failure. s04 can now optionally write `check_bif_bsnmod_mpi.bin` with the legacy basin-change and bifurcation-endpoint classifications before MPI region assignment; focused regression compares both records with the legacy outputs. It writes `bifcol_mpi.bin` from MPI-aggregated basin IDs (independent of process count N, but dependent on `normal`/`MaxMPI` aggregation mode), plus only numbered `mpireg-N.bin` region maps. It runs `analysis_mpi_dropped_bifurcation.py` once on the largest numbered map requested in `MPI_COUNTS`; the count is representative, not guaranteed to maximize dropped connectivity. The optional `analysis_mpi_region_color` can manually create `bsncol_mpi-N.bin` from a selected region map; s04 does not invoke it. No `mpireg.bin` alias is generated. s01-s05 use consistent STEP/SUCCESS/ERROR banners with simulated failure-path coverage. Model execution through `gosh/` and changes to `src/` are outside the current map-tools construction milestone. An incidental build-only probe is recorded in VR-0044; it does not block this milestone. The maintainer confirms `map/src/` is historical v4 and must be preserved; legacy workflows retain `diminfo_` names. v5 uses `ROFFTAG` for paired `diminfo_`/`inpmat_` names and `HIRES_TAG` for high-resolution selection. Allocation Phase B migrated the flow-gauge, dam, and level-gauge allocation tools into `map/tools/` with shared map I/O, explicit single-area `HIRES_TAG` selection, and v4 regression baselines; committed and pushed as `ef9fec9`; see `docs/map_allocation_migration_plan.md`. All five GRDC, GRanD, and MLIT list CSVs present in `map/data/` are designated for Git tracking under their existing names. This does not include source workbooks or unrestricted source databases. `GRanD_alloc+Mekong.csv` supplements the GRanD list with several recently constructed Mekong dams added through Yamazaki Laboratory research; row-level sources and review date are not documented; the v5 level-gauge wrapper now uses the approved `MLIT_LevelGauge_allocated.csv`, while the legacy v4 wrapper remains unchanged. | Legacy v4 interfaces and v5 workflows must remain distinct. Any future model-source or `gosh/` integration is a separate task. | Consider any future scientific changes to legacy thresholds only under separate approval and validation; recover row-level provenance for Mekong GRanD additions if needed. Multi-area allocation is not a required follow-up for the initial migration. Matrix and permanent-water tools process multiple areas by source inspection; full package-scale integration remains pending. Model-side bifurcation integration is now implemented on `feature/gosh-refactor`: simulation accepts the authoritative map-root `bifprm.csv`, NetCDF-enabled builds also accept `<MAPDIR>/netcdf/bifprm.nc`, and legacy `bifprm.txt` remains supported; focused I/O and Restart checks are recorded in VR-0115. Row-level sources for the added Mekong dams remain unresolved. Independent scientific validation is not part of Phase B. The five current list CSVs are designated for tracking. MPI model-runtime pairing with `mpireg-N.bin` and process count belongs to a separately scoped future simulation-workflow task; the model-side bifurcation-table integration is complete as recorded in VR-0115. Preserve `map/src/` and reconcile this branch-local status when publishing. |
| CaMa-Flood v4-to-v5 research case study (cross-project activity; no dedicated Issue) — evidence-linked record of discussions through validation across successive projects. | Dai Yamazaki (maintainer; primary framework user); Codex assists with record maintenance | No research-specific branch. Current framework update: `feature/map-data-tools`, by explicit maintainer instruction. | Canonical record set: `research/`; policy: `AGENTS.md`; protocol: `research/study_protocol.md`. | Framework approved. Git-based documentation and map-tools stage narratives are recorded; the pre-documentation parent commit is tagged. `EV-0001` and the current task are in the event log. Earlier ChatGPT discussion details remain queued for maintainer-supplied sources. | Research records span project boundaries; preserve the same `research/` history when branches change or merge. Initial use is single-maintainer, with ordinary Git handling and no locking system. | Continue significant event logging across projects. Review the pending stage/branch-name caveat and discussion summaries; specify concrete v4/v5 task comparisons and resolve package-baseline identity and human-participant ethics before formal evaluation. The map-tools project remains ongoing. |

## Coordination requiring maintainer decisions

| Decision | Current state | Next action |
| --- | --- | --- |
| Comparative study protocol | Four evaluation dimensions are maintainer-approved; concrete comparable tasks, rubrics, and v4 package identity remain to be specified | Define task-based evidence and baseline before comparative claims or participant evaluation |
| Dashboard publisher | Maintainer responsibility; named publisher not yet assigned | Assign the person responsible for reconciling and publishing rows to `main` |
| Supported validation configurations | Baseline version, compiler matrix, and required datasets not yet agreed | Record acceptance checks in the project plan and status, or in an Issue if one is used |

## Approved updates awaiting publication

The v4/v5 build configuration separation is implemented on `feature/gosh-refactor`: legacy Makefiles retain `adm/Mkinclude`, while v5 model and map-tool Makefiles require `config/Mkinclude`. The default v5 templates and setup guide are in `config/`. GitHub Actions now creates the ignored active configuration from the tracked GNU template in its disposable checkout, installs GNU Fortran and NetCDF-Fortran, and requires the v5 model and regional map-tool builds plus existing map checks; a local clean-checkout build passed. The active configuration remains untracked. See the build setup section in `docs/model_source_workflow_plan.md`.

Map data/tool work is tracked by Issue [#122](https://github.com/global-hydrodynamics/CaMa-Flood_v4/issues/122). Research logging is a cross-project activity with no dedicated Issue. This dashboard copy is an uncommitted proposal until reconciled with `origin/main`. The B2.4 migration records MPI preprocessing and diagnostics; historical `map/src/` tools and tracked Mekong binaries were not modified. Phase C exposes four shared analysis tools under descriptive names (`analysis_river_point_info`, `analysis_upbasin`, `analysis_subbasin`, `analysis_river_node_latlon`) and a portable `script_params/` command/example sequence; the former `script_analysis/` bundle is retired. The Mekong sample uses a 30,000 km2 subbasin threshold, ID 0 for modeled cells below threshold, and station-labeled `upbasin-<GRDC_ID>.nc`; the historical `map/src/` source tree remains unchanged. CTL generation is now exposed through `script_format_conv/s09-write_ctl.sh`. The Phase C specification update and its 65-test validation are recorded in DR-0043 and VR-0070; the earlier migration and sample-output milestones remain in VR-0068 and VR-0069.

High-resolution area handling contracts are documented in `docs/map_data_tools_plan.md`: allocation is intentionally single-area; matrix and permanent-water aggregation support multiple areas by source inspection. Multi-area package-scale integration validation is pending and is not claimed as completed. The previous wording that treated multi-area allocation itself as an unresolved defect has been narrowed; see `research/records/knowledge_gaps/KG-0014.md`.


DT-0121 branch-local scope: maintainer authorizes WSL launcher and session Pins,
comparison/CSV, automated and actual Mekong GUI verification, commit/push on existing
feature/package-builder. Owner Codex; implementation complete,305 tests plus3 subtests PASS and1 Windows
end-to-end SKIP. Actual Mekong/browser/PNG/CSV verified;248 protected hashes unchanged.
See visualization/map_explorer/DESIGN.md and VR-0167. Publication is to this project
branch only; Windows end-to-end still requires a Windows host.

DT-0121 published on feature/package-builder in `1e2b472e3d4749b2f5cbee4f4bd7f98be801663b`; EV-0545 records normal
push. Windows real-host QA remains unverified; unrelated TE-Japan deletions excluded.

DT-0122: maintainer authorizes investigation/fix of background Auto limits to valid
P5/P95, including Gallery/legacy entry paths, and nonpositive-only Log fallback0.01.
Owner Codex on existing feature/package-builder; scientific inputs read-only. Plan
and scope in visualization/map_explorer/DESIGN.md; inherited attributes remain distinct
from native pixels, manual limits and River coloring preserved.

DT-0122 completed:315 tests plus3 subtests PASS;1 existing Windows SKIP. Ordinary,
Gallery preset and old-JSON Auto now use the same P5/P95 valid reference. Actual
Mekong/browser/PNG verified;248 protected hashes unchanged. See VR-0168 for root
cause (legacy forced minimum), exact ranges and retained masks/units/manual bounds.

DT-0122 published on feature/package-builder in `d77ae9da3b2a73aa8dfb176bcf282894b55f2b4b`; EV-0549 records
normal push. Existing5010 session was preserved; verified preview uses5011.

DT-0123: maintainer authorizes initial p01-f04b + Overland ON on existing
feature/package-builder. Codex owns app startup/tests/docs; canonical preset and
scientific inputs unchanged. Acceptance: startup/fallback/save-load and actual GUI.

DT-0123 complete:28 focused tests PASS and actual fresh Mekong browser verifies
p01-f04b + Overland ON. Missing inputs retain usable map; saved settings unaffected.
See VR-0169. Canonical preset/scientific data unchanged; unrelated deletions excluded.

DT-0124 (maintainer-approved extension on feature/package-builder): f04a Channel
only; f04b Channel + Overland. All p01 River Map/Explorer display sources now use
complete nextxy. Blue→Navy exactly matches Gallery anchors and defaults in
p01-f03a/f04b. Regenerated f02–f05 and Gallery copies; updated docs/catalog and
legacy JSON migration. Codex owns these visualization files; scientific inputs
read-only, unrelated23 TE-Japan deletions excluded. Final evidence: VR-0170.

DT-0124 complete:332 tests +15 subtests PASS,1 Windows SKIP; final74 palette
checks PASS. Actual Mekong/browser and four combined figures visually checked.
213 protected hashes unchanged. Research retains10 pre-existing broken links.

DT-0154: maintainer-approved Tutorial 11 GFM acquisition/3-second workflow on
existing feature/package-builder; Codex owns Tutorial 11 scripts, tests, compact
metadata/inspection Figure and linked research records. Acquire 2021-07-15,
4–8°E/49–52°N, morning pass only; preserve external old/ and model maps; keep
raw rasters/environments outside Git. Acceptance: actual acquisition, native
mask/overlap/20×20 alignment checks, offline full replay, visual inspection,
documentation and normal commit/push. No model evaluation or Gallery publication.
See [the workflow/results note](https://github.com/global-hydrodynamics/cmf_v5_beta/blob/97ad15c591eb17fe33f3a9e9fce9032b0cb8ba2d/tutorial/tutorial11-event_evaluation/gfm_3sec_workflow.md).

DT-0154 complete: actual 37-COG acquisition and 4800×3600 conversion; 13 focused
tests and all-cell checks PASS, communication-blocked full replay bitwise equal
for all 13 fields. Figure rendered/reviewed; 204,586 old-tree metadata entries
unchanged. Code/docs/small metadata/Figure only enter Git. VR-0200 records the
scientific limits and 14 unchanged baseline research-link failures.


DT-0155 complete: maintainer-authorized Tutorial 11 Step 12 ERA5-Land runoff
preparation on the existing `feature/package-builder` branch. Codex inspected
20 raw and 20 converted files plus retained logs; 480 hourly labels, source and
output grids and units were recorded. Added the p12 Prompt, Tutorial-local
`runoff_dataset.csv` (same schema as the shared registry), Step 12 metadata and
Survey/Work Reports. Step 13 owns Input Matrix preparation/validation; Step 14
owns simulation setup and GOSH script creation. No redownload, reconversion,
Input Matrix generation, runoff-algorithm change, model run or data publication
was performed. KG-0019 remains open. Changes were committed and pushed; local
ERA5-Land data remain ignored.


DT-0156 complete: maintainer-authorized Tutorial 11 Step 13 runoff Input Matrix
preparation on `feature/package-builder`. Generated the regional 111 × 91
ERA5-Land matrix/diminfo pair for `map/Rhine_15min/` with the existing shared
generator and a reproducible map-local wrapper. The Survey Report transcribes
the generated diminfo verbatim and explains each line; actual NetCDF coordinates,
map dimensions/outer edges, matrix indices and representative river cells were
checked. No model run or scientific runtime-reader validation was performed;
KG-0019 remains open. Generated map binaries remain ignored.

DT-0161 complete: maintainer-authorized extension of the standalone Python
downscaling package on `feature/package-builder`. Added single-record
little-endian Float32 Binary snapshots, NetCDF-first map selection with
missing-file-only Binary fallback, per-file format/source metadata, and
independent tributary/backwater and permanent-water switches. The standard
package and copied Mekong sample are synchronized. The six representative
Mekong runs passed: default ON/ON exactly matches the tracked output; both
cross-format combinations are exact; Tributary OFF/Permanent ON exactly matches
the unchanged basic Fortran implementation; all four option combinations keep
the same valid-cell mask. Sea/background rendering is white in the standalone
sample. Other regions, map families, resolutions, and edge cases remain
unvalidated. See [the package plan](downscale_flddph_python_port_plan.md),
DT-0161, and VR-0207.

### Tutorial11 synthesis preparation (DT-0174, historical snapshot)

Maintainer authorizes bounded documentation/retired-reference cleanup and three
retrospective syntheses on existing feature/package-builder; explicitly excludes
input-version/SHA reconciliation. Codex owns Tutorial11 contracts, reports,
availability metadata and necessary retired-test/entry references plus research
records. No data retrieval/recalculation, new model/analysis/figure execution,
fingerprint rewrite or environment installation. Existing dy environment supports
13 passing synthetic GFM contracts. Step24 remains final; Step25 canceled.
See the [preparation record](../tutorial/workflow01-event_based/AI_work_report/00_synthesis_preparation.md).
Changes remain uncommitted for review; four pre-existing Shell mode edits kept.


### Tutorial11 Shell configurability (DT-0175, historical snapshot)

Reviewed22 Shell entry points;21 active workflows now have annotated researcher
settings with actual CLI/Namelist forwarding. Existing JSON/CSV ownership and
default scientific choices are retained. Tutorial AGENTS section10 makes the
Human-Configurable, AI-Executable convention normative for future local work;
shared tutorial adoption is proposed only. All22 Shell syntax checks,21 stubbed
configuration invocations,13 focused GFM tests and8 default-image comparisons
pass. No model/acquisition/full peak run; unavailable-data/OSM limits remain.
See [configuration Work Report](../tutorial/workflow01-event_based/AI_work_report/00_shell_configurability.md)
and VR-0218. Prior edits preserved; no commit/push in this follow-up.


### Python guidance from maintainer drafts (DT-0176, historical snapshot)

Maintainer authorizes this bounded documentation task on existing
feature/package-builder. Codex owns docs/python_design.md and python_style.md,
root/index and directly relevant guide/Skill links plus research records.
Preserve supplied draft structure, scientific/default behavior and component
contracts; no Python/Shell/Fortran edits or retroactive formatting. Design owns
workflow/scientific/configuration contracts; Style owns local presentation.
Existing root line-length/approval/validation rules remain intact. No overlapping
open Issue/PR found; origin/main registry inspected without branch switching.
Documentation checks and limits are recorded in
[VR-0219](../research/records/validation_runs/VR-0219.md);15 existing unrelated
research errors remain. Changes are uncommitted for review; no publication.


### Tutorial11 Fig03c source readability (DT-0177, historical snapshot)

Maintainer requests the new Python conventions for the existing Fig03c Python
file on feature/package-builder. Codex edits only that implementation plus required
work/log/research records; no overlapping work claim was present. Workflow
header/docstrings, stage headings and continuation indentation are improved.
Compilation and executable AST equality excluding docstrings pass; no scientific
processing/rendering. See the [Step03c Work Report](../tutorial/workflow01-event_based/AI_work_report/03c_gfm_classification.md)
and VR-0220. Source defaults/data/figures are preserved; uncommitted for review.


### Tutorial11 Python documentation/style (DT-0178, historical snapshot)

Maintainer authorizes the bounded all-script readability pass on existing
feature/package-builder. Codex owns19 target Python files and required
consolidated report/log/research records;20 reviewed with compliant f03c unchanged.
No overlapping open Tutorial11 Issue/PR found; remote refs inspected without a
branch change. No functional refactor, Shell/product/metadata/scientific-report
change or analysis run. All20 syntax/normalized AST/signature checks and19
isolated CLI help comparisons pass. Existing15 research errors remain.
See the single [Work Report](../tutorial/workflow01-event_based/AI_work_report/00_python_readability.md)
and VR-0221. Changes remain uncommitted for review.


### Japanese flood-event case study (DT-0179, historical snapshot)

Maintainer authorizes the existing scientific-results report reconstruction on
feature/package-builder. Codex owns that report and directly required work/log/
research records; no overlapping open Issue/PR found. Six chapters present all16
completed Step outcomes with14 existing figures and17 tables, retaining all8
Survey tables. Each Step links scientific and execution evidence. No source,
data, metadata, figures, computation or input/SHA revalidation changed.
[Case study](../tutorial/workflow01-event_based/AI_survey_report/00_scientific_results.md)
and [execution account](../tutorial/workflow01-event_based/AI_work_report/00_synthesis_preparation.md)
record document checks and limits (VR-0222). Existing15 research errors remain;
changes are uncommitted for review. No separate main report or external submission.


DT-0179 maintainer-reviewed finishing (2026-11-24): quantitative Executive Summary,
readable result precision and five scientific synthesis themes added; each
separates findings, hypotheses and proposed tests. Six chapters,16 Steps,
14 figures,17 tables and70 reference destinations retained. Documentation-only
checks PASS; no scientific rerun. VR-0223;15 unrelated registry errors persist.
Existing changes remain uncommitted for review on feature/package-builder.


DT-0180 (2026-11-24), approved bounded documentation follow-up on existing
feature/package-builder: [English case study](https://github.com/global-hydrodynamics/cmf_v5_beta/blob/d424a4ad2d69745acb7d72e1465c401a52e64d18/tutorial/tutorial11-event_evaluation/AI_survey_report/00_scientific_results_en.md)
created with6 chapters16 Steps14 original figures17 tables and9 references.
Scientific uncertainties and five findings/hypotheses/test themes preserved;
82 local/internal links and13 external URL checks PASS (VR-0224). Japanese
edition and scientific products unchanged. No new analysis or Word/PDF export;
15 unrelated registry errors persist. Uncommitted for maintainer review.


DT-0181 (2026-11-24), approved Tutorial11 directory/path maintenance on existing
feature/package-builder:10 processing and11 plotting Shell entry points moved
to run_script/ and plot_script/; process document migrated to
[Tutorial11 README](../tutorial/workflow01-event_based/README.md).
Root anchors and active references repaired; settings/implementations/scientific
reports/modes and pre-existing deletions preserved.21 syntax checks,126 isolated
path/settings probes,3 no-op argument captures and114 guidance links PASS
(VR-0225). Existing environment and frozen-report link limitations are in the
[consolidated work record](../tutorial/workflow01-event_based/AI_work_report/00_directory_organization.md).
No scientific rerun or compatibility wrappers. Uncommitted;15 prior registry errors.


DT-0203 (2026-11-26), NetCDF-first map registry filename update on existing
feature/package-builder: numerical map `filename` values use standard `.nc`
names; converter and CTL consumers derive `.bin` compatibility names while
retaining Binary record metadata. Input matrices now have only generic
`diminfo_<ROFFTAG>.txt` / `inpmat_<ROFFTAG>.nc` registry rows; the Mekong
`test-1deg` pair resolves through that generic entry. Maintainer's manual
exclusion of `_noedge` and `_grid` from variable names was preserved. Registry
and sample validations plus five focused tests pass (VR-0247); tests requiring
`netCDF4` or `pytest` were unavailable. No scientific values or map data were
changed. Work remains uncommitted.

### Paired INPMAT metadata redesign — DT-0228 (2026-11-28; historical snapshot)

`diminfo_<ROFFTAG>.nml` now separates map geometry (`&DIMINFO`) from actual
runoff-grid dimensions, bounds, ordering, and paired INPMAT name (`&INPUTDIM`).
The Parameter input-matrix generator is the authoritative producer. Both model
initialization and per-input readers parse and validate both groups. Regional
map generation no longer creates a default matrix implicitly; users run the
configured Parameter s01 workflow after regionalization. Legacy positional
DIMINFO is excluded from `s31-txt2meta.sh` because its missing runoff-grid
metadata cannot be reconstructed; `s32-meta2txt.sh` retains reverse export for
v4. Mekong sample descriptors, tests, and documentation were updated. Fortran
input-reader tests passed 44/44; Mekong NetCDF generation and focused metadata,
conversion, CTL, and sample validators passed. See [DT-0228](../research/records/DT-0228.md),
[VR-0275](../research/records/validation_runs/VR-0275.md), and [the metadata
contract](../variable_table/map_metadata_spec.md#diminfo-rofftag-nml-simulation-dimension-information).
Working tree remains uncommitted.


### Python dependency audit — DT-0215 (2026-11-27)

Direct requirements now explicitly name Pillow, requests, and param where maintained code imports them. Added release-date-based 2024 and 2022 profiles and an audit report. The 2024 profile passed `pip check` and focused NetCDF, GeoTIFF, colormap, map-metadata, Tutorial 11, and native-verified COG checks in isolated CPython 3.12.3. The 2022 profile passed focused core checks in isolated CPython 3.10.8, but Rasterio 1.3.4 could not build on this Apple Silicon host because its PyPI source archive has no compatible wheel and build/GDAL requirements are absent. Existing minimum bounds and `s02-python_setup.sh` remain unchanged; automatic fallback is not enabled. See [the dependency survey](python_dependency_audit.md) and [DT-0215](../research/records/DT-0215.md).

### Python 2024 compatibility fallback — DT-0216 (2026-11-27)

The root Python setup attempts standard requirements first and makes one resolver-based fallback to the 2024 profile after installation or validation failure. It validates `pip check`, principal imports, and CMF `shade_rainbow`, and reports the selected profile/Python version. Follow-up testing found that reusing a partially updated environment left `panel-material-ui` behind with incompatible Panel/Bokeh requirements. DT-0217 fixes this by installing the fallback in a clean `.venv`, preserving the old environment until validation and restoring it if the replacement fails. The 2024 profile is not a cross-platform guarantee. See [DT-0216](../research/records/DT-0216.md), [DT-0217](../research/records/DT-0217.md), and [VR-0263](../research/records/validation_runs/VR-0263.md).

### Python environment activation — DT-0218 (2026-11-27)

`s02-python_setup.sh` creates new `.venv` environments with the `(cmf50)` prompt and updates existing activation scripts/configuration without reinstalling packages. `s03-activate_cmf_pyenv.sh` independently registers the `cmfpy` alias in Bash or Zsh startup configuration. On macOS Bash it preserves and uses the first existing login file in Bash's priority order; elsewhere it uses `~/.bashrc` or `~/.zshrc`. It preserves unrelated shell settings and reports conflicting aliases without replacing them. Focused temporary-HOME and temporary-venv checks passed on macOS; see [DT-0218](../research/records/DT-0218.md) and [VR-0264](../research/records/validation_runs/VR-0264.md).

### Legacy Python compatibility follow-up — DT-0219 (2026-11-27)

CMF Colormaps now falls back to the separately installed `importlib_resources`
backport when `importlib.resources.files` is unavailable in Python 3.8. The
package support declaration is unchanged: Python >=3.9 and Matplotlib >=3.7.
Cloud Codex's completed Linux Docker experiments are recorded separately from
the local current/2024 regression checks. Python 2022 and 2020 remain
experimental probes; β02's official setup fallback remains the 2024 profile.
See the [compatibility handoff](python_legacy_compatibility_handoff.md),
[dependency audit](python_dependency_audit.md), [DT-0219](../research/records/DT-0219.md),
and [VR-0265](../research/records/validation_runs/VR-0265.md).

### ERA5-Land runoff interval attribution — DT-0278 (2026-12-10)

Converted ERA5-Land forcing now labels each interval by its start time while
retaining the source valid-time accumulation differencing. The planner includes
the final next-day source boundary, and NetCDF products contain explicit time
bounds. Global two-day, Japan hourly, and Tutorial 11 Rhine products were
regenerated and source-checked; bounded synthetic Daily/Hourly model-reader
checks passed. The Rhine-specific map/Input Matrix were unavailable, so Step
14 and downstream Rhine results were not rerun and still use the earlier time
attribution. Branch-local work is not a public release or package validation.
See [DT-0278](../research/records/DT-0278.md) and
[VR-0325](../research/records/validation_runs/VR-0325.md).

### Sequential Python requirements fallback — DT-0251 (2026-12-02)

`s02-python_setup.sh` now tries standard, 2024, 2022, and 2020 profiles in
order. Each profile uses a fresh temporary virtual environment; only a profile
that passes installation, `pip check`, required imports, and the colormap check
is promoted to `.venv`. Existing `.venv` contents remain intact until a
replacement is validated. The 2024 profile remains the official β02 fallback;
2022 and 2020 remain experimental attempts. All attempts use the selected
Python 3.10+ interpreter, so the 2020 attempt does not reproduce the separately
verified CPython 3.8 environment. See [DT-0251](../research/records/DT-0251.md)
and [VR-0299](../research/records/validation_runs/VR-0299.md).

### Reservoir operation scheme refactoring — Phase 1 data/preprocessing layout (DT-0301; 2026-12-18)

Phase 1 centralizes shared reservoir data under `map/data/reservoir/`: the
processed global GRanD allocation list and tracked provenance README are
Git-managed; GRSAD and ReGeom remain ignored and are registered as distinct
Package Additional Data directory selections. The maintainer confirms GRSAD
CC0 redistribution and ReGeom CC BY 4.0 attribution. The local GRSAD tree's
published-version mismatch remains disclosed. Exact comparison confirmed that
all 7,246 `tmp/` files and all 7,246 archive members duplicate the retained
series; cleanup removed those copies and `.DS_Store` (314,428,421 bytes).
The distinct Mekong allocation extension is under
`map/mekong_15min/data/`; the shared reservoir allocator is in
`map/tools/script_reservoir/` with a map-local Mekong wrapper. Allocation
algorithms and the legacy v4 `map/src/` workflow are unchanged. The Phase 1
plan also formalizes the later annual-activation, bounded MPI, output-layout,
long-term forcing, same-cell tie-break, and inflow-semantics decisions; none
of those later model features is implemented here. Focused package-selection,
wrapper, and research-record validation is recorded in DT-0301/VR-0347.
Package Additional Data catalog and documentation were updated, but the
external data store and full package build were not modified or validated.
See the [maintained design and phased plan](reservoir_operation_scheme_design.md),
[Phase 1 Work Report](reservoir_operation_phase1_work_report.md),
[DT-0301](../research/records/DT-0301.md), [ADR-0019](../research/records/decisions/ADR-0019-reservoir-phase-1-decisions.md),
and [VR-0347](../research/records/validation_runs/VR-0347.md).

### Reservoir operation scheme refactoring — Phase 0 survey/design (DT-0300; 2026-12-18)

Phase 0 completed as a read-only survey. The actual local GRSAD (562 MB) and
ReGeom (63 MB) source trees were inspected without conversion, movement, or
Git staging; `/map/data/*` already excludes both datasets. The design records
the approved global shared-data location, original-format retention, package
selection after exact license clearance, header-first `dam_params.csv`,
preservation of existing operation/estimation algorithms, standard daily
`outflw` as the long-record estimation source, and reservoir-specific CSV /
NetCDF output requirements. ReGeom v1.0.0 is identified as CC BY 4.0. The
local GRSAD is a v2-named tree whose README inventory/date descriptions do not
match the inspected files; its exact provenance and redistribution terms
remain an open package gate. Static source review also leaves continuous
Year-by-Year transitions and MPI reservoir ownership/output unverified. No
code, package catalog, or dataset was modified; no build or simulation was run.
The implementation sequence is explicitly future work. See the
[Phase 0 survey](reservoir_operation_phase0_survey.md), [design and phased
plan](reservoir_operation_scheme_design.md), [Work
Report](reservoir_operation_phase0_work_report.md), [DT-0300](../research/records/DT-0300.md),
[VR-0346](../research/records/validation_runs/VR-0346.md), and open
[KG-0045](../research/records/knowledge_gaps/KG-0045.md),
[KG-0046](../research/records/knowledge_gaps/KG-0046.md), and
[KG-0047](../research/records/knowledge_gaps/KG-0047.md). This is a branch-local
design milestone, not an implementation or package-release claim.

### Reservoir operation scheme refactoring — Phase 2 naturalized simulation (DT-0302; 2026-12-18)

Added the `ext03-reservoir_operation` Phase 2 annual naturalized-flow workflow. The actual local `test-glb_1deg` contains only 731 daily Binary files for 2000–2001, so the demonstration uses 2000 as spin-up and 2001 as a separate post-spin-up year; this coverage is inadequate for long-term reservoir statistics. The existing Mekong `test-1deg` NetCDF mapping and DIMINFO match the runoff grid. A focused two-year run completed with daily 80 × 120 `outflw` NetCDF (366/365 records, `m3/s`) and chained annual NetCDF Restarts. Fresh/resume protections retain completed years and reject partial products. The three approved Phase 1 follow-ups were also completed: obsolete Rhine reservoir wrapper removal, GRSAD source README selection alongside the 7,246 intended records, and consolidation of the authoritative reservoir design. No external additional-data store, source model, shared map, or forcing data was modified. The implementation and evidence are documented in the [Phase 2 Work Report](reservoir_operation_phase2_work_report.md), [DT-0302](../research/records/DT-0302.md), and [VR-0348](../research/records/validation_runs/VR-0348.md). Phase 3 return-period statistics remain blocked on a sufficiently long compatible forcing record.


### Reservoir operation Phase 2 forcing correction (DT-0303; 2026-12-18)

The maintainer clarified that Phase 2 uses repository-tracked `inp/repo-mek_1deg/` annual NetCDF, not the sibling v4 `test-glb_1deg` Binary sample. The workflow now pairs it with `inpmat_repo-mek_1deg.nc` / `diminfo_repo-mek_1deg.nml`, defaults to 1979–2010, separates 1979–1980 spin-up from the planned 1981–2010 statistics interval, and reads annual CF-timed NetCDF runoff. A focused 2000–2001 run passed, including 366/365 daily outputs and the annual NetCDF Restart transition. The full 32-year run and downstream statistics were not executed. DT-0302/VR-0348 remain a truthful record of the superseded test-glb experiment; its ignored outputs were preserved under `out/superseded_test-glb_1deg/`. See [Phase 2 Work Report](reservoir_operation_phase2_work_report.md), [DT-0303](../research/records/DT-0303.md), and [VR-0349](../research/records/validation_runs/VR-0349.md).

### Reservoir Operation Scheme Phase 2 finalized (DT-0304; 2026-12-18)

The Mekong map resolution is documented correctly as 80 × 120 at 15 arc-minutes. The naturalized-flow workflow now resumes from the first incomplete annual run only after validating the prior year’s output/Restart handoff, and refuses to overwrite a history with later-year products after a gap. The full 1979–2010 `repo-mek_1deg` simulation completed: all 32 daily `outflw`/Restart pairs passed structural and date validation, yielding 10,957 estimation-period records for 1981–2010. Runtime was 771 seconds wall time on the recorded OpenMP 4 run; outputs remain in the ignored Tutorial output directory. This is execution and product-integrity evidence, not hydrological or estimator validation. Earlier DT-0302 text about the not-yet-run full series is a historical snapshot superseded by this completion entry. See [DT-0304](../research/records/DT-0304.md), [VR-0350](../research/records/validation_runs/VR-0350.md), and the [Phase 2 Work Report](reservoir_operation_phase2_work_report.md).

### Reservoir Operation Scheme Phase 3 parameter estimation (DT-0305; 2026-12-18)

Added reusable v5 Python estimators and map/Tutorial wrappers for annual discharge statistics, Q100, GRSAD/ReGeom storage estimates, and final header-first `dam_params.csv`. The full 1981–2010 Mekong data produced statistics for 244 allocations, 243 valid Q100 estimates, 114 GRSAD/ReGeom storage estimates, 130 legacy 37% fallbacks, and 234 final selected reservoirs; nine same-cell competitors were excluded and one constant-Qmax case was omitted. Controlled p01–p04 comparisons matched annual peaks exactly, all p03 storage values within `1e-8` million m³, and all 234 selected IDs; Qn/Q100/Qf differed only by small float32-versus-float64 intermediate precision. Products remain ignored under `tutorial/ext03-reservoir_operation/out/reservoir_parameters/`. The header-first CSV is a Phase 4 reader contract and is not accepted by the current Fortran reader. Q100 reliability and hydrological validity are not established. The then-open v4 executable/manual Qf discrepancy was reconciled in DT-0306 using the later v4 PR #105 history; the resulting follow-up is recorded below. See the [Phase 3 Survey](reservoir_operation_phase3_survey.md), [Phase 3 Work Report](reservoir_operation_phase3_work_report.md), [DT-0305](../research/records/DT-0305.md), and [VR-0351](../research/records/validation_runs/VR-0351.md).

### Reservoir Operation Scheme Phase 3 scientific corrections (DT-0306; 2026-12-18)

The focused Phase 3 follow-up documents the v4 PR #105 rationale for retaining the `2*Qn` Qf fallback, separates observed and ReGeom-scaled GRSAD percentile areas, performs one linear interpolation followed by one GRanD capacity scaling, and regularizes repeated ReGeom area coordinates in memory without averaging or discarding source storage rows. Same-cell selection now uses valid `area_Input` after total and flood storage; `UpArea_km2` remains `area_CaMa`. The 244-allocation Mekong products were regenerated from existing estimates: 114 ReGeom estimates and 130 37% fallbacks; 55 ReGeom flood-storage estimates changed (17 decreased, 38 increased; largest absolute change ≈5,601 MCM), while the 234 selected IDs and all common selected Qf values were unchanged. The final parameter values, capacity sums, and unique-cell condition passed focused checks. This is correction and numerical consistency evidence, not reservoir-operation or hydrological validation; repeated-area curve interpretation remains physically ambiguous. See [DT-0306](../research/records/DT-0306.md), [VR-0352](../research/records/validation_runs/VR-0352.md), and the [follow-up Work Report](reservoir_operation_phase3_followup_work_report.md). Phase 4 has not started.

### Reservoir Operation Scheme Phase 4 CSV interface (DT-0307; 2026-12-18)

The maintained Fortran parameter reader now consumes the header-first Phase 3 `dam_params.csv`, resolves fields by name, supports reordered and additional columns plus CSV-quoted names, validates IDs/values/storage consistency/map bounds, and converts storage units once. The Yamazaki–Funato and Hanazaki operation equations were retained. Both schemes completed focused two-day Mekong runs; the new s06 wrapper completed the full 2000 annual run and Restart chain. All 234 rows were parsed; three terminal cells have no downstream river link and remain excluded from operation, matching the previous operability rule. Duplicate IDs were rejected with field-specific errors, and the reservoir-disabled path still wrote ordinary `outflw`. This is functional interface evidence, not hydrological validation or a legacy-reader numerical parity study. See the [Phase 4 Work Report](reservoir_operation_phase4_work_report.md), [DT-0307](../research/records/DT-0307.md), and [VR-0353](../research/records/validation_runs/VR-0353.md).

### Reservoir Operation Scheme Phase 5 diagnostics (DT-0308; 2026-12-18)

Added independently configurable reservoir-specific CSV and NetCDF diagnostics while preserving ordinary gridded output and standard Restart. On the Mekong 2000 experiment, COMBINED CSV, SEPARATE CSV, and NetCDF agreed for 234 ordered reservoir records over 366 daily timestamps; all five variables, including activation status, matched between layouts. A one-day six-hour-output run confirmed timestamps at interval ends and contiguous six-hour `time_bounds`. With both dedicated diagnostic flags disabled, no reservoir-specific files were created while ordinary `outflw`, `rivdph`, `damsto`, and `daminf` maps and the standard Restart remained available. Three terminal records remain present in static metadata but are marked non-operable; fixed-reservoir run records distinguish 231 operating reservoirs from those unavailable rows. This establishes tested output contracts, not hydrological validity. Dedicated reservoir diagnostics are serial-only; Phase 6 annual activation, Restart equivalence, and MPI operation remain to be validated. See the [Phase 5 Work Report](reservoir_operation_phase5_work_report.md), [DT-0308](../research/records/DT-0308.md), and [VR-0354](../research/records/validation_runs/VR-0354.md).

### Reservoir Operation Scheme Phase 6 activation, Restart, MPI, and integrated run (DT-0309; 2026-12-18)

Implemented continuous January 1 `ConstructionYear` activation when a later model step remains. Future reservoirs keep ordinary river routing until activation; the operation ledger is initialized from the cell's existing river/floodplain storage without modifying hydraulic state. A terminal boundary is reconstructed by later Restart initialization. The s06 resume check now compares exact saved configuration bytes and parameter-file SHA-256; matching completed years validate and skip, while changed parameters/settings are rejected. A 2000–2010 Yamazaki–Funato reference experiment completed under the ignored Tutorial output root, with 4,018 daily records in `outflw`, `rivdph`, `damsto`, and `daminf`, 11 annual NetCDF Restarts, and stable 234-ID annual reservoir CSV/NetCDF diagnostics. Operable active-reservoir counts increased from 104 in 2000 to 184 in 2010. Continuous 2000–2002 outputs matched annual-Restart segments exactly. Internal physical water-balance residuals were at Float64 roundoff scale; cold-start `LiVnorm` adjustment was separately logged as an external amount, not physical inflow. A four-rank Mekong run assigned 231 operable reservoirs exactly once across regions (75/43/64/49), wrote ordinary output and Restart, and continued from Restart; small `outflw`/`rivdph` differences from serial were recorded. Reservoir-specific diagnostics remain serial-only, and neither successful execution nor balance accounting establishes hydrological validity. The 2010 segment was rerun after adding the terminal-boundary guard; its outputs were identical and no 2011 reservoir was spuriously activated after simulation end. See the [Phase 6 Work Report](reservoir_operation_phase6_work_report.md), [DT-0309](../research/records/DT-0309.md), and [VR-0355](../research/records/validation_runs/VR-0355.md).
