#!/usr/bin/env python3
"""Plot 2001 daily-mean discharge from the four Upstream Inflow experiments."""

from __future__ import annotations

import argparse
import csv
import json
from datetime import timedelta
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.dates as mdates
import matplotlib.pyplot as plt
from netCDF4 import Dataset, num2date
import numpy as np

EXPERIMENTS = ("CTRL", "MASK", "INFLOW-CSV", "INFLOW-NC")
COLORS = {"CTRL": "#1769aa", "MASK": "#757575", "INFLOW-CSV": "#d55e00", "INFLOW-NC": "#d55e00"}
LINESTYLES = {"CTRL": "-", "MASK": "-", "INFLOW-CSV": "-", "INFLOW-NC": "--"}


def read_stations(path: Path) -> list[dict]:
    with path.open(newline="", encoding="utf-8") as stream:
        rows = list(csv.DictReader(stream))
    if not rows:
        raise ValueError(f"{path}: no comparison stations")
    for row in rows:
        row["ix_1based"] = int(row["ix_1based"])
        row["iy_1based"] = int(row["iy_1based"])
    return rows


def read_daily(path: Path, stations: list[dict]) -> tuple[list, dict[str, np.ma.MaskedArray]]:
    with Dataset(path) as data:
        for name in ("time", "lat", "lon", "outflw"):
            if name not in data.variables:
                raise ValueError(f"{path}: missing {name}")
        flow = data.variables["outflw"]
        if flow.dimensions != ("time", "lat", "lon"):
            raise ValueError(f"{path}: unexpected outflw dimensions {flow.dimensions}")
        if getattr(flow, "units", "") != "m3/s" or getattr(flow, "cell_methods", "") != "time: mean":
            raise ValueError(f"{path}: outflw is not a time-mean m3/s series")
        time = data.variables["time"]
        dates = num2date(time[:], time.units, getattr(time, "calendar", "standard"),
                         only_use_cftime_datetimes=False)
        dates = [date.replace(tzinfo=None) - timedelta(days=1) for date in dates]
        if len(dates) != 365:
            raise ValueError(f"{path}: expected 365 daily records for 2001, got {len(dates)}")
        series = {}
        for station in stations:
            row, col = station["iy_1based"] - 1, station["ix_1based"] - 1
            if row >= flow.shape[1] or col >= flow.shape[2]:
                raise ValueError(f"{station['station_name']}: model cell outside {flow.shape[1:]} grid")
            series[station["station_name"]] = np.ma.masked_invalid(
                np.ma.asarray(flow[:, row, col], dtype=np.float64)
            )
        return dates, series


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-root", type=Path, required=True)
    parser.add_argument("--stations", type=Path, required=True)
    parser.add_argument("--output-csv", type=Path, required=True)
    parser.add_argument("--output-summary", type=Path, required=True)
    parser.add_argument("--output-figure", type=Path, required=True)
    args = parser.parse_args()

    stations = read_stations(args.stations)
    values: dict[str, dict[str, np.ma.MaskedArray]] = {}
    dates = None
    for experiment in EXPERIMENTS:
        this_dates, series = read_daily(args.output_root / experiment / "o_outflw2001.nc", stations)
        if dates is not None and this_dates != dates:
            raise ValueError(f"{experiment}: output timestamps differ from earlier experiment")
        dates = this_dates
        values[experiment] = series

    args.output_csv.parent.mkdir(parents=True, exist_ok=True)
    with args.output_csv.open("w", newline="", encoding="utf-8") as stream:
        writer = csv.writer(stream)
        writer.writerow(("date", "experiment", "station_name", "ix_1based", "iy_1based", "discharge_m3_s"))
        for experiment in EXPERIMENTS:
            for station in stations:
                series = values[experiment][station["station_name"]]
                for date, discharge in zip(dates, series):
                    writer.writerow((date.isoformat(), experiment, station["station_name"],
                                     station["ix_1based"], station["iy_1based"],
                                     "" if np.ma.is_masked(discharge) else f"{float(discharge):.9g}"))

    differences = {}
    for station in stations:
        name = station["station_name"]
        csv_values = values["INFLOW-CSV"][name]
        nc_values = values["INFLOW-NC"][name]
        jointly_valid = ~(np.ma.getmaskarray(csv_values) | np.ma.getmaskarray(nc_values))
        diff = np.abs(np.asarray(csv_values.data)[jointly_valid] - np.asarray(nc_values.data)[jointly_valid])
        differences[name] = {
            "valid_records": int(jointly_valid.sum()),
            "max_abs_csv_nc_difference_m3_s": float(diff.max()) if diff.size else None,
            "exact_match": bool(np.array_equal(csv_values, nc_values)),
        }
    summary = {
        "period": {"start": "2001-01-01", "end_inclusive": "2001-12-31"},
        "time_semantics": "outflw is a daily interval mean; CF interval-end labels are displayed at the represented day (end minus 24 hours).",
        "units": "m3/s",
        "experiments": list(EXPERIMENTS),
        "stations": stations,
        "inflow_csv_vs_netcdf": differences,
        "interpretation": "This exploratory comparison shows modeled experiment differences; it is not validation against observations.",
    }
    args.output_summary.write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")

    figure, axes = plt.subplots(len(stations), 1, figsize=(12, 9), sharex=True, squeeze=False)
    for index, station in enumerate(stations):
        ax = axes[index, 0]
        name = station["station_name"]
        for experiment in EXPERIMENTS:
            marker = "o" if experiment == "INFLOW-NC" else None
            markevery = 20 if marker else None
            ax.plot(dates, values[experiment][name], color=COLORS[experiment],
                    linestyle=LINESTYLES[experiment], linewidth=1.5 if experiment != "MASK" else 1.2,
                    alpha=0.9, label=experiment, marker=marker, markersize=2.8,
                    markevery=markevery, zorder=4 if experiment == "INFLOW-NC" else 3)
        ax.set_ylabel(f"{name}\n(m³/s)")
        ax.grid(True, color="#b7b7b7", linewidth=0.5, alpha=0.55)
        ax.margins(x=0.01, y=0.08)
    handles, labels = axes[0, 0].get_legend_handles_labels()
    figure.legend(handles, labels, ncol=4, frameon=False, loc="upper center",
                  bbox_to_anchor=(0.5, 0.935))
    axes[-1, 0].set_xlabel("Date (daily interval mean; represented day)")
    axes[-1, 0].xaxis.set_major_locator(mdates.MonthLocator())
    axes[-1, 0].xaxis.set_major_formatter(mdates.DateFormatter("%b"))
    axes[-1, 0].set_xlim(dates[0], dates[-1])
    figure.suptitle("Daily discharge in the Upstream Inflow experiments — 2001\n"
                    "INFLOW-CSV and INFLOW-NC may overlap; no time offset is applied", y=0.99)
    figure.subplots_adjust(left=0.13, right=0.98, top=0.88, bottom=0.09, hspace=0.34)
    args.output_figure.parent.mkdir(parents=True, exist_ok=True)
    figure.savefig(args.output_figure, dpi=180, format="png")
    plt.close(figure)
    print(f"Saved 2001 daily discharge data for {len(stations)} stations to {args.output_csv}")
    print(f"Saved figure {args.output_figure}")
    for name, result in differences.items():
        print(f"{name}: CSV/NC exact match={result['exact_match']}, max abs diff={result['max_abs_csv_nc_difference_m3_s']} m3/s")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as exc:
        raise SystemExit(f"Discharge comparison failed: {exc}") from exc
