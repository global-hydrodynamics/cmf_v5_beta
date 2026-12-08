"""Focused tests for the upstream-inflow routing overlay."""
import unittest
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "code"))
from param_inflow_set_map import build_overlay


def synthetic_map():
    nextxy = np.full((2, 2, 5), -9999, dtype=np.int32)
    nextxy[:, 0, :] = np.array([[3, 3, 4, 5, -9], [1, 1, 1, 1, -9]])
    nextxy[:, 1, :] = np.array([[2, 3, 4, 5, -9], [2, 2, 2, 2, -9]])
    groups = np.array([[1, 1, 1, 1, 1], [2, 2, 2, 2, 2]], dtype=np.int32)
    return nextxy, groups


class InflowMapTests(unittest.TestCase):
    def test_modes_exclude_upstream_and_preserve_point_cell(self):
        nextxy, groups = synthetic_map()
        points = [{"id": 7, "ix": 3, "iy": 1}]
        cut, inflow_mask, selected = build_overlay(nextxy, groups, points, "INFLOW_BASINS")
        self.assertEqual(selected, [1])
        np.testing.assert_array_equal(inflow_mask[0], [-2, -2, 7, 0, 0])
        self.assertTrue(np.all(cut[:, 0, :2] == -9999))
        np.testing.assert_array_equal(cut[:, 0, 2:], nextxy[:, 0, 2:])
        _, all_mask, _ = build_overlay(nextxy, groups, points, "ALL_BASINS")
        np.testing.assert_array_equal(all_mask[1], [0, 0, 0, 0, 0])

    def test_inflow_basins_requires_group_array(self):
        nextxy, _ = synthetic_map()
        points = [{"id": 7, "ix": 3, "iy": 1}]
        with self.assertRaisesRegex(ValueError, "requires a basin-group array"):
            build_overlay(nextxy, None, points, "INFLOW_BASINS")

    def test_independent_points_keep_ids(self):
        nextxy, groups = synthetic_map()
        points = [{"id": 4, "ix": 3, "iy": 1}, {"id": 9, "ix": 3, "iy": 2}]
        _, mask, _ = build_overlay(nextxy, groups, points, "ALL_BASINS")
        self.assertEqual(mask[0, 2], 4)
        self.assertEqual(mask[1, 2], 9)
        self.assertEqual(mask[0, 0], -2)
        self.assertEqual(mask[1, 0], -2)

    def test_out_of_range_and_invalid_cells_are_rejected(self):
        nextxy, groups = synthetic_map()
        with self.assertRaisesRegex(ValueError, "outside the map"):
            build_overlay(nextxy, groups, [{"id": 1, "ix": 6, "iy": 1}], "INFLOW_BASINS")
        nextxy[:, 1, 4] = -9999
        with self.assertRaisesRegex(ValueError, "invalid/ocean cell"):
            build_overlay(nextxy, groups, [{"id": 2, "ix": 5, "iy": 2}], "ALL_BASINS")

    def test_duplicate_and_nested_points_are_rejected(self):
        nextxy, groups = synthetic_map()
        duplicate_cell = [{"id": 1, "ix": 3, "iy": 1}, {"id": 2, "ix": 3, "iy": 1}]
        with self.assertRaisesRegex(ValueError, "multiple inflow points"):
            build_overlay(nextxy, groups, duplicate_cell, "ALL_BASINS")
        duplicate_id = [{"id": 1, "ix": 3, "iy": 1}, {"id": 1, "ix": 4, "iy": 1}]
        with self.assertRaisesRegex(ValueError, "unique and positive"):
            build_overlay(nextxy, groups, duplicate_id, "ALL_BASINS")
        nested = [{"id": 1, "ix": 3, "iy": 1}, {"id": 2, "ix": 4, "iy": 1}]
        with self.assertRaisesRegex(ValueError, "nested point"):
            build_overlay(nextxy, groups, nested, "ALL_BASINS")
