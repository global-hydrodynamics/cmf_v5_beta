# Manual Design — ext01: Upstream Inflow Scheme

**Status:** Educational design approved by the maintainer; technical review against the current implementation completed 2026-12-09. The resulting learner manual at [../README.md](../README.md) has passed maintainer scientific and educational review. This file remains a design specification, not the learner manual itself.

**Target:** `tutorial/ext01_inflow_scheme/README.md` (English).

## 1. Audience, purpose and scope

An intermediate Extension Scheme Tutorial for users already familiar with basic CaMa-Flood operation, GOSH settings, maps, runoff, model outputs and restarts (Tutorial01/02 or equivalent). Assume a working shell and Python environment and a NetCDF-enabled model. Refer to the basic tutorials for installation and elementary commands rather than repeating them.

The manual combines a scientific introduction to upstream inflow with a reproducible Mekong example. Its narrative is **why the scheme exists → what the example tests → how to prepare and run it → how to interpret results → how to adapt it**. AI collaboration is not a prerequisite or learning objective. Do not require AI Survey Reports, AI Work Reports or learner-facing Agent Workflow Prompts.

The scheme refactoring and representative experiments are complete; this task designs the manual, not new model functionality or scientific validation. A learner-owned modified-Q experiment, detailed spatial analysis and annual water-budget assessment remain future work, not requirements of this manual.

## 2. Learning outcomes

After following the manual, users should be able to:

- Explain the scientific purpose of prescribed external river discharge and upstream-area exclusion, and distinguish external inflow from ordinary runoff.
- Inspect and select appropriate model cells for inflow locations using network position and upstream drainage area.
- Prepare and inspect a scenario-local routing overlay without modifying the shared base map.
- Prepare fixed-interval discharge inputs in CSV and optionally NetCDF, with correct point IDs, units, time semantics and coverage.
- Configure and execute the scheme using the relevant map and namelist settings, with independent experiment outputs and restarts.
- Interpret the CTRL/MASK/INFLOW comparison and distinguish format equivalence from hydrological validation.
- Identify the files and settings to change when adapting the workflow to another basin or observed discharge dataset.

## 3. Instructional sequence

### 1. Introduction to the Upstream Inflow Scheme

Start with the scientific concept, before commands or file formats. In a conventional run, runoff over upstream catchments is routed through the river network. In the example inflow application, upstream calculation cells are excluded and external discharge is supplied directly to the river of a retained receiving cell. Local runoff at that cell and other active cells continues; external Q is not partitioned between river and floodplain as ordinary runoff is. Do not imply that enabling the runtime switch automatically changes the map.

Motivations: use observed discharge or another model's discharge, focus on downstream hydrodynamics, or investigate effects of upstream discharge changes. Explain that prescribing discharge is not prescribing water level, and does not reproduce all upstream storage or backwater interactions.

Use the conceptual schematic below (not a geographic map or simulated result).

![Conventional simulation and simulation with upstream inflow](../manual_figure/inflow_concept.svg)

### 2. Overview of the tutorial experiment

Introduce the Mekong 15-minute base map, Vientiane and Ubon Ratchathani receiving cells, and Stung Treng downstream comparison site. Use the existing mask figure to orient the reader geographically. Explain that the 2000 cold-start spin-up is followed by the 2001 target year; daily discharge inputs and outputs are used in both years. All experiments have otherwise matched scientific settings and independent restarts.

| Experiment | Routing map | External inflow | Purpose |
| --- | --- | --- | --- |
| CTRL | Full base `nextxy.nc` | None | Conventional reference and source of example Q |
| MASK | Scenario `nextxy_inflow.nc` | None | Isolate effects of upstream/domain exclusion |
| INFLOW-CSV | Same overlay | CSV | Exercise prescribed external discharge |
| INFLOW-NC | Same overlay | NetCDF | Exercise equivalent input in a different format |

