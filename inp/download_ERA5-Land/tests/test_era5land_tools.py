"""Offline tests for ERA5-Land forecast-cycle runoff conversion."""

from __future__ import annotations

import importlib.util
import tempfile
import unittest
from argparse import Namespace
from pathlib import Path
from unittest.mock import patch

TOOLS = Path(__file__).resolve().parents[1]


def load_tool(name: str):
    spec = importlib.util.spec_from_file_location(name, TOOLS / f"{name}.py")
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Cannot import {name}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


download = load_tool("download_era5land")
try:
    import numpy as np
    import pandas as pd
    import xarray as xr
    import netCDF4  # noqa: F401
except ImportError:
    convert_nc = runoff_info = None
    CONVERSION_DEPENDENCIES_AVAILABLE = False
else:
    convert_nc = load_tool("convert_CMF_nc")
    runoff_info = load_tool("make_CMF_runoff_info")
    CONVERSION_DEPENDENCIES_AVAILABLE = True


def accumulated_field(values, times):
    return xr.DataArray(
        np.asarray(values, dtype=np.float32)[:, None, None],
        dims=("time", "lat", "lon"),
        coords={"time": pd.to_datetime(times), "lat": [10.0], "lon": [20.0]},
        name="runoff",
        attrs={"units": "m"},
    )


class DownloaderRequestTests(unittest.TestCase):
    def make_args(self, **overrides):
        values = dict(
            year=2000, month=2, day=None, start_day=1, end_day=29,
            variable="runoff", time_step=6, area_nswe=[46.0, 24.0, 122.0, 154.0],
            area_is="edge", grid=0.1, retries=3,
        )
        values.update(overrides)
        return Namespace(**values)

    def test_monthly_request_is_daily_records_grouped_by_month(self):
        request = download.make_request(self.make_args(), "monthly")
        self.assertEqual(request["variable"], ["runoff"])
        self.assertEqual(request["day"], [f"{day:02d}" for day in range(1, 30)])
        self.assertEqual(request["time"], ["00:00", "06:00", "12:00", "18:00"])
        self.assertEqual(request["area"], [46.0, 122.0, 24.0, 154.0])
        self.assertEqual(request["data_format"], "netcdf")

    def test_center_area_expands_by_half_grid_and_reorders_for_cds(self):
        args = self.make_args(area_is="center")
        self.assertEqual(download.make_cds_area(args), [46.05, 121.95, 23.95, 154.05])

    def test_invalid_month_is_rejected_without_network_access(self):
        with self.assertRaisesRegex(ValueError, "month"):
            download.validate_args(self.make_args(month=13))


@unittest.skipUnless(CONVERSION_DEPENDENCIES_AVAILABLE, "requires NumPy, pandas, xarray, and NetCDF4")
class AccumulationCompatibilityTests(unittest.TestCase):
    def test_midnight_uses_previous_cycle_final_increment(self):
        data = accumulated_field(
            [2.2, 2.3, 2.4],
            ["2000-01-01T22", "2000-01-01T23", "2000-01-02T00"],
        )
        increments = convert_nc.accumulated_to_increments(
            data, timestep_hours=1,
            required_start=np.datetime64("2000-01-02"),
            required_end=np.datetime64("2000-01-03"),
        )
        np.testing.assert_allclose(increments.isel(lat=0, lon=0).values[-1], 0.1, atol=1e-6)

    def test_new_cycle_first_interval_uses_cycle_zero_baseline(self):
        data = accumulated_field(
            [2.2, 2.4, 0.2, 0.5],
            ["2000-01-01T18", "2000-01-02T00", "2000-01-02T06", "2000-01-02T12"],
        )
        increments = convert_nc.accumulated_to_increments(
            data, timestep_hours=6,
            required_start=np.datetime64("2000-01-02"),
            required_end=np.datetime64("2000-01-03"),
        )
        actual = increments.sel(time=slice("2000-01-02", "2000-01-02 23")).isel(lat=0, lon=0).values
        np.testing.assert_allclose(actual, [0.2, 0.2, 0.3], atol=1e-6)

    def test_three_hour_interval_and_complete_cycle_sum_across_year_boundary(self):
        times = pd.date_range("2000-12-31 00:00", "2001-01-02 00:00", freq="3h")
        values = []
        for stamp in times:
            if stamp.hour == 0:
                values.append(2.4)
            else:
                values.append(stamp.hour / 24.0)
        data = accumulated_field(values, times)
        increments = convert_nc.accumulated_to_increments(
            data, timestep_hours=3,
            required_start=np.datetime64("2001-01-01"),
            required_end=np.datetime64("2001-01-02"),
        )
        expected = increments.sel(time=slice("2001-01-01 03", "2001-01-02 00"))
        np.testing.assert_allclose(float(expected.isel(lat=0, lon=0).sum()), 2.4, rtol=1e-6)
        np.testing.assert_allclose(
            float(increments.sel(time="2001-01-01 00").isel(lat=0, lon=0)),
            2.4 - (21.0 / 24.0), rtol=1e-6,
        )

    def test_daily_accumulations_are_retained(self):
        data = accumulated_field(
            [0.2, 0.3], ["2000-01-01T00", "2000-01-02T00"]
        )
        increments = convert_nc.accumulated_to_increments(data, timestep_hours=24)
        np.testing.assert_allclose(increments.isel(lat=0, lon=0).values, [0.2, 0.3])

    def test_missing_required_predecessor_fails(self):
        data = accumulated_field([0.2], ["2000-01-01T00"])
        with self.assertRaisesRegex(ValueError, "Missing preceding ERA5-Land accumulation"):
            convert_nc.accumulated_to_increments(data, timestep_hours=6)

    def test_nan_values_remain_missing(self):
        data = accumulated_field(
            [0.05, 0.1, np.nan, 0.3],
            ["1999-12-31T18", "2000-01-01T00", "2000-01-01T06", "2000-01-01T12"],
        )
        increments = convert_nc.accumulated_to_increments(
            data, timestep_hours=6,
            required_start=np.datetime64("2000-01-01"),
            required_end=np.datetime64("2000-01-02"),
        )
        self.assertTrue(np.isnan(increments.isel(lat=0, lon=0).values[2]))

