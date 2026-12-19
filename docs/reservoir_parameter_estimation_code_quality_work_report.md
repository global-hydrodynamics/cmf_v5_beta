# Reservoir Parameter-Estimation Python Readability — Work Report

## Scope and implementation

This L1 task improved the scientific readability of the five shared
parameter-estimation modules without changing the CLI, scientific equations,
output schemas, data values, or ordering.

- `reservoir_common.py` now explains the stable GRanD identifier, source and
  model-network drainage areas, one-based map indices, storage units, and
  shared header-first CSV behavior.
- `reservoir_flow_stats.py` describes the annual/long-term mean distinction,
  one-year-at-a-time sampling, annual-file year attribution, completeness
  behavior, the `1e-10 m³/s` floor, and the legacy strict 56-day local-peak
  selection rule.
- `reservoir_return_flow.py` documents the sample PWM/L-moment Gumbel fit,
  its constants and quantile, invalid-sample statuses, and the limits of
  extrapolating a 30-year sample to Q100. The duplicate formatter now uses
  the shared `csv_number()` utility.
- `reservoir_storage.py` explains the NetCDF inputs, complete-row filtering,
  repeated-value rule, percentile proxy, both scaling steps, in-memory
  repeated-area regularization, negative sentinel meanings, and the later
  fallback. Named constants replace the corresponding sentinel literals;
  the duplicate formatter now uses `csv_number()`.
- `reservoir_parameters.py` documents the five calculation stages, the Qf
  hierarchy and Qn distinction, storage capacities and fallback, and the
  same-cell selection hierarchy. The unchanged selection loop was extracted
  into `_select_same_cell_reservoirs()`. The obsolete claim that the
  header-first model interface was not yet supported was removed.

## Review findings and limits

The annual-peak routine selects the highest strict local peak found by
`scipy.signal.argrelmax(order=56)` and only falls back to the ordinary annual
maximum when no local peak exists. Flat peaks are not strict local maxima, so
the selected peak need not be the absolute annual maximum. The estimator counts
finite annual values for `ValidYears`; the maintained statistics producer uses
NetCDF `_FillValue` for missing annual maxima, which netCDF4 masks before the
return-flow stage counts them. The reader does not independently verify an
expected calendar-day count. The 1981–2010 Mekong inputs used here contain all
365/366 daily records in every year.

The GRSAD filter that removes complete-series area values occurring more than
12 times is retained, but its historical scientific rationale was not found.
It can change the sample used for the 75th percentile; a domain decision is
needed before changing that rule. The 75th-percentile area remains an empirical
proxy, not an observed operation threshold.

The Selection Report's storage columns retain source estimate fields. For a
fallback candidate, its reason identifies the fallback method while the
effective 37%-of-total flood capacity is recorded in `dam_params.csv`. This is
the existing reporting contract and was not changed. If users need an
auditable effective-capacity field in the Selection Report, a maintainer should
decide whether to extend that report schema in a separate task.

No change was made to NetCDF missing-value behavior. For the maintained
producer/consumer pair, declared fill values are masked before `ValidYears` is
computed. Alternate statistics files that encode missing years as ordinary
finite values without the established fill metadata are outside this focused
check.

## Focused validation

The existing naturalized annual NetCDF outputs and local GRSAD/ReGeom NetCDF
datasets were used. The four downstream products were regenerated under a
separate temporary directory, leaving the established Tutorial outputs
untouched. Results:

- 244 allocation/statistics records and 30 complete estimation years; each
  annual input had 365 or 366 daily records.
- 243 Q100 estimates were valid; one constant annual-maximum sample retained
  its existing fallback status.
- Storage output contained 114 GRSAD/ReGeom estimates and 130 fallback rows.
- The final parameter table contained 234 selected records; the selection
  report retained 234 selected and 10 excluded allocation decisions.
- `return_period_discharge.csv`, `storage_estimates.csv`, `dam_params.csv`,
  and `selection_report.csv` matched the saved pre-change files byte for byte.
- `discharge_statistics.nc` matched in dimensions, variable names and
  dimensions, types, global and variable attributes, values, and missing masks.
- The five existing tests in
  `map/tools/tests/test_reservoir_parameter_estimation.py` passed. Python
  syntax was checked by parsing the modified source in memory. `git diff
  --check` passed.

No model simulation, NetCDF source conversion, broad regression, hydrological
validation, or Phase 7 work was performed. A bytecode compilation attempt could
not write into the existing `__pycache__` directory due to local filesystem
permissions; this did not affect the in-memory syntax check or focused tests.
