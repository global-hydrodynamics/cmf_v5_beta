#!/usr/bin/env python3
"""Summarize ext02 parallel-run timing logs.

Inputs: the four maintained experiment ``run_time.log`` files.
Output: one ordered CSV with worker counts, elapsed time, and OMP1 speedup.
Workflow:
    1. Read each structured key-value log.
    2. Reject failed or invalid runs.
    3. Calculate total workers and speedup, then write and print the summary.
"""
from __future__ import annotations

import argparse
import csv
import math
from pathlib import Path


EXPERIMENTS = (
    ("OMP1", "omp1"),
    ("OMP4", "omp4"),
    ("MPI2-OMP2", "mpi2-omp2"),
    ("MPI4-OMP1", "mpi4-omp1"),
)
OUTPUT_FIELDS = (
    "experiment",
    "mpi_enabled",
    "mpi_ranks",
    "omp_threads",
    "total_workers",
    "elapsed_seconds",
    "speedup",
)
REQUIRED_KEYS = {
    "Experiment",
    "MPIRanks",
    "OpenMPThreadsPerProcess",
    "ElapsedSeconds",
    "ExitStatus",
}


def read_run_log(path: Path, expected_name: str) -> dict[str, str]:
    """Read a structured timing log and reject incomplete or failed runs."""
    if not path.is_file():
        raise FileNotFoundError(f"Required timing log not found: {path}")

    values: dict[str, str] = {}
    for line_number, line in enumerate(path.read_text().splitlines(), start=1):
        if "=" not in line:
            raise ValueError(f"{path}:{line_number}: expected key=value")
        key, value = line.split("=", maxsplit=1)
        if key in values:
            raise ValueError(f"{path}:{line_number}: duplicate key {key!r}")
        values[key] = value.strip()

    missing = REQUIRED_KEYS - values.keys()
    if missing:
        raise ValueError(f"{path}: missing required keys: {', '.join(sorted(missing))}")
    if values["Experiment"] != expected_name:
        raise ValueError(
            f"{path}: expected Experiment={expected_name}, found {values['Experiment']!r}"
        )
    if values["ExitStatus"] != "0":
        raise ValueError(f"{path}: run did not succeed (ExitStatus={values['ExitStatus']})")
    return values


def positive_integer(value: str, label: str, path: Path) -> int:
    try:
        number = int(value)
    except ValueError as error:
        raise ValueError(f"{path}: {label} must be an integer, got {value!r}") from error
    if number <= 0:
        raise ValueError(f"{path}: {label} must be positive, got {number}")
    return number


def summarize_log(path: Path, expected_name: str) -> dict[str, object]:
    """Return one normalized experiment row from a successful run log."""
    values = read_run_log(path, expected_name)
    try:
        elapsed = float(values["ElapsedSeconds"])
    except ValueError as error:
        raise ValueError(f"{path}: invalid ElapsedSeconds={values['ElapsedSeconds']!r}") from error
    if not math.isfinite(elapsed) or elapsed <= 0:
        raise ValueError(f"{path}: ElapsedSeconds must be finite and positive, got {elapsed}")

    omp_threads = positive_integer(values["OpenMPThreadsPerProcess"], "OpenMPThreadsPerProcess", path)
    rank_value = values["MPIRanks"]
    if rank_value == "disabled":
        mpi_enabled = False
        mpi_ranks: int | str = ""
        total_workers = omp_threads
    else:
        mpi_enabled = True
        mpi_ranks = positive_integer(rank_value, "MPIRanks", path)
        total_workers = mpi_ranks * omp_threads

    return {
        "experiment": expected_name,
        "mpi_enabled": str(mpi_enabled).lower(),
        "mpi_ranks": mpi_ranks,
        "omp_threads": omp_threads,
        "total_workers": total_workers,
        "elapsed_seconds": elapsed,
    }


def main() -> None:
    """Read the fixed four-run matrix and write a reproducible CSV summary."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tutorial-dir", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()

    rows = [
        summarize_log(args.tutorial_dir / "out" / run_dir / "run_time.log", name)
        for name, run_dir in EXPERIMENTS
    ]
    baseline = float(rows[0]["elapsed_seconds"])
    for row in rows:
        row["speedup"] = baseline / float(row["elapsed_seconds"])

    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=OUTPUT_FIELDS, lineterminator="\n")
        writer.writeheader()
        for row in rows:
            writer.writerow({
                **row,
                "elapsed_seconds": f"{float(row['elapsed_seconds']):.3f}",
                "speedup": f"{float(row['speedup']):.3f}",
            })

    print(f"Wrote timing summary: {args.output}")
    print(f"{'Experiment':<12} {'Workers':>7} {'Elapsed [s]':>12} {'Speedup':>9}")
    for row in rows:
        print(
            f"{row['experiment']:<12} {row['total_workers']:>7} "
            f"{float(row['elapsed_seconds']):>12.3f} {float(row['speedup']):>9.3f}"
        )


if __name__ == "__main__":
    main()
