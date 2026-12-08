"""Focused tests for inflow dataset time and partition contracts."""

from __future__ import annotations

import csv
import tempfile
import unittest
from datetime import datetime, timedelta
from pathlib import Path

import numpy as np
from netCDF4 import Dataset, num2date

from inflow.tools.inflow_dataset_common import (
    PARTITIONS,
    expected_times,
    parse_datetime,
    partition_path,
    read_csv_partitions,
    read_points,
    validate_values,
    write_csv_partitions,
    write_netcdf_partitions,
)


class InflowDatasetTests(unittest.TestCase):
    def setUp(self) -> None:
        self.points = [
            {"id": 4, "name": "Point four", "ix": 2, "iy": 3,
             "lat": 15.0, "lon": 103.0, "uparea": 10.0},
            {"id": 1, "name": "Point one", "ix": 5, "iy": 6,
             "lat": None, "lon": None, "uparea": None},
        ]
        self.start = datetime(2001, 12, 31)
        self.end = datetime(2002, 1, 2)
        self.times = expected_times(self.start, self.end, 1)
        self.values = np.column_stack((
            np.asarray(np.arange(48) * 0.123456789, dtype=np.float32).astype(float),
            np.asarray(np.arange(48) * 0.987654321, dtype=np.float32).astype(float),
        ))

    def test_partition_names_cover_all_modes_and_boundaries(self) -> None:
        day = self.start
        self.assertEqual(partition_path(Path("."), "SEQ", day, "csv").name, "inflow.csv")
        self.assertEqual(partition_path(Path("."), "YEAR", day, "csv").name, "inflow_2001.csv")
        self.assertEqual(partition_path(Path("."), "MON", day, "csv").name, "inflow_200112.csv")
        self.assertEqual(partition_path(Path("."), "DAY", day, "csv").name, "inflow_20011231.csv")
        self.assertEqual(partition_path(Path("."), "YEAR", self.end - timedelta(hours=1), "nc").name, "inflow_2002.nc")

    def test_csv_partition_round_trip_and_id_mapping(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            paths = write_csv_partitions(directory, self.points, "DAY", self.times, self.values)
            self.assertEqual(len(paths), 2)
            times, values = read_csv_partitions(directory, self.points, "DAY", self.times)
            self.assertEqual(times, self.times)
            np.testing.assert_array_equal(values, self.values)
            # CSV order is deliberately reversed; values remain associated by ID.
            file = paths[0]
            with file.open(encoding="utf-8") as stream:
                rows = list(csv.reader(stream))
            file.write_text("time,Q1,Q4\n" + "\n".join(
                f"{row[0]},{row[2]},{row[1]}" for row in rows[1:]
            ) + "\n", encoding="utf-8")
            times, values = read_csv_partitions(directory, self.points, "DAY", self.times)
            np.testing.assert_array_equal(values, self.values)

    def test_padded_point_csv_and_supplemental_columns(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "points.csv"
            path.write_text(
                "id   ,name              ,ix,iy,lat  ,lon   ,uparea,supplement\n"
                ' 1   ,Ubon Ratchathani  ,52,80,15.22,104.86,106544.1,"Lower, Mekong"\n',
                encoding="utf-8",
            )
            points = read_points(path)
            self.assertEqual(points[0]["name"], "Ubon Ratchathani")
            self.assertEqual((points[0]["id"], points[0]["ix"], points[0]["iy"]), (1, 52, 80))
            self.assertEqual(points[0]["uparea"], 106544.1)

    def test_padded_output_columns_align_and_round_trip(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            paths = write_csv_partitions(directory, self.points, "SEQ", self.times[:3], self.values[:3])
            lines = paths[0].read_text(encoding="utf-8").splitlines()
            comma_positions = [[index for index, char in enumerate(line) if char == ","] for line in lines]
            self.assertTrue(all(position == comma_positions[0] for position in comma_positions[1:]))
            self.assertTrue(all(line == line.rstrip() for line in lines))
            times, values = read_csv_partitions(directory, self.points, "SEQ", self.times[:3])
            self.assertEqual(times, self.times[:3])
            np.testing.assert_array_equal(values, self.values[:3])

    def test_unpadded_legacy_csv_remains_readable(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            path = directory / "inflow.csv"
            path.write_text(
                "time,Q1,Q4\n"
                f"{self.times[0].isoformat(timespec='minutes')},9.87654321,1.23456789\n"
                f"{self.times[1].isoformat(timespec='minutes')},8.76543219,2.34567891\n",
                encoding="utf-8",
            )
            times, values = read_csv_partitions(directory, self.points, "SEQ", self.times[:2])
            self.assertEqual(times, self.times[:2])
            np.testing.assert_array_equal(values, np.array([[1.23456789, 9.87654321], [2.34567891, 8.76543219]]))

    def test_netcdf_partition_preserves_cf_time_bounds_and_values(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            paths = write_netcdf_partitions(
                Path(temporary), self.points, "DAY", self.times, self.values, 1,
                self.start, "unit test",
            )
            self.assertEqual(len(paths), 2)
            with Dataset(paths[0]) as dataset:
                self.assertEqual(dataset.variables["inflow"].dimensions, ("time", "point"))
                self.assertEqual(dataset.variables["inflow"].units, "m3/s")
                self.assertEqual(dataset.variables["time"].bounds, "time_bounds")
                self.assertEqual(dataset.variables["ix"][:].tolist(), [2, 5])
                self.assertTrue(np.ma.is_masked(dataset.variables["uparea"][1]))
                np.testing.assert_array_equal(dataset.variables["inflow"][:], self.values[:24].astype("f4"))
                decoded = num2date(dataset.variables["time"][:], dataset.variables["time"].units,
                                   calendar=dataset.variables["time"].calendar,
                                   only_use_cftime_datetimes=False)
                self.assertEqual(dataset.variables["time"].calendar, "standard")
                self.assertEqual(decoded[0].day, 31)

    def test_extracted_csv_precision_is_one_decimal(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            paths = write_csv_partitions(
                Path(temporary), self.points, "SEQ", self.times[:2],
                self.values[:2], decimal_places=1,
            )
            with paths[0].open(newline="", encoding="utf-8") as stream:
                rows = list(csv.reader(stream))
            self.assertEqual(rows[1], ["2001-12-31T00:00", "0.0", "0.0"])
            _, rounded = read_csv_partitions(Path(temporary), self.points, "SEQ", self.times[:2])
            np.testing.assert_array_equal(rounded, np.round(self.values[:2], 1))
            self.assertLessEqual(float(np.max(np.abs(rounded - self.values[:2]))), 0.05)

    def test_user_csv_precision_is_not_rounded_during_netcdf_conversion(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            values = np.array([[1.23456789, 9.87654321], [2.34567891, 8.76543219]])
            write_csv_partitions(directory, self.points, "SEQ", self.times[:2], values)
            _, loaded = read_csv_partitions(directory, self.points, "SEQ", self.times[:2])
            np.testing.assert_array_equal(loaded, values)
            files = write_netcdf_partitions(
                directory / "nc", self.points, "SEQ", self.times[:2], loaded, 1,
                self.times[0], "precision check",
            )
            with Dataset(files[0]) as dataset:
                np.testing.assert_array_equal(dataset.variables["inflow"][:], values.astype("f4"))

    def test_csv_and_netcdf_support_every_partition(self) -> None:
        expected_files = {"SEQ": 1, "YEAR": 2, "MON": 2, "DAY": 2}
        for mode in PARTITIONS:
            with self.subTest(mode=mode), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                csv_dir = root / "csv"
                nc_dir = root / "nc"
                csv_paths = write_csv_partitions(csv_dir, self.points, mode, self.times, self.values)
                read_times, read_values = read_csv_partitions(csv_dir, self.points, mode, self.times)
                self.assertEqual(len(csv_paths), expected_files[mode])
                self.assertEqual(read_times, self.times)
                np.testing.assert_array_equal(read_values, self.values)
                nc_paths = write_netcdf_partitions(
                    nc_dir, self.points, mode, self.times, self.values, 1,
                    self.start, "partition test",
                )
                self.assertEqual(len(nc_paths), expected_files[mode])
                joined = []
                for path in nc_paths:
                    with Dataset(path) as dataset:
                        joined.extend(np.asarray(dataset["inflow"][:], dtype=float))
                np.testing.assert_array_equal(np.asarray(joined), self.values.astype("f4"))

    def test_time_and_nonnegative_value_validation(self) -> None:
        validate_values(self.times, self.values, self.times, 1)
        with self.assertRaisesRegex(ValueError, "time coverage"):
            validate_values(self.times[:-1], self.values[:-1], self.times, 1)
        negative = self.values.copy()
        negative[3, 0] = -1
        with self.assertRaisesRegex(ValueError, "negative inflow"):
            validate_values(self.times, negative, self.times, 1)
        with self.assertRaises(ValueError):
            parse_datetime("2001-01-01T00:00+01:00")


if __name__ == "__main__":
    unittest.main()
