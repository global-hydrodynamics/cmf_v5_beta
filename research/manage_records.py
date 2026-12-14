#!/usr/bin/env python3
"""Create, query, export and validate CaMa-Flood research records.

Inputs: command-line fields or a JSON batch of reviewed record facts.
Canonical storage: the existing research CSV tables plus linked narrative files.
Workflow: parse -> validate local contracts -> allocate stable IDs -> stage -> commit atomically.
This tool stores supplied meaning; it does not summarize or infer research evidence.
"""
from __future__ import annotations

import argparse
import csv
import json
import sys
from datetime import date, datetime, timezone
from pathlib import Path
from typing import Any

RESEARCH = Path(__file__).resolve().parent
sys.path.insert(0, str(RESEARCH.parent))

from research.record_manager import (  # noqa: E402
    ROOT, RecordError, find_record, read_tables, records_for, submit, validate,
)
from research.record_schema import ID_COLUMNS, SCHEMAS  # noqa: E402


def _json_object(value: str) -> dict[str, Any]:
    try:
        result = json.loads(value)
    except json.JSONDecodeError as exc:
        raise argparse.ArgumentTypeError(f"invalid JSON: {exc}") from exc
    if not isinstance(result, dict):
        raise argparse.ArgumentTypeError("expected a JSON object")
    return result


def _read_batch(path: Path) -> list[dict[str, Any]]:
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise RecordError(f"cannot read batch JSON: {exc}") from exc
    operations = value.get("operations") if isinstance(value, dict) else value
    if not isinstance(operations, list) or not all(isinstance(item, dict) for item in operations):
        raise RecordError("batch input must be a JSON array or an object with an operations array")
    return operations


def _print_result(result: dict[str, Any], as_json: bool = False) -> None:
    if as_json:
        print(json.dumps(result, ensure_ascii=False, indent=2))
        return
    if result.get("duplicate_request"):
        print("Duplicate request detected; returning the original assigned IDs without changes.")
    else:
        print("Preview only; no files changed." if result.get("dry_run") else "Record updates applied.")
    for item in result["results"]:
        print("  " + ", ".join(f"{key}={value}" for key, value in item.items()))
    if result["changed_files"]:
        print("Changed files:")
        for path in result["changed_files"]:
            print(f"  {path}")


def _record_text(kind: str, record: dict[str, str] | Path) -> str:
    if isinstance(record, Path):
        return record.read_text(encoding="utf-8")
    return "\n".join(f"{key}: {value}" for key, value in record.items() if value)


def _show(identifier: str, root: Path) -> dict[str, Any]:
    tables = read_tables(root)
    found = find_record(identifier, tables, root)
    if not found:
        raise RecordError(f"record not found: {identifier}")
    kind, record = found
    detail = ""
    if isinstance(record, dict):
        detail_ref = record.get("record_path") or record.get("summary_path")
        if detail_ref:
            detail_path = root.parent / detail_ref
        elif record.get("task_id"):
            detail_path = root / "records" / f"{identifier}.md"
        else:
            detail_path = root / "records/validation_runs" / f"{identifier}.md"
        if detail_path.is_file():
            detail = detail_path.read_text(encoding="utf-8")
    return {"type": kind, "id": identifier,
            "fields": record if isinstance(record, dict) else {},
            "detail": detail or (record.read_text(encoding="utf-8") if isinstance(record, Path) else "")}


def _related(identifier: str, root: Path) -> list[dict[str, str]]:
    tables = read_tables(root)
    found = find_record(identifier, tables, root)
    if not found:
        raise RecordError(f"record not found: {identifier}")
    related: dict[str, tuple[str, dict[str, str]]] = {}
    for table, rows in tables.items():
        id_column = ID_COLUMNS[table][0]
        for row in rows:
            values = set()
            for key, value in row.items():
                if key.endswith("_id") or key.endswith("_ids") or key == "record_refs":
                    values.update(part.strip() for part in value.split(";") if part.strip())
            if identifier in values or identifier in row.get("record_refs", "").split(";"):
                if row[id_column] != identifier:
                    related[row[id_column]] = (table, row)
    output = []
    for record_id, (table, row) in sorted(related.items()):
        summary = row.get("summary") or row.get("objective") or row.get("category") or row.get("command") or ""
        output.append({"id": record_id, "type": table, "summary": summary})
    return output


