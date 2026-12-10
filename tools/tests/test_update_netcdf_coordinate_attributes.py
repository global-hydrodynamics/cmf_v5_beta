"""Focused tests for the NetCDF coordinate metadata utility."""

from __future__ import annotations

import hashlib
import tempfile
import unittest
from pathlib import Path

from netCDF4 import Dataset

from tools.update_netcdf_coordinate_attributes import inspect_file


class CoordinateAttributeTests(unittest.TestCase):
    def create_sample(self, path: Path) -> None:
        with Dataset(path, "w", format="NETCDF4") as dataset:
            dataset.createDimension("time", 2)
            dataset.createDimension("point", 1)
            dataset.createVariable("time", "f8", ("time",))[:] = [0.0, 1.0]
            dataset.variables["time"].units = "hours since 2001-01-01 00:00:00"
            dataset.variables["time"].calendar = "noleap"
            dataset.variables["time"].bounds = "time_bounds"
            dataset.createDimension("bounds", 2)
            dataset.createVariable("time_bounds", "f8", ("time", "bounds"))[:] = [[0, 1], [1, 2]]
            dataset.createVariable("lon", "f8", ("point",))[:] = [102.6]
            dataset.variables["lon"].units = "degrees_east"
            dataset.createVariable("lat", "f8", ("point",))[:] = [17.9]
            dataset.variables["lat"].units = "degrees_north"
            dataset.createVariable("ix", "i4", ("point",))[:] = [52]

    @staticmethod
    def digest(path: Path) -> str:
        return hashlib.sha256(path.read_bytes()).hexdigest()

    def test_check_mode_does_not_write_and_update_is_idempotent(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "coordinates.nc"
            self.create_sample(path)
            before = self.digest(path)
            count, messages = inspect_file(path, check_only=True)
            self.assertGreater(count, 0)
            self.assertTrue(any("MISSING" in item for item in messages))
            self.assertEqual(before, self.digest(path))

            count, _ = inspect_file(path, check_only=False)
            self.assertGreater(count, 0)
            count, messages = inspect_file(path, check_only=False)
            self.assertEqual(count, 0)
            self.assertTrue(any("OK" in item for item in messages))
            with Dataset(path) as dataset:
                self.assertEqual(dataset.variables["time"].standard_name, "time")
                self.assertEqual(dataset.variables["time"].axis, "T")
                self.assertEqual(dataset.variables["time"].calendar, "noleap")
                self.assertEqual(dataset.variables["lon"].standard_name, "longitude")
                self.assertFalse(hasattr(dataset.variables["lon"], "axis"))
                self.assertFalse(hasattr(dataset.variables["ix"], "standard_name"))

    def test_static_geographic_coordinates_get_xy_axes(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "map.nc"
            with Dataset(path, "w") as dataset:
                dataset.createDimension("lat", 2)
                dataset.createDimension("lon", 2)
                dataset.createVariable("lat", "f8", ("lat",))[:] = [1, 0]
                dataset.createVariable("lon", "f8", ("lon",))[:] = [10, 11]
                dataset.createVariable("map_data", "i4", ("lat", "lon"))[:] = [[1, 2], [3, 4]]
            inspect_file(path, check_only=False)
            with Dataset(path) as dataset:
                self.assertEqual(dataset.variables["lon"].axis, "X")
                self.assertEqual(dataset.variables["lat"].axis, "Y")
                self.assertEqual(dataset.variables["lon"].units, "degrees_east")
                self.assertEqual(dataset.variables["lat"].units, "degrees_north")

    def test_missing_time_basis_is_reported_without_inference(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "unknown_time.nc"
            with Dataset(path, "w") as dataset:
                dataset.createDimension("time", 1)
                dataset.createVariable("time", "i4", ("time",))[:] = [0]
            _, messages = inspect_file(path, check_only=False)
            self.assertTrue(any("time units are missing" in item for item in messages))
            with Dataset(path) as dataset:
                self.assertEqual(dataset.variables["time"].standard_name, "time")
                self.assertEqual(dataset.variables["time"].axis, "T")
                self.assertFalse(hasattr(dataset.variables["time"], "units"))
                self.assertFalse(hasattr(dataset.variables["time"], "calendar"))

    def test_conflicting_coordinate_is_reported_without_partial_updates(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "conflicting_lon.nc"
            with Dataset(path, "w") as dataset:
                dataset.createDimension("lon", 1)
                longitude = dataset.createVariable("lon", "f8", ("lon",))
                longitude.standard_name = "projection_x_coordinate"
            count, messages = inspect_file(path, check_only=False)
            self.assertEqual(count, 0)
            self.assertTrue(any("conflicts with longitude" in item for item in messages))
            with Dataset(path) as dataset:
                longitude = dataset.variables["lon"]
                self.assertEqual(longitude.standard_name, "projection_x_coordinate")
                self.assertFalse(hasattr(longitude, "units"))
                self.assertFalse(hasattr(longitude, "axis"))


if __name__ == "__main__":
    unittest.main()
