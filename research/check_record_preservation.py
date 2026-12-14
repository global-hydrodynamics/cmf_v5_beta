#!/usr/bin/env python3
"""Compare canonical records and narrative files with a pre-change Git revision."""
from __future__ import annotations

import argparse
import csv
import io
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from research.record_schema import SCHEMAS


def git(root: Path, *args: str) -> bytes:
    return subprocess.run(["git", "-C", str(root.parent), *args], check=True, capture_output=True).stdout


def parse_csv(data: bytes) -> tuple[list[str], list[dict[str, str]]]:
    reader = csv.DictReader(io.StringIO(data.decode("utf-8-sig"), newline=""))
    return list(reader.fieldnames or []), list(reader)


def check(root: Path, revision: str) -> tuple[list[str], dict[str, int]]:
    issues: list[str] = []
    counts: dict[str, int] = {}
    export_dir: Path | None = None
    with tempfile.TemporaryDirectory(prefix="research-export-") as temporary:
        export_dir = Path(temporary)
        subprocess.run([
            sys.executable, str(root / "manage_records.py"), "--root", str(root),
            "export", "--output-dir", str(export_dir), "--legacy-schema",
        ], check=True, capture_output=True, text=True)
        for name in SCHEMAS:
            old_header, old_rows = parse_csv(git(root, "show", f"{revision}:research/{name}"))
            exported_header, exported_rows = parse_csv((export_dir / name).read_bytes())
            if exported_header != old_header:
                issues.append(f"{name}: legacy export header differs from baseline")
                continue
            exported_by_id = {row[old_header[0]]: row for row in exported_rows}
            for old_row in old_rows:
                if exported_by_id.get(old_row[old_header[0]]) != old_row:
                    issues.append(f"{name}: legacy export differs for {old_row[old_header[0]]}")
                    break

    for name in SCHEMAS:
        old_header, old_rows = parse_csv(git(root, "show", f"{revision}:research/{name}"))
        current_header, current_rows = parse_csv((root / name).read_bytes())
        id_field = old_header[0]
        current_by_id = {row[id_field]: row for row in current_rows}
        missing = [row[id_field] for row in old_rows if row[id_field] not in current_by_id]
        altered = [(row[id_field], field) for row in old_rows for field in old_header
                   if current_by_id.get(row[id_field], {}).get(field) != row.get(field, "")]
        if missing:
            issues.append(f"{name}: missing historical IDs {missing[:5]}")
        if altered:
            issues.append(f"{name}: changed historical values {altered[:5]}")
        if current_header[:len(old_header)] != old_header:
            issues.append(f"{name}: original columns/order were not preserved")
        counts[name] = len(old_rows)

    record_paths = git(root, "ls-tree", "-r", "--name-only", revision, "research/records").decode().splitlines()
    decision_paths = git(root, "ls-tree", "-r", "--name-only", revision, "research/decisions").decode().splitlines()
    markdown_paths = [path for path in record_paths + decision_paths if path.endswith(".md")]
    for repo_path in markdown_paths:
        try:
            old = git(root, "show", f"{revision}:{repo_path}")
            new = (root.parent / repo_path).read_bytes()
        except (subprocess.CalledProcessError, OSError) as exc:
            issues.append(f"{repo_path}: historical detail file unavailable: {exc}")
            continue
        if old != new:
            issues.append(f"{repo_path}: pre-existing narrative bytes changed")
    counts["historical_markdown_files"] = len(markdown_paths)
    return issues, counts


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parent)
    parser.add_argument("--revision", required=True, help="Git revision before manager schema changes")
    args = parser.parse_args()
    issues, counts = check(args.root.resolve(), args.revision)
    print("Compared historical records:", ", ".join(f"{name}={count}" for name, count in counts.items()))
    if issues:
        for issue in issues:
            print(f"FAIL: {issue}")
        raise SystemExit(1)
    print("PASS: pre-existing IDs/fields/values, legacy-compatible CSV export, and research-record Markdown bytes are preserved.")


if __name__ == "__main__":
    main()