def _list_records(root: Path, record_type: str | None, status: str | None) -> list[dict[str, str]]:
    tables = read_tables(root)
    output = []
    aliases = {"task": "development_tasks", "gap": "knowledge_gaps", "validation": "validation_runs",
               "discussion": "discussions", "intervention": "human_interventions", "event": "events"}
    selected_type = aliases.get(record_type or "", record_type)
    for filename, rows in tables.items():
        id_column = ID_COLUMNS[filename][0]
        if selected_type and selected_type not in {filename, filename.removesuffix(".csv")}:
            continue
        for row in rows:
            state = row.get("lifecycle_status") or row.get("status") or row.get("result") or row.get("outcome_status") or ""
            if status and state != status:
                continue
            summary = row.get("summary") or row.get("objective") or row.get("category") or row.get("command") or ""
            output.append({"id": row[id_column], "type": filename.removesuffix(".csv"),
                           "status": state or "status not recorded", "summary": summary})
    return output


def _search(root: Path, keyword: str) -> list[dict[str, str]]:
    needle = keyword.casefold()
    matches: dict[str, dict[str, str]] = {}
    for kind, record in records_for(root):
        text = _record_text(kind, record)
        if needle in text.casefold():
            first = next((line.strip() for line in text.splitlines() if needle in line.casefold()), "")
            if isinstance(record, Path):
                identity = record.stem
            else:
                identity = next((record[field] for field in record if field.endswith("_id") and record[field]), kind)
            matches.setdefault(identity, {"id": identity, "type": kind, "match": first[:220]})
    return list(matches.values())


def _event_time(value: str) -> datetime:
    if len(value) == 10:
        return datetime.combine(date.fromisoformat(value), datetime.min.time(), tzinfo=timezone.utc)
    return datetime.fromisoformat(value.replace("Z", "+00:00")).astimezone(timezone.utc)


def _status(root: Path) -> dict[str, Any]:
    tables = read_tables(root)
    tasks = tables["development_tasks.csv"]
    gaps = tables["knowledge_gaps.csv"]
    validations = tables["validation_runs.csv"]
    active = [row for row in tasks if row["lifecycle_status"] == "active"]
    implementation_complete = [row for row in tasks if row["lifecycle_status"] == "implementation_complete"]
    reviews = [row for row in tasks if row["lifecycle_status"] == "pending_maintainer_review"]
    deferred = [row for row in tasks if row["lifecycle_status"] in {"deferred", "blocked"}]
    completed = [row for row in tasks if row["lifecycle_status"] == "completed_scope"]
    unknown = sum(not row["lifecycle_status"] for row in tasks)
    closed = {"closed", "closed_out_of_scope", "closed_no_action", "verified"}
    open_gaps = [row for row in gaps if row["status"] == "open"]
    formalized = [row for row in gaps if row["status"] in {"formalized", "partially verified"}]
    limitations = [row for row in validations if row["result"] in {"partial_pass", "inconclusive", "fail"}]
    return {"active_tasks": [row["task_id"] for row in active],
            "implementation_complete_tasks": [row["task_id"] for row in implementation_complete],
            "pending_maintainer_review": [row["task_id"] for row in reviews],
            "deferred_or_blocked": [row["task_id"] for row in deferred],
            "completed_scope_tasks": [row["task_id"] for row in completed],
            "open_knowledge_gaps": [row["gap_id"] for row in open_gaps],
            "formalized_or_partially_verified_gaps": [row["gap_id"] for row in formalized],
            "closed_knowledge_gaps": [row["gap_id"] for row in gaps if row["status"] in closed],
            "validation_limitations": {"count": len(limitations), "validation_ids": [row["validation_id"] for row in limitations]},
            "legacy_tasks_unknown_status": unknown,
            "legacy_status_note": "Blank historic task state is unknown; no lifecycle was inferred from legacy prose."}


def _export(output_dir: Path, root: Path, legacy_schema: bool = False) -> None:
    tables = read_tables(root)
    output_dir.mkdir(parents=True, exist_ok=True)
    for name, rows in tables.items():
        columns = SCHEMAS[name]
        if legacy_schema and name == "development_tasks.csv":
            columns = [column for column in columns if column != "lifecycle_status"]
        with (output_dir / name).open("w", newline="", encoding="utf-8") as stream:
            writer = csv.DictWriter(stream, fieldnames=columns, lineterminator="\n",
                                    extrasaction="ignore" if legacy_schema else "raise")
            writer.writeheader()
            writer.writerows(rows)
    label = "legacy-compatible" if legacy_schema else "current compatible"
    print(f"Exported {label} research tables to {output_dir}")


