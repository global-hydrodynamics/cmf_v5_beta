# p05 — Daily Upstream Inflow Tutorial Experiments

## Workflow Summary

| Item | Description |
|---|---|
| Inputs | Mekong 15-minute Base Map, Tutorial `nextxy_inflow.nc`, `repo-mek_1deg` runoff, and the two-point inflow metadata |
| Tasks | Run Daily CTRL, extract one shared 2000–2001 Q dataset in CSV and NetCDF, run independent CTRL/MASK/INFLOW experiments, and compare daily discharge |
| Outputs | Tracked reference CSV/NetCDF and Figures; reproducible `s03`–`s08` and `f04`/`f08` Shell workflows; ignored annual model outputs; research records |
| Level | L1 functional completion; no claim of hydrological validation |

## Purpose

This workflow demonstrates the upstream-inflow feature with daily mean discharge. CTRL provides both the full-network baseline and the source of the two example inflow series. MASK shows upstream removal without replacement supply. INFLOW-CSV and INFLOW-NC apply the same daily Q through the two supported formats. The examples are modeled data, not observed discharge.

## Human instructions

Use the repository's configured v5 environment and run the Shells from the repository root with `CMF_V50_ROOT` set. Confirm the Base Map, local overlay, input matrix, runoff dataset, and current model executable are available. Output/Restart/log files are created in the Tutorial's Git-ignored `out/` directories; the reference Q data and Figures are maintained under this Tutorial.

The default reference period is a 2000 cold spin-up followed by 2001, with daily output for `outflw`, `rivdph`, and `pthflw`. Each experiment owns its own output directory and Restart. Do not reuse a Restart across different routing or inflow conditions.

## Example AI agent prompt

> Complete the daily Upstream Inflow Tutorial experiment for the configured Mekong case. Inspect the current Tutorial scripts, design contract, map, points, and dataset tools before changing anything. Keep the shared Base Map and generic hourly/other fixed-interval functionality unchanged.
>
> 1. Configure CTRL for a cold 2000 spin-up followed by 2001, writing daily `outflw,rivdph,pthflw` in both periods. Run the updated CTRL workflow.
> 2. From CTRL's daily interval-mean `outflw`, prepare the interval-start-labeled 731-record Q series for Vientiane and Ubon over `[2000-01-01, 2002-01-01)`. Preserve the established one-decimal rounding only for CTRL-derived CSV Q, and convert to NetCDF without additional rounding.
> 3. Prepare four independent workflows: CTRL on Base `nextxy.nc` with inflow disabled; MASK on `nextxy_inflow.nc` with inflow disabled; INFLOW-CSV and INFLOW-NC on the overlay with the same Daily SEQ series enabled. Give each experiment a cold 2000 segment and its own 2001 Restart continuation. Keep all other scientific settings aligned.
> 4. Run the four experiment scripts. Check annual record counts, output variables/units/time semantics, local Restart use, input coverage, and CSV/NetCDF output agreement for `outflw`, `rivdph`, and `pthflw`. Treat masked overlay cells as excluded domain where appropriate; do not call them failed data.
> 5. Regenerate the 2001 Daily inflow hydrograph and the 3-station/four-experiment comparison at Vientiane, Ubon Ratchathani, and Stung Treng. Confirm Stung Treng's cell and downstream connection from the current Map. Do not interpolate daily values or shift curves to make them agree.
> 6. Review both saved Figures. Record exact files, commands, checks, numerical comparison and limitations. Update the Tutorial design, dataset/runtime documentation, and research records. Do not perform detailed annual water-budget closure, scientific tuning, downscaling, Gallery publication, or Phase 5 work.

Human scientific review is recommended. The first run should still produce complete outputs that later steps can consume; `proposed`/review status is descriptive, not an execution gate. Missing files or invalid inputs remain normal processing errors.

## Reproducible commands

From the repository root:

```bash
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s03-ctrl_simulation.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s04-inflow_csv_setup.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s05-inflow_netcdf_setup.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/f04-inflow_hydrograph.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s06-mask_simulation.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s07-inflow_csv_simulation.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/s08-inflow_nc_simulation.sh
PATH="$PWD/.venv/bin:$PATH" CMF_V50_ROOT="$PWD" bash tutorial/ext01_inflow_scheme/f08-discharge_comparison.sh
```

## Learner Q-edit activity

Copy `inflow/vientiane_ubon/` to a new dataset directory, edit one or more Daily Q values in the copied `inflow.csv`, and copy `s07-inflow_csv_simulation.sh` to a learner-owned shell. Change its `INFLOW_DIR` and experiment output directory to point to the copied dataset and a new run name. Run it and compare the resulting series with the reference Figure/workflow. Never edit the tracked reference CSV in place. The learner chooses the site and days to alter; no completed user dataset or result is supplied.

## Expected outputs and limits

The tracked reference products are `inflow/vientiane_ubon/inflow.csv`, `inflow.nc`, `figure/f04-inflow_hydrograph.png`, `metadata/04_comparison_stations.csv`, `metadata/04_experiment_discharge_2001.csv`, `metadata/04_experiment_comparison_summary.json`, and `figure/f08-discharge_comparison.png`. Annual run outputs and Restarts stay ignored. The comparison is exploratory and demonstrates model configuration differences plus CSV/NetCDF consistency. It is not validation against observed flow and does not establish water-budget closure.
