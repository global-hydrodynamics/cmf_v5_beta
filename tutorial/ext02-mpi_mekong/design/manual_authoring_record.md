# ext02 User Guide Authoring Record

- **Date:** 2026-12-11 (Asia/Tokyo)
- **Branch:** `feature/package-builder`
- **Development level:** L1 documentation completion
- **Primary deliverable:** [User Guide](../README.md)
- **Supporting specification:** [Manual Design](manual_design.md)

## Sources checked

The Guide was checked against `tutorial_design.md`, the Phase 1 setup and
launcher report, `s01-mpi_map_setup.sh`, `param_mpi_set_basin.py`,
`param_mpi_set_region.py`, the four experiment GOSH files, s06/f06, the
60-day experiment metadata and CSV, and the Phase 2b, Phase 3a, and Phase 3b
reports. The recorded map counts, dropped-path counts, runtime values, period,
runoff units/cadence, output labels, and validation limits come from those
existing sources. No new model run, build, map generation, or scientific
analysis was performed.

## Figures

The two supplied conceptual SVGs were copied unchanged into `sample_figure/`;
their SHA-256 checksums match the supplied files. The reviewed data-derived
Figures 01 and 06 were copied from `figure/` to `sample_figure/` so that the
Guide uses reference images while `figure/` remains the learner-output
location. The source PNGs were visually inspected during this authoring pass.

An SVG raster preview could not be produced in this environment: ImageMagick
reported a missing font, and Quick Look preview initialization failed. The
SVGs were not edited; their raw structure, labels, relative references, and
unchanged checksums were checked. Package assembly and clean learner-package
execution were not performed.

## Validation and limits

Static relative-link and image-path checks passed. The User Guide parsed to
HTML with Pandoc, its figures were present in the rendered markup, metadata
JSON parsed, the E02 registry row parsed with `manual_design_check=PASS` and
`package_check=PARTIAL`, and `git diff --check` passed. Existing Phase 1–3b
validation evidence is cited but not repeated. The Research Record validator
reported 17 pre-existing unrelated issues, unchanged from its pre-task run;
it reported no new issue for DT-0291, VR-0337, or the three new events.
The supported runtime evidence remains one macOS arm64 workstation; Linux,
WSL, HPC, repeated performance measurements, detailed cross-configuration
hydrologic comparison, scientific accuracy, and distribution validation are
not claimed.

## Phase 4 follow-up refinement

The learner guide was refined against the maintained MPI implementation,
`s04-run_MPI2_OMP2.sh`, the map-preparation tools,
[VR-0327](../../../research/records/validation_runs/VR-0327.md), and the
existing Phase 2b/3b records. It now distinguishes basin aggregation from
MPI region assignment, explains why basin-based decomposition is used,
documents the process-local pathway rule and its limits, and gives the actual
rank/thread/map settings. The performance interpretation discusses small-
domain OpenMP overheads and local MPI work only as hypotheses because no
profiling was done.

VR-0327 and the Phase 1 work report preserve setup outcomes, including the
2-rank × 2-thread smoke test and toolchain/configuration status, but the raw
setup console transcript was not retained. The guide therefore cites the
saved validation-record summary and does not present reconstructed text as a
terminal transcript. No setup, simulation, build, map generation, timing
measurement, or Figure regeneration was performed for this documentation
follow-up.

## Internal MPI design notes

On 2026-12-12, the User Guide gained an optional developer-facing appendix on
the current MPI module architecture, distributed vectors and Path arrays,
`VEC2MAP` restoration scopes, collectives, and Standalone MPI versus IFS/MPL
behavior. Statements were checked against the current MPI and utility source,
the approved MPI refactoring specification, and DT-0295/0296 and VR-0341/0342.
The supplied Concept Figure 03 was copied unchanged into `sample_figure/` and
embedded in the appendix. No model build, simulation, or runtime validation was
performed; IFS/MPL runtime behavior remains unvalidated as documented in the
existing records.
