# Phase 4 — Daily Inflow Tutorial Experiment Survey

## Scope and confirmed settings

The maintainer-approved Phase 4 decisions P4-01–P4-08 are recorded in [HI-0019](../../../../research/records/human_interventions/HI-0019.md): independent experiment Shells; `outflw`, `rivdph`, and `pthflw`; daily output in both spin-up and target years; one regenerated CTRL for both baseline and Q source; a daily 24-hour tutorial dataset; and no separate Hourly CTRL. The change is confined to the Tutorial reference workflow. Generic hourly and other fixed-interval interfaces remain supported.

The four experiments use common 2000 cold-start / 2001 own-Restart sequencing and model settings. CTRL routes on the full `nextxy.nc` with inflow disabled; MASK uses the scenario overlay with inflow disabled; INFLOW-CSV and INFLOW-NC use that same overlay and identical daily Q through separate formats. Each experiment writes its own Restart files.

## Daily dataset and time meaning

Latest CTRL `outflw` products contain 366 records for 2000 and 365 for 2001. The variables are stored as separate annual products: `outflw` (interval mean, m³/s), `rivdph` (instantaneous output value, m), and `pthflw` (interval mean, m³/s). CTRL time coordinates label the end of each daily interval. The CSV dataset shifts the labels back by 24 hours to the represented interval starts, without changing Q except for the established one-decimal rounding in CTRL-derived CSV. Its 731 timestamps run from 2000-01-01 through 2001-12-31 and include 2000-02-29. The NetCDF conversion retains those values without another decimal rounding step, uses the standard calendar, and has 24-hour time bounds.

## Comparison points and map connection

- **Vientiane:** configured inflow receiving cell `(ix, iy) = (52, 69)`, read from `inflow_points.csv`.
- **Ubon Ratchathani:** configured inflow receiving cell `(60, 80)`.
- **Stung Treng:** downstream comparison cell `(64, 86)`, checked against the current Mekong Base Map and overlay.

The three cells are valid in the Base Map; Vientiane and Ubon each reach Stung Treng through the stored `nextxy` chain in both the Base Map and scenario overlay (33 and 12 links, respectively). The Vientiane CSV longitude is the location coordinate; the comparison uses its configured receiving cell, whose map-grid center is at 102.875°E, 17.875°N. This distinction is preserved in the external station configuration.

## Figures and preliminary reading

### Daily inflow Q

![2001 daily inflow at Vientiane and Ubon](../../figure/f04-inflow_hydrograph.png)

### Four-experiment discharge comparison

![Daily discharge comparison at three Mekong cells](../../figure/f08-discharge_comparison.png)

At both inflow cells, MASK discharge is much smaller than the full-network CTRL through most of the year, while the two INFLOW curves follow the CTRL pattern much more closely. At downstream Stung Treng, MASK is also lower and more variable; INFLOW-CSV and INFLOW-NC overlap one another and generally track the CTRL hydrograph closely. The visual differences are consistent with the experiment setup, but the comparison is not a water-budget closure or hydrological skill assessment. No interpolation or curve offset was applied.

The three station series extracted from INFLOW-CSV and INFLOW-NC have identical valid-value arrays and masks for 2001 (`outflw` at all three sites). Annual comparisons of `outflw`, `rivdph`, and `pthflw` for both years also match exactly between the two input formats. This confirms the two formats provide equivalent input to these runs under the tested configuration; it does not establish agreement with observed discharge.

## Limitations and next work

- The hydrographs are model outputs at allocated cells, not observed flow measurements.
- Daily Q is held through each 24-hour interval; no hourly reconstruction is represented.
- CTRL-derived external Q and CTRL cell discharge need not be identical under a changed routing map and local runoff.
- Detailed annual water-budget analysis, bifurcation-pathway interpretation, broader parameter evaluation, and a completed learner-modified-Q experiment remain later work.

See the reproducible workflow in [p05](../development_prompts/p05-daily_inflow_tutorial.md), implementation record [DT-0273](../../../../research/records/DT-0273.md), and focused evidence [VR-0321](../../../../research/records/validation_runs/VR-0321.md).