def parser() -> argparse.ArgumentParser:
    result = argparse.ArgumentParser(description="Manage local CaMa-Flood research records.")
    result.add_argument("--root", type=Path, default=ROOT, help=argparse.SUPPRESS)
    result.add_argument("--json", action="store_true", help="emit machine-readable JSON output")
    commands = result.add_subparsers(dest="command", required=True)
    start = commands.add_parser("start", help="create a task and its instruction event")
    start.add_argument("--objective", required=True)
    start.add_argument("--owner", default="")
    start.add_argument("--branch", default="")
    start.add_argument("--evidence-refs", default="")
    start.add_argument("--narrative", default="", help="optional reviewed task context in Markdown")
    start.add_argument("--request-id", default="", help="optional retry-safe operation key")
    start.add_argument("--dry-run", action="store_true")
    finish = commands.add_parser("finish", help="record task outcome and completion event")
    finish.add_argument("task_id")
    finish.add_argument("--outcome", required=True)
    finish.add_argument("--status", choices=sorted({
        "implementation_complete", "pending_maintainer_review", "completed_scope", "deferred", "blocked"
    }), required=True)
    finish.add_argument("--validation-ids", default="")
    finish.add_argument("--end-commit", default="")
    finish.add_argument("--request-id", default="")
    finish.add_argument("--dry-run", action="store_true")
    add = commands.add_parser("add", help="add a reviewed event, validation, gap, decision, discussion, or intervention")
    add.add_argument("record_type", choices=["event", "validation", "gap", "decision", "discussion", "intervention"])
    add.add_argument("--data", type=_json_object, required=True, help="JSON object of supplied record facts")
    add.add_argument("--request-id", default="")
    add.add_argument("--dry-run", action="store_true")
    resolve = commands.add_parser("resolve", help="append an evidenced resolution to a Knowledge Gap")
    resolve.add_argument("gap_id")
    resolve.add_argument("--status", required=True)
    resolve.add_argument("--resolution", required=True)
    resolve.add_argument("--evidence-refs", default="")
    resolve.add_argument("--request-id", default="")
    resolve.add_argument("--dry-run", action="store_true")
    batch = commands.add_parser("batch", help="apply a JSON batch transaction")
    batch.add_argument("json_file", type=Path)
    batch.add_argument("--request-id", default="", help="optional retry-safe batch key")
    batch.add_argument("--dry-run", action="store_true")
    show = commands.add_parser("show", help="show one record")
    show.add_argument("record_id")
    listing = commands.add_parser("list", help="list structured records")
    listing.add_argument("--type", dest="record_type")
    listing.add_argument("--status")
    search = commands.add_parser("search", help="search structured fields and detail text")
    search.add_argument("keyword")
    related = commands.add_parser("related", help="show structured records linked to an ID")
    related.add_argument("record_id")
    recent = commands.add_parser("recent", help="show recent chronological events")
    recent.add_argument("--limit", type=int, default=10)
    commands.add_parser("status", help="summarize explicitly recorded work and validation states")
    export = commands.add_parser("export", help="export compatible CSV tables")
    export.add_argument("--output-dir", type=Path, required=True)
    export.add_argument("--legacy-schema", action="store_true", help="omit the additive task lifecycle column")
    commands.add_parser("validate", help="run the full read-only research record validator")
    return result


