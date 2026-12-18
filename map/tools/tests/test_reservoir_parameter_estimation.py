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
from reservoir_storage import (
    interpolate_regeom_storage,
    regularize_repeated_areas,
    scale_storage_to_total,
)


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
                "ID,lat,lon,area_CaMa,area_Input,ix,iy,cap_mcm,year,damname,rivname\n"
                "1,10,100,50,50,2,3,100,1990,Large,River\n"
                "2,10,100,40,500,2,3,90,1991,Small,River\n"
                "3,11,101,20,10,4,5,80,1992,AmbigA,River\n"
                "4,11,101,20,10,4,5,80,1993,AmbigB,River\n"
                "5,12,102,25,20,6,7,70,1994,FloodLarger,River\n"
                "6,12,102,25,30,6,7,70,1995,AreaLarger,River\n"
                "7,13,103,30,100,8,9,60,1996,AreaKnown,River\n"
                "8,13,103,30,,8,9,60,1997,AreaMissing,River\n"
                "9,14,104,35,20,12,13,65,1998,AreaSmallTie,River\n"
                "10,14,104,35,30,12,13,65,1999,AreaLargeTie,River\n",
                encoding="utf-8",
            )
            flows.write_text(
                "GRAND_ID,Qn_m3s,Q100_m3s,ValidYears,Status,Reason\n"
                "1,40,90,30,valid,ok\n2,20,100,30,valid,ok\n"
                "3,20,100,30,valid,ok\n4,20,100,30,valid,ok\n"
                "5,20,100,30,valid,ok\n6,20,100,30,valid,ok\n"
                "7,20,100,30,valid,ok\n8,20,100,30,valid,ok\n"
                "9,20,100,30,valid,ok\n10,20,100,30,valid,ok\n",
                encoding="utf-8",
            )
            storage.write_text(
                "GRAND_ID,ObservedArea75_km2,FloodStorage_mcm,TotalStorage_mcm,Method,FallbackReason\n"
                "1,1,70,100,grsad_regeom,\n2,1,30,90,grsad_regeom,\n"
                "3,1,40,80,grsad_regeom,\n4,1,40,80,grsad_regeom,\n"
                "5,1,30,70,grsad_regeom,\n6,1,20,70,grsad_regeom,\n"
                "7,1,20,60,grsad_regeom,\n8,1,20,60,grsad_regeom,\n"
                "9,1,25,65,grsad_regeom,\n10,1,25,65,grsad_regeom,\n",
                encoding="utf-8",
            )
            parameters, decisions = assemble_parameters(allocation, flows, storage, 0.0)
            self.assertEqual([row["GRAND_ID"] for row in parameters], [1, 5, 10])
            self.assertEqual(parameters[0]["Qf_m3s"], "80")
            statuses = {row["GRAND_ID"]: row["Status"] for row in decisions}
            self.assertEqual(statuses[1], "selected")
            self.assertEqual(statuses[2], "excluded")
            self.assertEqual(statuses[3], "ambiguous")
            self.assertEqual(statuses[4], "ambiguous")
            self.assertEqual(statuses[5], "selected")
            self.assertEqual(statuses[6], "excluded")
            self.assertEqual(statuses[7], "ambiguous")
            self.assertEqual(statuses[8], "ambiguous")
            self.assertEqual(statuses[9], "excluded")
            self.assertEqual(statuses[10], "selected")
            self.assertEqual(parameters[0]["UpArea_km2"], "50")
            self.assertEqual(decisions[1]["AreaInput_km2"], "500")

    def test_regeom_interpolation_and_repeated_area_regularization(self):
        areas = np.array([0.0, 1.0, 2.0])
        storages = np.array([0.0, 10.0, 30.0])
        self.assertEqual(interpolate_regeom_storage(areas, storages, 1.5)[0], 20.0)
        normal, flood = scale_storage_to_total(50.0, 100.0, 400.0)
        self.assertEqual(normal, 200.0)
        self.assertEqual(flood, 200.0)
        self.assertEqual(normal + flood, 400.0)

        repeated_areas = np.array([0.0, 1.0, 1.0, 1.0, 2.0])
        repeated_storage = np.array([0.0, 10.0, 15.0, 25.0, 40.0])
        depth = np.array([0.0, 1.0, 2.0, 3.0, 4.0])
        original_areas = repeated_areas.copy()
        original_storage = repeated_storage.copy()
        adjusted, applied = regularize_repeated_areas(repeated_areas, repeated_storage)
        self.assertTrue(applied)
        self.assertTrue(np.all(np.diff(adjusted) > 0.0))
        self.assertEqual(adjusted[0], repeated_areas[0])
        self.assertEqual(adjusted[-1], repeated_areas[-1])
        np.testing.assert_array_equal(depth, np.array([0.0, 1.0, 2.0, 3.0, 4.0]))
        np.testing.assert_array_equal(repeated_areas, original_areas)
        np.testing.assert_array_equal(repeated_storage, original_storage)
        boundary_adjusted, _ = regularize_repeated_areas(
            np.array([0.0, 0.0, 1.0, 2.0, 2.0]),
            np.array([0.0, 2.0, 3.0, 4.0, 5.0]),
        )
        self.assertTrue(np.all(np.diff(boundary_adjusted) > 0.0))
        self.assertEqual(boundary_adjusted[0], 0.0)
        self.assertEqual(boundary_adjusted[-1], 2.0)
        self.assertEqual(interpolate_regeom_storage(repeated_areas, repeated_storage, 1.0)[0], 10.0)
        self.assertEqual(interpolate_regeom_storage(repeated_areas, repeated_storage,
                                                    adjusted[2])[0], 15.0)
        with self.assertRaisesRegex(ValueError, "outside"):
            interpolate_regeom_storage(areas, storages, 2.1)
        with self.assertRaisesRegex(ValueError, "nondecreasing"):
            regularize_repeated_areas(np.array([0.0, 2.0, 1.0]),
                                      np.array([0.0, 2.0, 3.0]))

    def test_area_input_selection_is_independent_of_allocation_row_order(self):
        with tempfile.TemporaryDirectory(prefix="cmf-reservoir-order-") as directory:
            root = Path(directory)
            allocation = root / "allocation.csv"
            flows = root / "flows.csv"
            storage = root / "storage.csv"
            header = "ID,lat,lon,area_CaMa,area_Input,ix,iy,cap_mcm,year,damname,rivname\n"
            rows = [
                "11,10,100,50,20,2,3,100,1990,A,River\n",
                "12,10,100,50,30,2,3,100,1991,B,River\n",
            ]
            allocation.write_text(header + "".join(rows), encoding="utf-8")
            flows.write_text("GRAND_ID,Qn_m3s,Q100_m3s\n11,10,100\n12,10,100\n", encoding="utf-8")
            storage.write_text(
                "GRAND_ID,FloodStorage_mcm,TotalStorage_mcm,Method,FallbackReason\n"
                "11,40,100,grsad_regeom,\n12,40,100,grsad_regeom,\n", encoding="utf-8")
            first, _ = assemble_parameters(allocation, flows, storage, 0.0)
            allocation.write_text(header + "".join(reversed(rows)), encoding="utf-8")
            second, _ = assemble_parameters(allocation, flows, storage, 0.0)
            self.assertEqual([row["GRAND_ID"] for row in first], [12])
            self.assertEqual([row["GRAND_ID"] for row in second], [12])


if __name__ == "__main__":
    unittest.main()
