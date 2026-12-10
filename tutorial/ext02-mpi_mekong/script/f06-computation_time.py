#!/usr/bin/env python3
"""Plot computation time and speedup from the ext02 summary CSV.

Input: ``out/analysis/computation_time.csv`` produced by s06.
Outputs: elapsed-time, speedup, and two-panel Tutorial Figures.
Workflow:
    1. Read and validate the four ordered experiment summaries.
    2. Draw elapsed-time and OMP1-relative speedup bars.
    3. Save both panels and their combined Figure.
The measured wall time includes launcher/startup, model initialization,
calculation, I/O, and shutdown; one run per layout is illustrative only.
"""
from __future__ import annotations

import argparse
import csv
import math
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np


EXPERIMENT_ORDER = ("OMP1", "OMP4", "MPI2-OMP2", "MPI4-OMP1")
COLORS = ("#8b929a", "#4c91ad", "#6b9c77", "#c18c45")
LABELS = ("OMP1", "OMP4", "MPI2-\nOMP2", "MPI4-\nOMP1")
NOTE = (
    "Wall time includes launcher/startup, initialization, calculation, I/O, and shutdown. "
    "One run per layout; illustrative for this small Mekong 15-minute case, not a general benchmark."
)


def read_summary(path: Path) -> list[dict[str, object]]:
    """Load the s06 CSV and ensure it contains the expected ordered runs."""
    if not path.is_file():
        raise FileNotFoundError(f"Run s06-computation_time.sh first; CSV not found: {path}")

    with path.open(newline="") as stream:
        rows = list(csv.DictReader(stream))
    required = {
        "experiment", "mpi_enabled", "mpi_ranks", "omp_threads",
        "total_workers", "elapsed_seconds", "speedup",
    }
    if not rows or not required.issubset(rows[0]):
        raise ValueError(f"{path}: missing required computation-time CSV columns")
    if tuple(row["experiment"] for row in rows) != EXPERIMENT_ORDER:
        raise ValueError(f"{path}: expected experiments in order {EXPERIMENT_ORDER}")

    for row in rows:
        for field in ("elapsed_seconds", "speedup"):
            try:
                value = float(row[field])
            except (TypeError, ValueError) as error:
                raise ValueError(f"{path}: invalid {field} for {row['experiment']}") from error
            if not math.isfinite(value) or value <= 0:
                raise ValueError(f"{path}: {field} must be finite and positive for {row['experiment']}")
            row[field] = value
    return rows


def draw_elapsed(ax, rows: list[dict[str, object]]) -> None:
    """Draw elapsed wall time with value labels and a zero-based axis."""
    values = [float(row["elapsed_seconds"]) for row in rows]
    bars = ax.bar(LABELS, values, color=COLORS, width=0.68, edgecolor="#ffffff", linewidth=0.8)
    ax.bar_label(bars, labels=[f"{value:.3f} s" for value in values], padding=4, fontsize=9)
    ax.set_title("f06a  Elapsed time", loc="left", fontsize=12, fontweight="bold")
    ax.set_ylabel("Elapsed time (s)")
    ax.set_ylim(0, max(values) * 1.20)
    ax.grid(axis="y", color="#d9dde1", linewidth=0.7, alpha=0.8)
    ax.set_axisbelow(True)


def draw_speedup(ax, rows: list[dict[str, object]]) -> None:
    """Draw OMP1-relative speedup with a neutral reference line at one."""
    values = [float(row["speedup"]) for row in rows]
    bars = ax.bar(LABELS, values, color=COLORS, width=0.68, edgecolor="#ffffff", linewidth=0.8)
    ax.bar_label(bars, labels=[f"{value:.3f}×" for value in values], padding=4, fontsize=9)
    ax.axhline(1.0, color="#41464b", linestyle="--", linewidth=1.0, zorder=3)
    ax.set_title("f06b  Speedup", loc="left", fontsize=12, fontweight="bold")
    ax.set_ylabel("Speedup relative to OMP1")
    ax.set_ylim(0, max(max(values), 1.0) * 1.20)
    ax.grid(axis="y", color="#d9dde1", linewidth=0.7, alpha=0.8)
    ax.set_axisbelow(True)


def style_axis(ax) -> None:
    """Apply shared experiment-label and axis styling."""
    ax.set_xlabel("Experiment")
    ax.tick_params(axis="x", labelsize=9, pad=5)
    ax.tick_params(axis="y", labelsize=9)
    ax.spines[["top", "right"]].set_visible(False)
    ax.spines[["left", "bottom"]].set_color("#92979c")


def save_panel(rows, draw, output: Path, dpi: int) -> None:
    fig, ax = plt.subplots(figsize=(7.2, 5.2))
    draw(ax, rows)
    style_axis(ax)
    fig.suptitle("ext02 · 60-day Mekong 15-minute experiment", y=0.98,
                 fontsize=13, fontweight="bold")
    fig.text(0.5, 0.035, NOTE, ha="center", va="bottom", fontsize=7.6,
             color="#4d5358", wrap=True)
    fig.subplots_adjust(left=0.13, right=0.97, top=0.84, bottom=0.25)
    fig.savefig(output, dpi=dpi, facecolor="white")
    plt.close(fig)


def save_combined(rows, elapsed_path: Path, speedup_path: Path, output: Path, dpi: int) -> None:
    """Save a two-panel comparison; both axes share the same experiment order."""
    fig, axes = plt.subplots(1, 2, figsize=(13.2, 5.4))
    draw_elapsed(axes[0], rows)
    draw_speedup(axes[1], rows)
    for ax in axes:
        style_axis(ax)
    fig.suptitle("ext02 · Computation time comparison", y=0.98,
                 fontsize=15, fontweight="bold")
    fig.text(0.5, 0.035, NOTE, ha="center", va="bottom", fontsize=8.2,
             color="#4d5358", wrap=True)
    fig.subplots_adjust(left=0.07, right=0.985, top=0.84, bottom=0.24, wspace=0.22)
    fig.savefig(output, dpi=dpi, facecolor="white")
    plt.close(fig)
    print(f"Created {elapsed_path}")
    print(f"Created {speedup_path}")
    print(f"Created {output}")


def main() -> None:
    """Render the two requested metrics solely from the s06 CSV."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--figure-dir", type=Path, required=True)
    parser.add_argument("--dpi", type=int, default=200)
    args = parser.parse_args()
    if args.dpi <= 0:
        parser.error("--dpi must be positive")

    rows = read_summary(args.input)
    args.figure_dir.mkdir(parents=True, exist_ok=True)
    elapsed_path = args.figure_dir / "f06a-computation_time-elapsed.png"
    speedup_path = args.figure_dir / "f06b-computation_time-speedup.png"
    combined_path = args.figure_dir / "f06-computation_time.png"

    save_panel(rows, draw_elapsed, elapsed_path, args.dpi)
    save_panel(rows, draw_speedup, speedup_path, args.dpi)
    save_combined(rows, elapsed_path, speedup_path, combined_path, args.dpi)


if __name__ == "__main__":
    main()
