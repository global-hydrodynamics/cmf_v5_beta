# Comparison with observations

> **Archived v4 reference; not a standard v5 workflow.** This directory was moved from `etc/validation/` after migration to v5 event-specific analysis workflows. The commands below retain their original paths and assumptions. See the [archive mapping](../README.md#observation-based-validation) and [Tutorial 11](../../../tutorial/tutorial11-event_evaluation/README.md) for current examples.

These scripts compare CaMa-Flood discharge (`outflw`), water-surface elevation (`sfcelv`, WSE), and flood-water extent (`fldare`, FWE) outputs with observation data. Observation examples supplied with a distribution package are dummy data because the original observation datasets cannot be redistributed. Replace them with appropriately licensed observations for scientific validation. A GitHub clone does not include the package's `obs_sample/` directory.

## Setup and execution

The following command describes the original location before archival; it is not a current execution instruction:

```sh
cd etc/validation  # original location before archival move
```

Before execution, edit the selected shell script's map, simulation-output, observation, period, and output-format settings. Discharge and WSE also use station lists allocated to the selected river map; WSE requires the observation reference-geoid setting. FWE uses a selected geographical domain. Provide the files expected by the corresponding Python reader.

The wrappers invoke `python` and require NumPy, Matplotlib, and netCDF4 in that environment. They create `map`, `out`, and `obs` links and replace the selected figure/text output directories; check existing outputs before running.

## Examples

| Comparison | Command | Python implementation | Outputs |
| --- | --- | --- | --- |
| Daily discharge | `sh s01-discharge_validation.sh` | [`src/discharge_validation.py`](src/discharge_validation.py) | Historical figures and paired data under `fig_<TAG>/discharge/` and `txt_<TAG>/discharge/`; Nash–Sutcliffe and Kling–Gupta efficiency statistics. |
| Daily WSE | `sh s02-wse_validation.sh` | [`src/wse_validation.py`](src/wse_validation.py) | Historical figures and paired data under `fig_<TAG>/wse/` and `txt_<TAG>/wse/`; root mean square error. No equivalent generic v5 WSE workflow was identified. |
| Monthly FWE | `sh s03-flood_extent_validation.sh` | [`src/flood_extent_validation.py`](src/flood_extent_validation.py) | Historical time-series figures and paired data under `fig_<TAG>/fwe/` and `txt_<TAG>/fwe/`; correlation coefficient. Tutorial 11 provides an event-specific inundation analysis, not a generic replacement. |

The wrappers call the Python programs with their configured arguments. These commands describe the pre-move archive workflow, not supported v5 execution. For current v5 execution, see the [gosh_test guide](../../../gosh_test/README.md). The historical experiment guide is [here](../../../legacy/gosh/README.md).
