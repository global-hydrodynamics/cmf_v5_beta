"""Focused operations and atomicity tests for the Research Record Manager."""
from __future__ import annotations

import csv
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import research.record_manager as manager
from research.record_manager import RecordError, read_tables, submit
from research.record_schema import SCHEMAS
from research.validate_records import validate_records


def make_store(parent: Path) -> Path:
    root = parent / "research"
    root.mkdir()
    for name, columns in SCHEMAS.items():
        with (root / name).open("w", newline="", encoding="utf-8") as stream:
            csv.writer(stream).writerow(columns)
    for directory in ("records/discussions", "records/knowledge_gaps", "records/human_interventions",
                      "records/validation_runs", "records/decisions", "decisions"):
        (root / directory).mkdir(parents=True, exist_ok=True)
    return root


class RecordManagerTests(unittest.TestCase):
    def test_batch_links_task_validation_and_finish_with_symbolic_id(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = make_store(Path(temp))
            result = submit([
                {"op": "start", "as": "task", "objective": "Fixture task", "narrative": "Approved scope is retained."},
                {"op": "validation", "as": "check", "task_id": "$task", "command": "python check.py",
                 "result": "pass", "expected": "valid", "observed": "valid"},
                {"op": "finish", "task_id": "$task", "outcome": "Completed the focused fixture.",
                 "lifecycle_status": "completed_scope", "validation_ids": ["$check"]},
            ], root)
            ids = [next(iter(item.values())) for item in result["results"]]
            tables, errors, _ = validate_records(root)
            self.assertEqual(errors, [])
            self.assertEqual(tables["development_tasks.csv"][0]["lifecycle_status"], "completed_scope")
            self.assertEqual(tables["development_tasks.csv"][0]["validation_ids"], ids[1])
            self.assertEqual(len(tables["events.csv"]), 3)
            task_detail = root / "records" / f"{ids[0]}.md"
            self.assertIn("Approved scope is retained.", task_detail.read_text())
            self.assertIn("Recorded completion", task_detail.read_text())

    def test_invalid_batch_leaves_all_files_unchanged(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = make_store(Path(temp))
            before = {path: path.read_bytes() for path in root.glob("*.csv")}
            with self.assertRaises(RecordError):
                submit([
                    {"op": "start", "as": "task", "objective": "Should roll back"},
                    {"op": "validation", "task_id": "$missing", "command": "x", "result": "pass",
                     "expected": "x", "observed": "x"},
                ], root)
            self.assertEqual(before, {path: path.read_bytes() for path in root.glob("*.csv")})

    def test_gap_add_and_resolution_preserve_narrative_and_link_events(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = make_store(Path(temp))
            created = submit([{"op": "gap", "as": "gap", "category": "interface",
                "evidence_basis": "source-code evidence", "status": "open",
                "narrative": "Question: which path is authoritative?"}], root)
            gap_id = created["results"][0]["gap_id"]
            detail = root / "records/knowledge_gaps" / f"{gap_id}.md"
            self.assertIn("Question: which path is authoritative?", detail.read_text())
            submit([{"op": "resolve_gap", "gap_id": gap_id, "status": "closed",
                     "resolution": "The specification confirms the path.", "evidence_refs": "design.md"}], root)
            row = read_tables(root)["knowledge_gaps.csv"][0]
            self.assertEqual(row["status"], "closed")
            self.assertEqual(len(row["event_id"].split(";")), 2)
            self.assertIn("The specification confirms", detail.read_text())

    def test_dry_run_does_not_write_and_export_is_deterministic(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = make_store(Path(temp))
            operation = [{"op": "event", "summary": "Preview", "timestamp_precision": "second"}]
            preview = submit(operation, root, dry_run=True)
            self.assertTrue(preview["dry_run"])
            self.assertEqual(len(read_tables(root)["events.csv"]), 0)
            submit(operation, root)
            first = (root / "events.csv").read_bytes()
            # The export representation is the same canonical, deterministic serializer.
            from research.record_manager import _serialize_table
            second = _serialize_table("events.csv", read_tables(root)["events.csv"])
            self.assertEqual(first, second)

    def test_unmodified_tables_keep_their_original_serialization(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = make_store(Path(temp))
            path = root / "discussions.csv"
            original = path.read_bytes().replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
            path.write_bytes(original)
            result = submit([{"op": "event", "summary": "Only event table changes"}], root)
            self.assertEqual(path.read_bytes(), original)
            self.assertEqual(result["changed_files"], ["research/events.csv"])

    def test_invalid_reference_rejected_without_partial_write(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = make_store(Path(temp))
            with self.assertRaises(RecordError):
                submit([{"op": "validation", "task_id": "DT-9999", "command": "x", "result": "pass",
                         "expected": "x", "observed": "x"}], root)
            self.assertEqual(len(read_tables(root)["events.csv"]), 0)

    def test_request_id_makes_retry_return_original_ids(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = make_store(Path(temp))
            operation = [{"op": "event", "request_id": "retry-key-1", "summary": "Once only"}]
            first = submit(operation, root)
            retry = submit(operation, root)
            self.assertEqual(first["results"], retry["results"])
            self.assertTrue(retry["duplicate_request"])
            self.assertEqual(len(read_tables(root)["events.csv"]), 1)
            with self.assertRaises(RecordError):
                submit([{"op": "event", "request_id": "retry-key-1", "summary": "Different content"}], root)

    def test_post_write_validation_failure_rolls_back_all_replaced_files(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = make_store(Path(temp))
            before = {path: path.read_bytes() for path in root.glob("*.csv")}
            clean = ({}, [], [])
            invalid = ({}, ["injected focused failure"], [])
            with patch.object(manager, "validate_records", side_effect=[clean, invalid]):
                with self.assertRaises(RecordError):
                    submit([{"op": "event", "summary": "Must roll back"}], root)
            self.assertEqual(before, {path: path.read_bytes() for path in root.glob("*.csv")})

    def test_discussion_intervention_and_decision_are_indexed_and_linked(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = make_store(Path(temp))
            result = submit([
                {"op": "discussion", "title": "Reviewed discussion", "source_type": "developer note",
                 "source_reference": "unavailable", "review_status": "pending", "source_access": "unavailable",
                 "narrative": "Reviewed summary placeholder."},
                {"op": "intervention", "title": "Scope correction", "category": "scope choice",
                 "trigger": "Maintainer instruction", "impact": "Kept work bounded.", "narrative": "Recorded correction."},
                {"op": "decision", "title": "Keep the current record contract", "status": "accepted",
                 "rationale": "Preserves stable IDs and schemas."},
            ], root)
            tables, errors, _ = validate_records(root)
            self.assertEqual(errors, [])
            self.assertEqual(len(tables["discussions.csv"]), 1)
            self.assertEqual(len(tables["human_interventions.csv"]), 1)
            self.assertEqual(len(list((root / "records/decisions").glob("ADR-*.md"))), 1)
            self.assertEqual(len(result["results"]), 3)

    def test_decision_ids_share_both_existing_directories(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = make_store(Path(temp))
            (root / "decisions/ADR-0004-old.md").write_text("# ADR-0004: Earlier\n", encoding="utf-8")
            (root / "records/decisions/ADR-0008-current.md").write_text("# ADR-0008: Later\n", encoding="utf-8")
            result = submit([{"op": "decision", "title": "New decision", "status": "accepted",
                             "rationale": "Use the shared sequence."}], root)
            created = next((root / "records/decisions").glob("ADR-0009-*.md"), None)
            self.assertIsNotNone(created)
            self.assertEqual(result["results"][0]["record_id"], "ADR-0009")


if __name__ == "__main__":
    unittest.main()
