"""Focused tests for the NetCDF Map variable-name contract."""
from __future__ import annotations

import csv
import tempfile
import unittest
from pathlib import Path

import numpy as np
from netCDF4 import Dataset

from map.tools.code import mod_map_io
from map.tools.code.map_variable_names import (
    VariableResolutionError,
    load_variable_registry,
    normalize_variable_name,
    resolve_netcdf_variables,
)


class MapVariableNamesTests(unittest.TestCase):
    def setUp(self):
        self.tempdir = tempfile.TemporaryDirectory()
        self.registry = Path(self.tempdir.name) / "map_variables.csv"
        with self.registry.open("w", newline="", encoding="utf-8") as stream:
            writer = csv.DictWriter(stream, fieldnames=("filename", "name", "alt_name"))
            writer.writeheader()
            writer.writerows((
                {"filename": "nextxy.nc", "name": "nextx", "alt_name": "varx;next-XX;downstream_x"},
                {"filename": "nextxy.nc", "name": "nexty", "alt_name": "vary;next-YY"},
                {"filename": "<HIRES>/<AREA>.catmxy.nc", "name": "catmxx", "alt_name": "varx;catmx"},
                {"filename": "inpmat_<ROFFTAG>.nc", "name": "inpx", "alt_name": "varx;input_x"},
            ))
        load_variable_registry.cache_clear()

    def tearDown(self):
        load_variable_registry.cache_clear()
        self.tempdir.cleanup()

    def test_normalizes_only_ascii_case_and_allowed_separators(self):
        self.assertEqual(normalize_variable_name("Next-X_Y.z"), "nextxyz")
        self.assertEqual(normalize_variable_name("ÄBC"), "Äbc")

    def test_exact_standard_name_precedes_normalized_and_alias_names(self):
        resolved = resolve_netcdf_variables(
            ["nextx", "NEXT_X", "varx"], "nextxy.nc", ["nextx"], self.registry
        )
        self.assertEqual(resolved, {"nextx": "nextx"})

    def test_normalized_standard_name_precedes_registered_alias(self):
        resolved = resolve_netcdf_variables(
            ["NEXT_X", "downstream_x"], "nextxy.nc", ["nextx"], self.registry
        )
        self.assertEqual(resolved, {"nextx": "NEXT_X"})

    def test_aliases_are_checked_in_registry_order_and_logged(self):
        messages = []
        resolved = resolve_netcdf_variables(
            ["downstream_x", "varx"], "nextxy.nc", ["nextx"], self.registry,
            log=messages.append,
        )
        self.assertEqual(resolved, {"nextx": "varx"})
        self.assertEqual(len(messages), 1)

    def test_alias_rows_are_scoped_to_product(self):
        resolved = resolve_netcdf_variables(
            ["input_x"], "inpmat_ERA5land_global.nc", ["inpx"], self.registry
        )
        self.assertEqual(resolved, {"inpx": "input_x"})

    def test_high_resolution_aliases_match_resolution_and_area_path(self):
        resolved = resolve_netcdf_variables(
            ["catmx"], "1min/1min.catmxy.nc", ["catmxx"], self.registry
        )
        self.assertEqual(resolved, {"catmxx": "catmx"})

    def test_optional_missing_variable_can_be_omitted(self):
        resolved = resolve_netcdf_variables(
            [], "bifprm.nc", ["ovl_width"], self.registry, allow_missing=True
        )
        self.assertEqual(resolved, {})

    def test_ambiguous_normalized_candidate_is_rejected(self):
        with self.assertRaisesRegex(VariableResolutionError, "ambiguous"):
            resolve_netcdf_variables(
                ["NEXT_X", "next-x"], "nextxy.nc", ["nextx"], self.registry
            )

    def test_missing_name_reports_registered_aliases_and_available_names(self):
        with self.assertRaisesRegex(VariableResolutionError, "registered alt_name"):
            resolve_netcdf_variables([], "nextxy.nc", ["nextx"], self.registry)

    def test_alias_registered_for_multiple_variables_is_ambiguous(self):
        with self.registry.open("a", newline="", encoding="utf-8") as stream:
            csv.DictWriter(stream, fieldnames=("filename", "name", "alt_name")).writerow(
                {"filename": "nextxy.nc", "name": "nexty", "alt_name": "shared"}
            )
        with self.registry.open("r", newline="", encoding="utf-8") as stream:
            rows = list(csv.DictReader(stream))
        rows[0]["alt_name"] += ";shared"
        with self.registry.open("w", newline="", encoding="utf-8") as stream:
            writer = csv.DictWriter(stream, fieldnames=("filename", "name", "alt_name"))
            writer.writeheader()
            writer.writerows(rows)
        load_variable_registry.cache_clear()
        with self.assertRaisesRegex(VariableResolutionError, "ambiguous between"):
            resolve_netcdf_variables(["shared"], "nextxy.nc", ["nextx"], self.registry)

    def test_shared_map_reader_uses_registered_aliases(self):
        root = Path(self.tempdir.name) / "map"
        root.mkdir()
        previous = mod_map_io._MAP_FORMAT, mod_map_io._MAP_ROOT
        mod_map_io._MAP_FORMAT, mod_map_io._MAP_ROOT = "netcdf", root
        try:
            with Dataset(root / "nextxy.nc", "w") as dataset:
                dataset.createDimension("lat", 2)
                dataset.createDimension("lon", 3)
                dataset.createVariable("varx", "i4", ("lat", "lon"))[:] = np.arange(6).reshape(2, 3)
                dataset.createVariable("vary", "i4", ("lat", "lon"))[:] = np.arange(6, 12).reshape(2, 3)
            actual = mod_map_io.read_array(root / "nextxy.bin", "<i4", (2, 2, 3), records=2)
            np.testing.assert_array_equal(actual[0], np.arange(6).reshape(2, 3))
            np.testing.assert_array_equal(actual[1], np.arange(6, 12).reshape(2, 3))
        finally:
            mod_map_io._MAP_FORMAT, mod_map_io._MAP_ROOT = previous

    def test_shared_writer_keeps_standard_variable_names(self):
        root = Path(self.tempdir.name) / "map"
        root.mkdir()
        previous = mod_map_io._MAP_FORMAT, mod_map_io._MAP_ROOT
        mod_map_io._MAP_FORMAT, mod_map_io._MAP_ROOT = "netcdf", root
        grid = mod_map_io.Grid(3, 2, 1, np.float32(1), np.float32(0), np.float32(3),
                               np.float32(0), np.float32(2))
        try:
            values = np.arange(12, dtype="<i4").reshape(2, 2, 3)
            mod_map_io.write_raster(root / "nextxy.bin", values, "<i4", grid=grid)
            with Dataset(root / "nextxy.nc") as dataset:
                self.assertIn("nextx", dataset.variables)
                self.assertIn("nexty", dataset.variables)
                self.assertNotIn("varx", dataset.variables)
                self.assertNotIn("vary", dataset.variables)
        finally:
            mod_map_io._MAP_FORMAT, mod_map_io._MAP_ROOT = previous

    def test_shared_writer_writes_registered_inflow_overlay_and_metadata(self):
        root = Path(self.tempdir.name) / "map"
        root.mkdir()
        previous = mod_map_io._MAP_FORMAT, mod_map_io._MAP_ROOT, mod_map_io._REGISTRY
        mod_map_io._MAP_FORMAT, mod_map_io._MAP_ROOT = "netcdf", root
        mod_map_io._REGISTRY = [
            {"filename": "nextxy_inflow.nc", "name": "nextx", "record_index": "1",
             "long_name": "Downstream x", "units": "1-based grid index",
             "special_values": "endpoint values", "missing_value": "-9999"},
            {"filename": "nextxy_inflow.nc", "name": "nexty", "record_index": "2",
             "long_name": "Downstream y", "units": "1-based grid index",
             "special_values": "endpoint values", "missing_value": "-9999"},
            {"filename": "nextxy_inflow.nc", "name": "upst_mask", "record_index": "3",
             "long_name": "Upstream mask", "units": "1", "special_values": "mask codes",
             "missing_value": "-9999"},
        ]
        grid = mod_map_io.Grid(3, 2, 1, np.float32(1), np.float32(0), np.float32(3),
                               np.float32(0), np.float32(2))
        values = np.arange(18, dtype="<i4").reshape(3, 2, 3)
        try:
            mod_map_io.write_raster(
                root / "nextxy_inflow.nc", values, "<i4", grid=grid,
                global_attributes={"mask_mode": "ALL_BASINS"},
                variable_attributes={"upst_mask": {"flag_values": np.asarray([-3, -2, 0], dtype="i4")}},
                coordinate_attributes={"lon": {"standard_name": "longitude", "axis": "X"}},
            )
            with Dataset(root / "nextxy_inflow.nc") as dataset:
                self.assertEqual(dataset.dimensions["lat"].size, 2)
                self.assertEqual(dataset.dimensions["lon"].size, 3)
                self.assertEqual(dataset.getncattr("mask_mode"), "ALL_BASINS")
                self.assertEqual(dataset.getncattr("Conventions"), "CF-1.8")
                self.assertEqual(dataset.variables["lon"].getncattr("standard_name"), "longitude")
                self.assertEqual(dataset.variables["lon"].getncattr("axis"), "X")
                self.assertEqual(dataset.variables["lon"].getncattr("units"), "degrees_east")
                self.assertEqual(dataset.variables["lon"].getncattr("long_name"), "longitude")
                self.assertEqual(dataset.variables["lat"].getncattr("standard_name"), "latitude")
                self.assertEqual(dataset.variables["lat"].getncattr("axis"), "Y")
                self.assertEqual(dataset.variables["lat"].getncattr("units"), "degrees_north")
                for index, name in enumerate(("nextx", "nexty", "upst_mask")):
                    variable = dataset.variables[name]
                    self.assertEqual(variable.dtype, np.dtype("int32"))
                    self.assertEqual(variable.getncattr("_FillValue"), -9999)
                    self.assertEqual(variable.getncattr("long_name"), ("Downstream x", "Downstream y", "Upstream mask")[index])
                    np.testing.assert_array_equal(variable[:], values[index])
                np.testing.assert_array_equal(dataset.variables["upst_mask"].getncattr("flag_values"), [-3, -2, 0])
        finally:
            mod_map_io._MAP_FORMAT, mod_map_io._MAP_ROOT, mod_map_io._REGISTRY = previous

    def test_map_reader_prefers_exact_product_and_requested_records(self):
        previous = mod_map_io._REGISTRY
        mod_map_io._REGISTRY = [
            {"filename": "basin.nc", "name": "basin", "record_index": "1"},
            {"filename": "upbasin.nc", "name": "upbasin", "record_index": "1"},
            {"filename": "nextxy_inflow.nc", "name": "nextx", "record_index": "1"},
            {"filename": "nextxy_inflow.nc", "name": "nexty", "record_index": "2"},
            {"filename": "nextxy_inflow.nc", "name": "upst_mask", "record_index": "3"},
        ]
        try:
            self.assertEqual(mod_map_io._variable_definitions("basin"), [("basin", 1)])
            self.assertEqual(
                mod_map_io._variable_definitions("nextxy_inflow")[:2],
                [("nextx", 1), ("nexty", 2)],
            )
        finally:
            mod_map_io._REGISTRY = previous


if __name__ == "__main__":
    unittest.main()
