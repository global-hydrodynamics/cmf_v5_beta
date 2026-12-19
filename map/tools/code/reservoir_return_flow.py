"""Estimate a 100-year discharge quantile from annual selected peak flows.

Input is the GRanD-keyed NetCDF from ``reservoir_flow_stats.py``. For each
reservoir, the v4-compatible calculation screens the annual sample, sorts it,
calculates sample probability-weighted moments ``b0`` and ``b1``, derives the
second L-moment, and fits the location and scale of a Gumbel distribution.
The returned Q100 is the fitted non-exceedance quantile at probability 0.99.
The paired long-term mean discharge is retained as Qn in the header-first CSV.

Q100 extrapolates beyond the observed record (30 years in the Mekong
reference workflow); this parametric estimate does not establish that the
Gumbel model or return-period estimate is statistically reliable or
hydrologically valid.
"""

from __future__ import annotations

import argparse
from pathlib import Path

import netCDF4
import numpy as np

from reservoir_common import csv_number, write_csv_atomic


FIELDS = ("GRAND_ID", "Qn_m3s", "Q100_m3s", "ValidYears", "Status", "Reason")


def estimate_gumbel_q100(annual_maxima: np.ndarray) -> tuple[float, str]:
    """Fit the legacy Gumbel L-moment estimator to annual peak samples.

    After rejecting fewer than two, non-finite/sentinel, and constant samples,
    negative maxima are clipped to zero and the sample is sorted. ``b0`` is
    the sample mean; ``b1`` is the rank-weighted first probability-weighted
    moment, ``sum(i*x[i]) / (n*(n-1))`` for sorted values and zero-based
    ranks ``i``. The second L-moment is ``lam2 = 2*b1 - b0``. For the Gumbel model,
    ``scale = lam2 / ln(2)`` and ``location = b0 - 0.5772*scale``; 0.5772 is
    the legacy approximation of the Euler–Mascheroni constant. Q100 uses
    ``location - scale*ln(-ln(0.99))``, where 0.99 is the non-exceedance
    probability for a 100-year return period. The constants and equations are
    preserved from the legacy estimator.
    """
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
    parser.add_argument("--statistics", type=Path, required=True,
                        help="GRanD-keyed annual statistics NetCDF from the flow stage")
    parser.add_argument("--output", type=Path, required=True,
                        help="destination for the header-first Qn/Q100 estimate CSV")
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
        # A masked NetCDF _FillValue becomes NaN before sample screening.
        maxima = np.asarray(annual_maxima[index].filled(np.nan), dtype=np.float64)
        q100, status = estimate_gumbel_q100(maxima)
        qn_value = long_means[index]
        qn = float(qn_value) if not np.ma.is_masked(qn_value) else float("nan")
        rows.append({
            "GRAND_ID": str(grand_id),
            "Qn_m3s": csv_number(qn),
            "Q100_m3s": csv_number(q100),
            "ValidYears": str(int(np.count_nonzero(np.isfinite(maxima)))),
            "Status": "valid" if status == "ok" and np.isfinite(qn) else "fallback",
            "Reason": status if status != "ok" else ("missing_long_term_mean" if not np.isfinite(qn) else "ok"),
        })
    write_csv_atomic(args.output, FIELDS, rows)
    print(f"Wrote {len(rows)} return-flow estimates: {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