@unittest.skipUnless(CONVERSION_DEPENDENCIES_AVAILABLE, "requires NumPy, pandas, xarray, and NetCDF4")
class OutputFormatTests(unittest.TestCase):
    def test_netcdf_output_units_fill_and_latitude_order(self):
        raw = xr.Dataset(
            {"runoff": (("time", "lat", "lon"), np.array([
                [[0.05, 0.10], [0.15, 0.20]], [[0.4, 0.5], [0.6, 0.7]],
                [[0.5, 0.6], [0.7, 0.8]],
            ], dtype=np.float32), {"units": "m"})},
            coords={"time": pd.to_datetime(["1999-12-31T12", "2000-01-01T12", "2000-01-02T00"]), "lat": [0.0, 1.0], "lon": [10.0, 11.0]},
        )
        args = Namespace(
            input_variable="runoff", output_variable="runoff", timestep_hours=12, lat_order="NtoS", input_file_unit="daily",
            input_pattern="synthetic.nc",
        )
        result = convert_nc.build_output_dataset(
            raw, args, pd.Timestamp("2000-01-01").date(), pd.Timestamp("2000-01-01").date()
        )
        self.assertEqual(result["runoff"].attrs["units"], "mm")
        self.assertEqual(result["runoff"].attrs["cell_methods"], "time: sum")
        self.assertEqual(result["time"].attrs["bounds"], "time_bounds")
        np.testing.assert_array_equal(
            result["time_bounds"].values,
            np.array([[np.datetime64("2000-01-01T00"), np.datetime64("2000-01-01T12")],
                      [np.datetime64("2000-01-01T12"), np.datetime64("2000-01-02T00")]])
        )
        self.assertEqual(result.sizes["time"], 2)
        np.testing.assert_array_equal(result["lat"].values, [1.0, 0.0])
        with tempfile.TemporaryDirectory() as temp:
            target = Path(temp) / "runoff.nc"
            convert_nc.save_output(result, target, "runoff", 1.0e20, overwrite=False)
            with xr.open_dataset(target) as written:
                self.assertEqual(written["runoff"].dims, ("time", "lat", "lon"))
                self.assertEqual(written["runoff"].dtype, np.dtype("float32"))
                self.assertEqual(written["runoff"].attrs["units"], "mm")
                self.assertTrue(written["runoff"].encoding["zlib"])
                self.assertEqual(written["runoff"].encoding["complevel"], 3)
                self.assertTrue(written["runoff"].encoding["shuffle"])

    def test_daily_and_hourly_totals_match_same_physical_day(self):
        hourly_times = pd.date_range("2000-01-01", "2000-01-02", freq="h")
        hourly_values = np.array([
            0.024 if stamp.hour == 0 else stamp.hour * 0.001
            for stamp in hourly_times
        ], dtype=np.float32)[:, None, None]
        hourly_raw = xr.DataArray(
            hourly_values, dims=("time", "lat", "lon"),
            coords={"time": hourly_times, "lat": [0.0], "lon": [10.0]},
            name="runoff", attrs={"units": "m"},
        ).to_dataset()
        daily_raw = xr.DataArray(
            np.array([0.024, 0.030], dtype=np.float32)[:, None, None],
            dims=("time", "lat", "lon"),
            coords={"time": pd.to_datetime(["2000-01-02", "2000-01-03"]), "lat": [0.0], "lon": [10.0]},
            name="runoff", attrs={"units": "m"},
        ).to_dataset()
        common = dict(input_variable="runoff", output_variable="runoff", lat_order="NtoS",
                      input_file_unit="daily", input_pattern="synthetic.nc")
        hourly = convert_nc.build_output_dataset(
            hourly_raw, Namespace(timestep_hours=1, **common),
            pd.Timestamp("2000-01-01").date(), pd.Timestamp("2000-01-01").date(),
        )
        daily = convert_nc.build_output_dataset(
            daily_raw, Namespace(timestep_hours=24, **common),
            pd.Timestamp("2000-01-01").date(), pd.Timestamp("2000-01-01").date(),
        )
        self.assertEqual(float(hourly.runoff.sum()), 24.0)
        self.assertEqual(float(daily.runoff.sum()), 24.0)
        np.testing.assert_array_equal(hourly.time.values, pd.date_range("2000-01-01", periods=24, freq="h").values)
        np.testing.assert_array_equal(daily.time_bounds.values[0], np.array([
            np.datetime64("2000-01-01"), np.datetime64("2000-01-02")
        ]))






if __name__ == "__main__":
    unittest.main()