Explain why CTRL-derived Q is used: a self-contained demonstration without external observation downloads. These series are modeled, not observed discharge. They use cell outflow directly, not a reconstructed upstream boundary flux. Exact CTRL/INFLOW agreement is not the objective.

![Dependencies among the four experiments](../manual_figure/experiment_workflow.svg)

### 3. Preparation

Use the repository root as the working directory and set the environment used by the current scripts. The verified reference command pattern is `PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/<script>.sh`; an already activated compatible Python environment may be used instead. Show the actual required inputs as a concise tree with short roles: NetCDF-enabled `src_main/MAIN_cmf`, Mekong 15-minute Base Map including `nextxy.nc`, matching `diminfo` and input matrix, daily `repo-mek_1deg` runoff, and point/Q reference data. Distinguish shared model inputs from Tutorial-local overlay and experiment products. Do not ask learners to run silent `test` commands or substitute a checklist of `ls` commands. The simulation scripts replace outputs they own on rerun, so reruns regenerate each experiment from its cold-start segment and its own Restart. Do not repeat a full installation guide.

### 4. Setting up inflow points — s01

Explain why geographic coordinates alone do not determine the appropriate river cell. Use `s01-inflow_point_setup.sh` to inspect the two sites; describe the `latlon` lookup and nearby-cell `xy IX IY` inspection when allocation needs adjustment. Use verified examples from actual tool output, not fabricated terminal excerpts.

`s01` displays evidence only; it does not create or edit the point CSV. Show the actual column-aligned, comma-delimited sample from `inflow/vientiane_ubon/inflow_points.csv`:

```csv
id,name            ,ix,iy,lat  ,lon   ,uparea
 1,Vientiane       ,52,69,17.92,102.62,305453.1
 2,Ubon Ratchathani,60,80,15.22,104.86,106544.1
```

State the required and optional columns explicitly. Required: positive unique integer `id`, one-based Fortran `ix`, `iy`. Optional: `name`, `lat`, `lon`, `uparea`; readers may ignore supplemental columns. Explain that padding spaces improve text readability while comma delimiters and field values remain unchanged. Distinguish site coordinates from model-cell centers/outlets; recheck allocation whenever the map changes. Explain rejection of duplicate cells and nested upstream/downstream points on the main-channel network.

### 5. Modifying the river network — s02, f02

Explain why removing upstream cells avoids routing water from the excluded catchment in addition to the prescribed external supply. Keep the receiving cell active. Show that `s02-inflow_map_setup.sh` creates `map/vientiane_ubon/nextxy_inflow.nc` within the tutorial from the point table and base map. The shared base map remains unchanged.

![Base map and scenario-local routing overlay](../manual_figure/map_overlay.svg)

Describe `nextx`, `nexty` and diagnostic `upst_mask` in the combined NetCDF. The runtime selects the modified routing product with `CNEXTXY`; it does not use `upst_mask` as a separate runtime switch. Other map products remain those of the matching base map.

| Mask value | Meaning |
| --- | --- |
| -9999 | Ocean / invalid cell |
| -3 | Excluded other basin |
| -2 | Excluded upstream area |
| 0 | Ordinary active cell |
| Positive integer | Inflow point ID |

Explain `INFLOW_BASINS` (retain basin groups containing the points) versus `ALL_BASINS` (also retain other basins); both cut the selected upstream areas. Default basin grouping uses `bifbsn.nc`; upstream traversal itself follows main-channel `nextxy`. The original bifurcation parameter file is reused; paths with an excluded endpoint are disabled. Cross-boundary exchange is therefore not represented. No additional mode experiment is required.

Run `f02-inflow_mask.sh` and teach the reader to identify the excluded area, active domain and receiving points from the generated map at `figure/f02-inflow_mask.png`. Use an approved reference copy in `sample_figure/` in the final manual.

### 6. Preparing inflow discharge data — s03–s05, f04

