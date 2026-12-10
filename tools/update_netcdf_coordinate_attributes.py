#!/usr/bin/env python3
"""Inspect or add unambiguous CF coordinate attributes in NetCDF files.

Only coordinate variables with an evident geographic/time role are handled.
Values, dimensions, storage properties, and existing non-empty attributes are
never changed. Directories are non-recursive unless --recursive is supplied.
"""

from __future__ import annotations

import argparse
from pathlib import Path
from typing import Any

from netCDF4 import Dataset


GEOGRAPHIC = {
    "longitude": {"units": "degrees_east", "standard_name": "longitude", "long_name": "longitude", "axis": "X"},
    "latitude": {"units": "degrees_north", "standard_name": "latitude", "long_name": "latitude", "axis": "Y"},
}
TIME = {"standard_name": "time", "long_name": "time", "axis": "T"}
LON_NAMES = {"lon", "longitude"}
LAT_NAMES = {"lat", "latitude"}


def _value(variable: Any, name: str) -> str:
    return str(getattr(variable, name, "")).strip()


def _role(name: str, variable: Any) -> tuple[str | None, bool]:
    """Return (role, is_auxiliary) only when variable semantics are evident."""
    standard_name = _value(variable, "standard_name").lower()
    if standard_name in {"longitude", "latitude", "time"}:
        return standard_name, variable.dimensions != (name,)

    lower = name.lower()
    if variable.ndim == 1 and variable.dimensions == (name,):
        if lower in LON_NAMES:
            return "longitude", False
        if lower in LAT_NAMES:
            return "latitude", False
        if lower == "time":
            return "time", False

    units = _value(variable, "units").lower()
    if units in {"degrees_east", "degree_east", "degrees_e", "degree_e"}:
        return "longitude", True
    if units in {"degrees_north", "degree_north", "degrees_n", "degree_n"}:
        return "latitude", True

    # Auxiliary point/end-point coordinates use explicit geographic suffixes;
    # generic x/y and index variables are intentionally not inferred.
    if lower.endswith(("_lon", "_longitude")):
        return "longitude", True
    if lower.endswith(("_lat", "_latitude")):
        return "latitude", True
    return None, False


def _attribute_updates(name: str, variable: Any, role: str, auxiliary: bool) -> tuple[dict[str, str], list[str]]:
    expected = TIME if role == "time" else GEOGRAPHIC[role]
    updates: dict[str, str] = {}
    unresolved: list[str] = []
    if auxiliary and _value(variable, "axis"):
        unresolved.append(f"{name}: auxiliary coordinate has axis={_value(variable, 'axis')!r}; review manually")
    for attribute, standard in expected.items():
        if attribute == "axis" and auxiliary:
            continue
        current = _value(variable, attribute)
        if not current:
            updates[attribute] = standard
            continue
        if attribute == "units" and role in {"longitude", "latitude"}:
            valid = {
                "longitude": {"degrees_east", "degree_east", "degrees_e", "degree_e"},
                "latitude": {"degrees_north", "degree_north", "degrees_n", "degree_n"},
            }[role]
            if current.lower() not in valid:
                unresolved.append(f"{name}: existing units={current!r} conflicts with {role}")
        elif attribute == "standard_name" and current != standard:
            unresolved.append(f"{name}: existing standard_name={current!r} conflicts with {role}")
        elif attribute == "axis" and current != standard:
            unresolved.append(f"{name}: existing axis={current!r} conflicts with {role}")

    if role == "time":
        if not _value(variable, "units"):
            unresolved.append(f"{name}: time units are missing; calendar/time basis was not inferred")
        if not _value(variable, "calendar"):
            unresolved.append(f"{name}: calendar is missing; actual calendar was not inferred")
    if any("conflicts with" in issue or "auxiliary coordinate has axis" in issue
           for issue in unresolved):
        updates.clear()
    return updates, unresolved


def inspect_file(path: Path, check_only: bool) -> tuple[int, list[str]]:
    if path.is_symlink():
        return 0, [f"SKIP symlink: {path}"]
    updates: list[tuple[str, Any, str, str]] = []
    messages: list[str] = []
    with Dataset(path, "r" if check_only else "r+") as dataset:
        for name, variable in dataset.variables.items():
            role, auxiliary = _role(name, variable)
            if role is None:
                continue
            attributes, issues = _attribute_updates(name, variable, role, auxiliary)
            bounds_name = _value(variable, "bounds") if role == "time" else ""
            if bounds_name and bounds_name not in dataset.variables:
                issues.append(f"{name}: bounds references missing variable {bounds_name!r}")
            messages.extend(f"UNRESOLVED {path}: {issue}" for issue in issues)
            updates.extend((name, variable, attribute, value)
                           for attribute, value in attributes.items())
        if not check_only:
            for name, variable, attribute, value in updates:
                variable.setncattr(attribute, value)
                messages.append(f"ADDED {path}: {name}:{attribute}={value}")
        else:
            for name, _, attribute, value in updates:
                messages.append(f"MISSING {path}: {name}:{attribute}={value}")
    if not updates and not messages:
        messages.append(f"OK {path}: no coordinate metadata updates needed")
    return len(updates), messages


def candidates(paths: list[Path], recursive: bool) -> list[Path]:
    result: list[Path] = []
    for path in paths:
        if path.is_symlink():
            result.append(path)
        elif path.is_dir():
            iterator = path.rglob("*") if recursive else path.iterdir()
            result.extend(item for item in iterator if item.is_file() and not item.is_symlink() and item.suffix.lower() in {".nc", ".nc4", ".cdf"})
        else:
            result.append(path)
    return sorted(set(result))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("paths", nargs="+", type=Path, help="NetCDF files or directories")
    parser.add_argument("--check", action="store_true", help="report missing/conflicting metadata without writing")
    parser.add_argument("--recursive", action="store_true", help="recursively inspect directories; symlinks are never followed")
    args = parser.parse_args()
    files = candidates(args.paths, args.recursive)
    if not files:
        parser.error("no NetCDF files found")
    changed = 0
    failed = 0
    for path in files:
        try:
            count, messages = inspect_file(path, args.check)
            changed += count
            for message in messages:
                print(message)
        except (OSError, RuntimeError, ValueError) as error:
            failed += 1
            print(f"ERROR {path}: {error}")
    print(f"Processed {len(files)} file(s); {'missing' if args.check else 'added'} {changed} attribute(s); {failed} error(s).")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
