"""Estimate 100-year discharge from the annual-statistics NetCDF.

Inputs: annual maxima and long-term mean discharge keyed by GRanD ID.
Output: header-first CSV containing Qn, Q100, valid-year count, and status.
Calculation: preserve the v4 Gumbel L-moment fit and Weibull plotting positions.
Limitation: Q100 extrapolates a 30-year sample and does not establish reliability.
"""

from __future__ import annotations

import argparse
from pathlib import Path

import netCDF4
import numpy as np

from reservoir_common import write_csv_atomic


FIELDS = ("GRAND_ID", "Qn_m3s", "Q100_m3s", "ValidYears", "Status", "Reason")


def estimate_gumbel_q100(annual_maxima: np.ndarray) -> tuple[float, str]:
    """Port legacy p02: alpha=0 Weibull position, L-moment Gumbel fit."""
    values = np.asarray(annual_maxima, dtype=np.float64)
    if values.ndim != 1 or values.size < 2:
        return float("nan"), "fewer_than_two_years"
    if not np.all(np.isfinite(values)) or np.max(values) >= 1.0e20:
        return float("nan"), "missing_annual_maximum"
    values = np.maximum(values, 0.0)
    if np.max(values) == np.min(values):
        return float("nan"), "constant_annual_maximum"
    values = np.sort(values)
    n = values.size
    b0 = np.sum(values) / n
    b1 = np.sum(np.arange(n, dtype=np.float64) * values) / n / (n - 1)
    lam2 = 2.0 * b1 - b0
    scale = lam2 / np.log(2.0)
    location = b0 - 0.5772 * scale
    q100 = location - scale * np.log(-np.log(0.99))
    if not np.isfinite(q100) or q100 <= 0:
        return float("nan"), "nonpositive_q100"
    return float(q100), "ok"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--statistics", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    with netCDF4.Dataset(args.statistics) as dataset:
        for name in ("grand_id", "year", "annual_max_discharge", "long_term_mean_discharge"):
            if name not in dataset.variables:
                raise ValueError(f"{args.statistics}: missing variable {name!r}")
        ids = np.asarray(dataset.variables["grand_id"][:], dtype=np.int64)
        years = np.asarray(dataset.variables["year"][:], dtype=np.int32)
        annual_maxima = np.ma.asarray(dataset.variables["annual_max_discharge"][:])
        long_means = np.ma.asarray(dataset.variables["long_term_mean_discharge"][:])
        if annual_maxima.shape != (ids.size, years.size):
            raise ValueError(f"{args.statistics}: annual_max_discharge dimensions do not match IDs/years")
        if np.unique(ids).size != ids.size:
            raise ValueError(f"{args.statistics}: grand_id values must be unique")
    rows = []
    for index, grand_id in enumerate(ids):
        maxima = np.asarray(annual_maxima[index].filled(np.nan), dtype=np.float64)
        q100, status = estimate_gumbel_q100(maxima)
        qn_value = long_means[index]
        qn = float(qn_value) if not np.ma.is_masked(qn_value) else float("nan")
        rows.append({
            "GRAND_ID": str(grand_id),
            "Qn_m3s": _fmt(qn),
            "Q100_m3s": _fmt(q100),
            "ValidYears": str(int(np.count_nonzero(np.isfinite(maxima)))),
            "Status": "valid" if status == "ok" and np.isfinite(qn) else "fallback",
            "Reason": status if status != "ok" else ("missing_long_term_mean" if not np.isfinite(qn) else "ok"),
        })
    write_csv_atomic(args.output, FIELDS, rows)
    print(f"Wrote {len(rows)} return-flow estimates: {args.output}")
    return 0


def _fmt(value: float) -> str:
    return format(float(value), ".15g") if np.isfinite(value) else ""


if __name__ == "__main__":
    raise SystemExit(main())