**6.1 CTRL:** Run `s03-ctrl_simulation.sh` on the full base network with inflow disabled. Explain its dual role: reference simulation and source of Q. Both 2000 and 2001 are needed because the inflow experiments need discharge throughout their own spin-up. Daily outputs are `outflw`, `rivdph`, `pthflw`; only `outflw` is extracted here.

**6.2 CSV:** Run `s04-inflow_csv_setup.sh`. Show an actual excerpt containing the first row, January 1–3 2001, and the last row, with `...` for omitted records. For the current reference data, the excerpt is:

```csv
time            ,Q1     ,Q2
2000-01-01T00:00,    0.0,   0.0
...
2001-01-01T00:00,  791.6,  45.9
2001-01-02T00:00,  772.9,  42.4
2001-01-03T00:00,  755.1,  39.4
...
2001-12-31T00:00,  961.8,  40.4
```

The excerpt must retain the padded comma-delimited format of the source CSV; explain that ellipses are editorial omissions, not input records. Explain `time,Q1,Q2`, matching by point ID rather than column order, discharge in m³/s, nonnegative finite Q, fixed interval means and no interpolation. Daily input has 731 interval starts (366 in 2000 and 365 in 2001), including leap day, covering the half-open model-calendar period [2000-01-01T00:00, 2002-01-01T00:00). The timestamp strings carry no timezone offset; do not label them UTC without an external time-reference specification. Explain how the coverage spans both spin-up and target period.

The source daily mean `outflw` is labeled at the interval end; the inflow record is labeled at the start. Relabel by minus 24 hours without shifting the physical interval or rescaling Q. CTRL extraction separately rounds Q to one decimal place; user-created CSV is not restricted to this precision.

![Interval-end and interval-start timestamps](../manual_figure/inflow_time_interval.svg)

**6.3 NetCDF:** Run `s05-inflow_netcdf_setup.sh`. Explain that NetCDF stores point metadata and discharge together, with CF time, bounds, and Float32 `inflow(time,point)`. Conversion adds no decimal-place rounding. Refer to the maintained `inflow/README.md` for the full schema, supported calendar and file naming rules. Use a concise verified metadata excerpt if useful.

**6.4 Input inspection:** Run `f04-inflow_hydrograph.sh` and inspect the two 2001 input series. Explain why checking the prescribed input before running the model is valuable. Use the generated `figure/f04-inflow_hydrograph.png` as the verified source, with an approved copy in `sample_figure/` in the final manual.

### 7. Running the inflow experiments — s06–s08

First run MASK (`s06-mask_simulation.sh`), selecting the overlay but leaving inflow disabled. Then run INFLOW-CSV (`s07-inflow_csv_simulation.sh`) and INFLOW-NC (`s08-inflow_nc_simulation.sh`). Show concise excerpts of actual GOSH/namelist settings, not invented shell variables. Explain the relationship between shell settings and generated namelist.

| Setting | Meaning |
| --- | --- |
| `CNEXTXY` | Select base or scenario routing map |
| `LUPSINF` | Enable external inflow (default false) |
| `&NUPSINF` | Inflow namelist group |
| `CINFFMT` | `CSV` or `NC` |
| `CINFREQ` | File partition; `SEQ` in this example |
| `IFRQ_INF` | Fixed interval in hours; 24 here |
| `CINFDIR` | Input dataset directory |
| `CINFPOINT` | CSV point metadata path; unused for NC |
| `CINFPRE`, `CINFSUF` | Filename prefix and suffix |

Explain that the CSV and NC experiments differ in input representation, not prescribed Q or physical settings. Explain independent 2000 cold starts and 2001 continuation from each experiment's own restart; do not reuse a restart across different map/inflow conditions. Identify output directories `out/CTRL`, `out/MASK`, `out/INFLOW-CSV`, `out/INFLOW-NC`, the three daily outputs, and expected annual record counts. `outflw` and `pthflw` are interval means (m³/s); `rivdph` is a snapshot (m). Do not introduce additional required outputs.