def main() -> None:
    args = parser().parse_args()
    root = args.root.resolve()
    try:
        if args.command == "start":
            op = {"op": "start", "objective": args.objective, "owner": args.owner,
                  "branch": args.branch, "evidence_refs": args.evidence_refs,
                  "narrative": args.narrative, "request_id": args.request_id}
            _print_result(submit([op], root, args.dry_run), args.json)
        elif args.command == "finish":
            op = {"op": "finish", "task_id": args.task_id, "outcome": args.outcome,
                  "lifecycle_status": args.status, "validation_ids": args.validation_ids,
                  "end_commit": args.end_commit, "request_id": args.request_id}
            _print_result(submit([op], root, args.dry_run), args.json)
        elif args.command == "add":
            _print_result(submit([{"op": args.record_type, **args.data, "request_id": args.request_id}], root, args.dry_run), args.json)
        elif args.command == "resolve":
            op = {"op": "resolve_gap", "gap_id": args.gap_id, "status": args.status,
                  "resolution": args.resolution, "evidence_refs": args.evidence_refs,
                  "request_id": args.request_id}
            _print_result(submit([op], root, args.dry_run), args.json)
        elif args.command == "batch":
            operations = _read_batch(args.json_file)
            if args.request_id:
                operations[0]["request_id"] = args.request_id
            _print_result(submit(operations, root, args.dry_run), args.json)
        elif args.command == "show":
            value = _show(args.record_id, root)
            if args.json:
                print(json.dumps(value, ensure_ascii=False, indent=2))
            else:
                print(f"[{value['type']}] {value['id']}\n{_record_text(value['type'], value['fields'])}\n{value['detail']}")
        elif args.command == "list":
            value = _list_records(root, args.record_type, args.status)
            if args.json:
                print(json.dumps(value, ensure_ascii=False, indent=2))
            else:
                for item in value:
                    print(f"{item['id']}\t{item['status']}\t{item['summary']}")
                if not value:
                    print("No matching structured records.")
        elif args.command == "search":
            value = _search(root, args.keyword)
            if args.json:
                print(json.dumps(value, ensure_ascii=False, indent=2))
            else:
                for item in value:
                    print(f"{item['id']} [{item['type']}]: {item['match']}")
                if not value:
                    print("No matching records.")
        elif args.command == "related":
            value = _related(args.record_id, root)
            if args.json:
                print(json.dumps(value, ensure_ascii=False, indent=2))
            else:
                print(f"Records linked to {args.record_id}:")
                for item in value:
                    print(f"  {item['id']} [{item['type']}]: {item['summary']}")
                if not value:
                    print("  (none found in structured tables)")
        elif args.command == "recent":
            if args.limit < 1:
                raise RecordError("recent --limit must be positive")
            rows = sorted(read_tables(root)["events.csv"], key=lambda row: (_event_time(row["timestamp"]), row["event_id"]))[-args.limit:]
            rows.reverse()
            print(json.dumps(rows, ensure_ascii=False, indent=2) if args.json else "\n".join(
                f"{row['event_id']}\t{row['timestamp']}\t{row['event_type']}\t{row['summary']}" for row in rows))
        elif args.command == "status":
            value = _status(root)
            if args.json:
                print(json.dumps(value, ensure_ascii=False, indent=2))
            else:
                print(f"Active tasks ({len(value['active_tasks'])}): " + ", ".join(value['active_tasks']))
                print(f"Implementation complete ({len(value['implementation_complete_tasks'])}): " + ", ".join(value['implementation_complete_tasks']))
                print(f"Pending maintainer review ({len(value['pending_maintainer_review'])}): " + ", ".join(value['pending_maintainer_review']))
                print(f"Deferred or blocked ({len(value['deferred_or_blocked'])}): " + ", ".join(value['deferred_or_blocked']))
                print(f"Completed within scope ({len(value['completed_scope_tasks'])})")
                print(f"Open knowledge gaps ({len(value['open_knowledge_gaps'])}): " + ", ".join(value['open_knowledge_gaps']))
                count = len(value["formalized_or_partially_verified_gaps"])
                ids = ", ".join(value["formalized_or_partially_verified_gaps"])
                print(f"Formalized/partially verified gaps ({count}): {ids}")
                print(f"Validation limitation rows: {value['validation_limitations']['count']} (historical and current results; not an implementation status)")
                print(f"Legacy task status unknown: {value['legacy_tasks_unknown_status']} (not inferred)")
        elif args.command == "export":
            _export(args.output_dir.resolve(), root, args.legacy_schema)
        elif args.command == "validate":
            _, errors, skipped = validate(root)
            for item in errors:
                print(f"ERROR: {item}", file=sys.stderr)
            for item in skipped:
                print(f"SKIPPED: {item}", file=sys.stderr)
            if errors:
                raise RecordError(f"validation found {len(errors)} error(s)")
            print("Research record validation passed.")
    except (RecordError, OSError, csv.Error) as exc:
        raise SystemExit(f"manage_records: {exc}") from exc


if __name__ == "__main__":
    main()
