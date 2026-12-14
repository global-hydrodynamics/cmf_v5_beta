#!/usr/bin/env python3
"""One-time lossless schema extension for explicit task lifecycle status.

Only appends an empty `lifecycle_status` field to historical task rows. It never
infers status from legacy outcome text and refuses any unexpected source schema.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import io
import os
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from research.record_schema import SCHEMAS


def migrate(root: Path, apply: bool) -> None:
    path = root / "development_tasks.csv"
    original_hash = hashlib.sha256(path.read_bytes()).hexdigest()
    with path.open(newline="", encoding="utf-8-sig") as stream:
        reader = csv.reader(stream)
        rows = list(reader)
    expected = SCHEMAS["development_tasks.csv"]
    old = expected[:-1]
    if not rows:
        raise SystemExit("development_tasks.csv is empty")
    if rows[0] == expected:
        print("Already migrated; no changes made.")
        return
    if rows[0] != old:
        raise SystemExit(f"Unexpected source header; expected existing {old!r}, found {rows[0]!r}")
    if any(len(row) != len(old) for row in rows[1:]):
        raise SystemExit("A task row has unexpected width; no changes made.")
    updated = [expected, *[row + [""] for row in rows[1:]]]
    output = io.StringIO(newline="")
    csv.writer(output, lineterminator="\n").writerows(updated)
    if not apply:
        print(f"Preview: append one empty lifecycle_status column to {len(rows)-1} historical rows.")
        print("No historical status will be inferred. Re-run with --apply to write.")
        return
    if hashlib.sha256(path.read_bytes()).hexdigest() != original_hash:
        raise SystemExit("development_tasks.csv changed during migration preparation; no changes made.")
    fd, temporary = tempfile.mkstemp(prefix=".development_tasks.", dir=root)
    try:
        with os.fdopen(fd, "w", newline="", encoding="utf-8") as stream:
            stream.write(output.getvalue())
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, path)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)
    print(f"Added an empty lifecycle_status to {len(rows)-1} historical task rows.")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parent)
    parser.add_argument("--apply", action="store_true", help="write the verified schema extension")
    args = parser.parse_args()
    migrate(args.root.resolve(), args.apply)


if __name__ == "__main__":
    main()