### 8. Comparing simulation results — f08

Run `f08-discharge_comparison.sh`. The generated source is `figure/f08-discharge_comparison.png`; use an approved copy in `sample_figure/` in the final manual. Use the three-panel 2001 hydrograph comparison at Vientiane (52,69), Ubon Ratchathani (60,80), Stung Treng (64,86). Explain the comparison logic before discussing actual curves:

- CTRL vs MASK: effects of the changed active network/domain without replacement inflow.
- MASK vs INFLOW: effects of prescribed external Q on the same overlay.
- INFLOW-CSV vs INFLOW-NC: consistency of input representations.
- CTRL vs INFLOW: degree to which prescribed CTRL-derived Q reproduces the downstream reference, not a requirement of exact equality.

Discuss actual observed differences only after inspecting the figure or comparison data. VR-0321 reports exact CSV/NC equality for all three output products and both years, including masks, and 365 valid daily discharge values at each comparison site in 2001. This is evidence for the tested case, not a universal bitwise-equivalence guarantee.

Potential reasons CTRL and INFLOW differ: local runoff retained at the receiving cell, use of cell outflow as external river inflow, local storage and routing, altered backwater conditions, excluded bifurcation exchange, and representation of subdaily variability by daily means. Do not claim that contributions have been individually quantified or that the annual water balance has been closed. No observation-based skill assessment was performed.

Include two or three sentences interpreting the actual reference curves at Vientiane, Ubon Ratchathani and Stung Treng. Describe the observed CTRL-to-MASK and MASK-to-INFLOW pattern at the two receiving cells, then note whether the downstream comparison broadly follows the reference or retains a difference. Cross-check any numeric peak examples against `metadata/04_experiment_discharge_2001.csv`; do not imply a causal decomposition or add new scientific analysis.

### 9. Applying the scheme to your own study

End the main teaching sequence with a concise adaptation guide: choose a compatible base map and forcing; allocate cells and prepare point metadata; create a scenario overlay; prepare observed or externally modeled discharge; choose input interval and file partition; configure the namelist and isolated outputs/restarts; inspect downstream behavior. CTRL extraction is not necessary when external discharge is already available. Explain hourly or other fixed intervals and `SEQ`, `YEAR`, `MON`, `DAY` file partitions as independent choices. Direct readers to `inflow/README.md` for detailed formats and tools.

Do not require a new modified-Q run, new data download or extra workflow in this version. Preserve the planned learner-owned Q-edit activity as future work. Do not supply completed modified-Q solutions.

### 10. Limitations and technical notes

Summarize supported Serial/OpenMP execution and lack of enabled-inflow MPI support; fixed intervals without interpolation; calendar and coverage requirements; zero Q allowed, negative Q unsupported; duplicate/nested points rejected; main-channel exclusion and bifurcation limitations. Explain that external supply enters the river and is included in the existing `runoff` diagnostic, not `runoffsub` or routing-only `DERROR`. Detailed water-budget interpretation is outside this exercise; the reference outputs do not include `runoff`. Link the current scheme design and dataset README rather than duplicating their full technical specifications.

## 4. Learning activities and checks

Use short Learning Checks only at the major milestones: points/map preparation, discharge data, experiments, result comparison, and application to another study. Omit checks from the introductory, experiment-overview, and preparation sections. Keep each check focused on scientific interpretation rather than rote operation. The reference workflow itself is the hands-on activity: learners inspect point metadata, generate an overlay and discharge files, execute the four cases and compare results. Existing complete reference inputs may be retained; do not impose artificial omissions or new experiments merely to satisfy a generic educational template.

