"""Focused unit tests for the v5 reservoir parameter-estimation steps."""

from __future__ import annotations

from pathlib import Path
import sys
import tempfile
import unittest

import numpy as np

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "map/tools/code"))

from reservoir_flow_stats import annual_peak
from reservoir_parameters import assemble_parameters
from reservoir_return_flow import estimate_gumbel_q100


class ReservoirEstimationTests(unittest.TestCase):
    def test_annual_peak_prefers_local_peak_and_falls_back_to_annual_max(self):
        values = np.zeros(150, dtype=np.float32)
        values[60] = 5.0
        values[120] = 8.0
        self.assertEqual(annual_peak(values, peak_order=10), 8.0)
        self.assertEqual(annual_peak(np.arange(20, dtype=np.float64)), 19.0)
        self.assertTrue(np.isnan(annual_peak(np.array([1.0, np.nan]))))

    def test_gumbel_q100_rejects_constant_or_missing_annual_maxima(self):
        q100, status = estimate_gumbel_q100(np.arange(1.0, 31.0))
        self.assertEqual(status, "ok")
        self.assertGreater(q100, 30.0)
        self.assertEqual(estimate_gumbel_q100(np.ones(30))[1], "constant_annual_maximum")
        self.assertEqual(estimate_gumbel_q100(np.array([1.0, np.nan]))[1],
                         "missing_annual_maximum")

    def test_parameter_formula_and_same_cell_tie_are_explicit(self):
        with tempfile.TemporaryDirectory(prefix="cmf-reservoir-params-") as directory:
            root = Path(directory)
            allocation = root / "allocation.csv"
            flows = root / "flows.csv"
            storage = root / "storage.csv"
            allocation.write_text(
                "ID,lat,lon,area_CaMa,ix,iy,cap_mcm,year,damname,rivname\n"
                "1,10,100,50,2,3,100,1990,Large,River\n"
                "2,10,100,40,2,3,90,1991,Small,River\n"
                "3,11,101,20,4,5,80,1992,AmbigA,River\n"
                "4,11,101,20,4,5,80,1993,AmbigB,River\n",
                encoding="utf-8",
            )
            flows.write_text(
                "GRAND_ID,Qn_m3s,Q100_m3s,ValidYears,Status,Reason\n"
                "1,40,90,30,valid,ok\n2,20,100,30,valid,ok\n"
                "3,20,100,30,valid,ok\n4,20,100,30,valid,ok\n",
                encoding="utf-8",
            )
            storage.write_text(
                "GRAND_ID,ObservedArea75_km2,FloodStorage_mcm,TotalStorage_mcm,Method,FallbackReason\n"
                "1,1,70,100,grsad_regeom,\n2,1,30,90,grsad_regeom,\n"
                "3,1,40,80,grsad_regeom,\n4,1,40,80,grsad_regeom,\n",
                encoding="utf-8",
            )
            parameters, decisions = assemble_parameters(allocation, flows, storage, 0.0)
            self.assertEqual([row["GRAND_ID"] for row in parameters], [1])
            self.assertEqual(parameters[0]["Qf_m3s"], "80")
            statuses = {row["GRAND_ID"]: row["Status"] for row in decisions}
            self.assertEqual(statuses[1], "selected")
            self.assertEqual(statuses[2], "excluded")
            self.assertEqual(statuses[3], "ambiguous")
            self.assertEqual(statuses[4], "ambiguous")


if __name__ == "__main__":
    unittest.main()