| Milestone | Learner action | Observable completion / check |
| --- | --- | --- |
| Points and map | Inspect site allocation; run s02 and f02 | Correct one-based indices; overlay exists; receiving cells active; excluded areas identified |
| Input data | Run CTRL, extraction, conversion and input plot | Point IDs match; 731 daily records including leap day; explain interval starts and m³/s |
| Experiments | Run MASK, CSV and NC | Separate output/restart directories; identify map and inflow settings; 366/365 daily records |
| Comparison | Run f08 and inspect hydrographs | Explain each pairwise comparison, CSV/NC agreement and why CTRL need not match |
| Adaptation | Identify changes for a different study | Can name map, point table, overlay, Q data, time/file settings and experiment paths |

## 5. Manual writing and figure design

Write in clear English for intermediate users. For each major practical section, communicate WHY, input, HOW, expected output and interpretation naturally, without forcing identical subheadings. Include copyable commands and short real file/configuration excerpts only where useful. Avoid reproducing the entire design contract, development chronology or Fortran implementation. Use preserved development prompts as historical WHY material, cross-checked against current specifications and evidence.

| Asset | Placement in final README | Role |
| --- | --- | --- |
| `manual_figure/inflow_concept.svg` | Section 1 | Conceptual before/after schematic |
| `manual_figure/experiment_workflow.svg` | Section 2 | Experiment dependencies and script order |
| `manual_figure/map_overlay.svg` | Section 5 | Base-map/overlay relationship |
| `manual_figure/inflow_time_interval.svg` | Section 6 | Time-label semantics |
| `figure/f02-inflow_mask.png` | Sections 2/5 | Generated map showing mask categories |
| `figure/f04-inflow_hydrograph.png` | Section 6 | Generated plot of actual prescribed input |
| `figure/f08-discharge_comparison.png` | Section 8 | Generated four-experiment comparison |

The four SVGs in the existing `manual_figure/` directory are editable explanatory schematics intended for the learner manual; they are not data-derived results and are separate from the Visualization Gallery. In this design, links are relative to `design/`; the final README at the Tutorial root must use `manual_figure/<name>.svg`. The existing `figure/` directory contains outputs regenerated by the Tutorial's `fXX` scripts and is the source for approved reference images. Under Tutorial packaging rules, keep pre-generated result images out of the learner package's `figure/`; place approved copies in `sample_figure/`. The learner README has since been authored, and the approved copies are now in sample_figure/. This file remains the design specification, not the learner manual. No new simulation Figure is required and no Gallery publication is authorized.

## 6. Technical review and subsequent authoring

The technical review was completed against the current Tutorial design, implementation contract, scripts, Namelists, reference CSV/NetCDF, generated Figures, and the Phase 4 task/validation records. No scientific or educational change was needed. The workflow SVG's point-table label was clarified because s01-inflow_point_setup.sh inspects cells but does not create or edit inflow_points.csv.

During later learner-README authoring:

- Use the verified root invocation pattern and explain the compatible Python environment and required local Map/runoff data. If showing command output, run the command and quote only observed output; this review did not rerun simulations or point lookup.
- Use short real excerpts from the provided point table, inflow CSV/NetCDF, and Namelists. Preserve the distinction between interval-start timestamps, interval-mean Q, and the lack of timezone metadata.
- Link the four explanatory SVGs from the Tutorial root as manual_figure/<name>.svg. They are static conceptual schematics, not model-data Figures and not Visualization Gallery entries.
- Use the current data-derived images under figure/ as source artifacts; place only approved reference copies in sample_figure/ in the final learner package. sample_figure/ holds the approved reference copies used by the authored README. Keep figure/ reserved for learner-generated outputs in the package and exclude design/ according to Tutorial packaging guidance.
- Preserve the longer-term modified-Q learning objective in tutorial_design.md as future work. This Manual Design's reference workflow does not claim that the learner-owned Q-edit activity is implemented.

The learner guide has since been authored at ../README.md from this design and has passed maintainer scientific and educational review. No learner package was assembled or validated; package assembly and distribution validation remain separate future work. No new model functionality, annual reruns, additional scientific tests, package-builder changes, or release validation are part of this design review.
