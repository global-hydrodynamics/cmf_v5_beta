"""File-backed research record operations, queries and safe CSV updates.

Existing CSV tables remain the canonical structured data and analysis exports.
The manager creates linked rows and detail Markdown together; it does not infer
scientific meaning or reconstruct missing historical information.
"""
from __future__ import annotations

import csv
import fcntl
import hashlib
import io
import json
import os
import re
import subprocess
import tempfile
from datetime import date, datetime, timezone
from pathlib import Path
from typing import Any

from research.record_schema import ID_COLUMNS, SCHEMAS, TASK_LIFECYCLE
from research.validate_records import validate_records

ROOT = Path(__file__).resolve().parent
DETAIL_DIRS = {
    "discussion": "records/discussions",
    "gap": "records/knowledge_gaps",
    "intervention": "records/human_interventions",
    "validation": "records/validation_runs",
    "decision": "records/decisions",
}


class RecordError(ValueError):
    """An invalid or conflicting record operation."""


def _now() -> str:
    return datetime.now().astimezone().isoformat(timespec="seconds")


def _git(root: Path, *args: str) -> str:
    try:
        result = subprocess.run(["git", "-C", str(root.parent), *args], text=True,
                                capture_output=True, check=True)
    except (OSError, subprocess.CalledProcessError):
        return ""
    return result.stdout.strip()


def _working_tree(root: Path) -> str:
    if not _git(root, "rev-parse", "--is-inside-work-tree"):
        return ""
    return "dirty" if _git(root, "status", "--porcelain") else "clean"


def read_tables(root: Path = ROOT) -> dict[str, list[dict[str, str]]]:
    tables = {}
    for name, columns in SCHEMAS.items():
        path = root / name
        if not path.is_file():
            raise RecordError(f"missing canonical table: {path}")
        with path.open(newline="", encoding="utf-8-sig") as stream:
            reader = csv.DictReader(stream)
            if reader.fieldnames != columns:
                raise RecordError(f"{name}: schema mismatch; run the documented migration first")
            tables[name] = [{column: row.get(column, "") or "" for column in columns}
                            for row in reader]
    return tables


def _serialize_table(name: str, rows: list[dict[str, str]]) -> bytes:
    output = io.StringIO(newline="")
    writer = csv.DictWriter(output, fieldnames=SCHEMAS[name], lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)
    return output.getvalue().encode("utf-8")


def _allocate(tables: dict[str, list[dict[str, str]]], root: Path,
              reserved: dict[str, set[str]], prefix: str) -> str:
    candidates: list[str] = []
    for name, (column, table_prefix) in ID_COLUMNS.items():
        if table_prefix == prefix:
            candidates.extend(row[column] for row in tables[name])
    directory = {
        "DT": "records",
        "DR": "records/discussions", "KG": "records/knowledge_gaps",
        "HI": "records/human_interventions", "VR": "records/validation_runs",
    }.get(prefix)
    if directory:
        candidates.extend(path.stem for path in (root / directory).glob(f"{prefix}-*.md"))
    if prefix == "ADR":
        for directory in (root / "decisions", root / "records/decisions"):
            for path in directory.glob("ADR-*.md"):
                match = re.search(r"^#\s+(ADR-\d{4})\b", path.read_text(encoding="utf-8"), re.M)
                if match:
                    candidates.append(match.group(1))
    numbers = [int(match.group(1)) for value in candidates
               if (match := re.fullmatch(rf"{prefix}-(\d{{4}})(?:-.+)?", value))]
    number = max(numbers, default=0) + 1
    while f"{prefix}-{number:04d}" in reserved.setdefault(prefix, set()):
        number += 1
    result = f"{prefix}-{number:04d}"
    reserved[prefix].add(result)
    return result


def _row(tables: dict[str, list[dict[str, str]]], table: str, column: str, value: str) -> dict[str, str]:
    for row in tables[table]:
        if row[column] == value:
            return row
    raise RecordError(f"unknown {column}: {value}")


def _require(data: dict[str, Any], *fields: str) -> None:
    missing = [field for field in fields if not str(data.get(field, "")).strip()]
    if missing:
        raise RecordError("required field(s): " + ", ".join(missing))


def _split(value: Any) -> str:
    if isinstance(value, list):
        return ";".join(str(item) for item in value)
    return str(value or "")


def _event(tables: dict[str, list[dict[str, str]]], root: Path, reserved: dict[str, set[str]],
           data: dict[str, Any], *, task_id: str = "", record_refs: str = "") -> str:
    _require(data, "summary")
    event_id = _allocate(tables, root, reserved, "EV")
    precision = data.get("timestamp_precision", "second")
    timestamp = data.get("timestamp") or _now()
    actor = data.get("actor") or os.environ.get("USER", "unknown")
    tables["events.csv"].append({
        "event_id": event_id, "timestamp": timestamp, "timestamp_precision": precision,
        "event_type": data.get("event_type", "implementation"), "actor": actor,
        "actor_type": data.get("actor_type", "agent"), "summary": str(data["summary"]),
        "outcome_status": data.get("outcome_status", "implemented"),
        "evidence_class": data.get("evidence_class", "contemporaneous"),
        "task_id": task_id or str(data.get("task_id", "")),
        "record_refs": _split(data.get("record_refs", record_refs)),
        "evidence_refs": _split(data.get("evidence_refs", "")),
        "privacy_status": data.get("privacy_status", "public_summary"),
    })
    return event_id


def _detail(path: Path, title: str, metadata: list[tuple[str, str]], narrative: str = "") -> bytes:
    lines = [f"# {title}", "", *[f"- **{key}:** {value}" for key, value in metadata], ""]
    if narrative:
        lines.extend([narrative.strip(), ""])
    return ("\n".join(lines)).encode("utf-8")


def apply_operation(tables: dict[str, list[dict[str, str]]], root: Path,
                    files: dict[Path, bytes], reserved: dict[str, set[str]],
                    op: dict[str, Any], symbols: dict[str, str]) -> dict[str, str]:
    kind = op.get("op")
    data = {key: _resolve(value, symbols) for key, value in op.items() if key not in {"op", "as"}}
    if kind == "start":
        _require(data, "objective")
        task_id = _allocate(tables, root, reserved, "DT")
        branch = data.get("branch") or _git(root, "branch", "--show-current")
        start_commit = data.get("start_commit") or _git(root, "rev-parse", "HEAD")
        event_id = _event(tables, root, reserved, {"summary": f"Started task {task_id}: {data['objective']}",
                       "event_type": "implementation_instruction", "outcome_status": "instructed",
                       "evidence_refs": data.get("evidence_refs", "")}, task_id=task_id, record_refs=task_id)
        values = {column: "" for column in SCHEMAS["development_tasks.csv"]}
        values.update({"task_id": task_id, "objective": str(data["objective"]), "branch": branch,
            "owner": data.get("owner", ""), "start_event_id": event_id, "start_commit": start_commit,
            "issue_url": data.get("issue_url", ""), "pr_url": data.get("pr_url", ""),
            "agent": data.get("agent", "Codex"), "model_version": data.get("model_version", ""),
            "outcome": "", "lifecycle_status": "active"})
        tables["development_tasks.csv"].append(values)
        if data.get("narrative"):
            path = root / "records" / f"{task_id}.md"
            files[path] = _detail(path, f"{task_id}: {data['objective']}",
                [("Start event", f"`{event_id}`"), ("Branch", branch or "unknown"),
                 ("Starting commit", start_commit or "unknown")], str(data["narrative"]))
        return {"task_id": task_id, "event_id": event_id}

    if kind == "finish":
        _require(data, "task_id", "outcome", "lifecycle_status")
        if data["lifecycle_status"] not in TASK_LIFECYCLE - {"active"}:
            raise RecordError(f"finish lifecycle_status must be one of {sorted(TASK_LIFECYCLE - {'active'})}")
        row = _row(tables, "development_tasks.csv", "task_id", data["task_id"])
        if row["end_event_id"]:
            raise RecordError(f"{data['task_id']} already has an end event")
        validation_refs = [item for item in _split(data.get("validation_ids", "")).split(";") if item]
        known_results = {item["validation_id"]: item["result"] for item in tables["validation_runs.csv"]}
        event_status = (
            "validated" if validation_refs and all(known_results.get(item) == "pass" for item in validation_refs)
            else "partial_pass" if validation_refs else "implemented"
        )
        refs = [data["task_id"], *validation_refs]
        event_id = _event(tables, root, reserved, {"summary": f"Finished task {data['task_id']}: {data['outcome']}",
                       "event_type": "research_milestone", "outcome_status": event_status},
                       task_id=data["task_id"], record_refs=";".join(x for x in refs if x))
        row.update({"outcome": str(data["outcome"]), "end_event_id": event_id,
                    "end_commit": data.get("end_commit", ""),
                    "validation_ids": _split(data.get("validation_ids", row["validation_ids"])),
                    "lifecycle_status": data["lifecycle_status"]})
        detail_path = root / "records" / f"{data['task_id']}.md"
        if detail_path in files or detail_path.is_file():
            content = (files[detail_path].decode("utf-8") if detail_path in files
                       else detail_path.read_text(encoding="utf-8"))
            content += (
                f"\n\n## Recorded completion ({event_id})\n\n"
                f"- Lifecycle status: `{data['lifecycle_status']}`\n"
                f"- Outcome: {data['outcome']}\n"
                f"- Validation IDs: {_split(data.get('validation_ids', '')) or 'none'}\n"
            )
            files[detail_path] = content.encode("utf-8")
        return {"task_id": data["task_id"], "event_id": event_id}

    if kind == "event":
        event_id = _event(tables, root, reserved, data)
        return {"event_id": event_id}

    if kind == "validation":
        _require(data, "command", "result", "expected", "observed")
        if data["result"] not in {"pass", "partial_pass", "inconclusive", "fail"}:
            raise RecordError("validation result must be pass, partial_pass, inconclusive, or fail")
        validation_id = _allocate(tables, root, reserved, "VR")
        task_id = data.get("task_id", "")
        event_id = _event(tables, root, reserved, {"summary": data.get("summary", f"Validation {validation_id}: {data['result']}"),
                       "event_type": "validation", "outcome_status": {
                           "pass": "pass", "partial_pass": "partial_pass", "inconclusive": "unresolved", "fail": "failed"
                       }[data["result"]],
                       "evidence_refs": data.get("evidence_refs", "")}, task_id=task_id, record_refs=validation_id)
        values = {column: "" for column in SCHEMAS["validation_runs.csv"]}
        for field in values:
            if field in data:
                values[field] = _split(data[field])
        values.update({"validation_id": validation_id, "event_id": event_id,
                       "task_id": task_id, "source_commit": data.get("source_commit") or _git(root, "rev-parse", "HEAD"),
                       "working_tree_state": data.get("working_tree_state") or _working_tree(root), "command": str(data["command"]),
                       "expected": str(data["expected"]), "observed": str(data["observed"]), "result": data["result"]})
        tables["validation_runs.csv"].append(values)
        narrative = data.get("narrative", "")
        if narrative:
            path = root / DETAIL_DIRS["validation"] / f"{validation_id}.md"
            files[path] = _detail(path, f"{validation_id}: {data.get('title', 'Validation detail')}",
                [("Event ID", f"`{event_id}`"), ("Task ID", f"`{task_id}`" if task_id else "not linked"),
                 ("Result", data["result"])], narrative)
        return {"validation_id": validation_id, "event_id": event_id}

    if kind == "gap":
        _require(data, "category", "evidence_basis", "status", "narrative")
        allowed = {"open", "formalized", "verified", "partially verified", "closed", "closed_out_of_scope", "closed_no_action"}
        if data["status"] not in allowed:
            raise RecordError(f"unsupported knowledge-gap status: {data['status']}")
        gap_id = _allocate(tables, root, reserved, "KG")
        event_id = _event(tables, root, reserved, {"summary": data.get("summary", f"Recorded knowledge gap {gap_id}"),
                       "event_type": "knowledge_gap", "outcome_status": "open",
                       "evidence_refs": data.get("evidence_refs", "")}, record_refs=gap_id)
        path_rel = f"research/{DETAIL_DIRS['gap']}/{gap_id}.md"
        row = {column: "" for column in SCHEMAS["knowledge_gaps.csv"]}
        row.update({"gap_id": gap_id, "event_id": event_id, "category": data["category"],
                    "evidence_basis": data["evidence_basis"], "status": data["status"], "record_path": path_rel,
                    "formalized_in": _split(data.get("formalized_in", "")),
                    "verification_ref": _split(data.get("verification_ref", ""))})
        tables["knowledge_gaps.csv"].append(row)
        path = root / DETAIL_DIRS["gap"] / f"{gap_id}.md"
        files[path] = _detail(path, f"{gap_id}: {data.get('title', data['category'])}",
            [("Linked event ID(s)", f"`{event_id}`"), ("Category", data["category"]),
             ("Evidence basis", data["evidence_basis"]), ("Status", data["status"])], data["narrative"])
        return {"gap_id": gap_id, "event_id": event_id}

    if kind == "resolve_gap":
        _require(data, "gap_id", "status", "resolution")
        if data["status"] not in {"closed", "closed_out_of_scope", "closed_no_action", "verified", "partially verified"}:
            raise RecordError("resolution status must be a closed or verified state")
        row = _row(tables, "knowledge_gaps.csv", "gap_id", data["gap_id"])
        previous = row["status"]
        event_id = _event(tables, root, reserved, {"summary": data.get("summary", f"Resolved {data['gap_id']}: {data['status']}"),
                       "event_type": "knowledge_discovery", "outcome_status": "validated" if data["status"] in {"closed", "verified"} else "observed",
                       "evidence_refs": data.get("evidence_refs", "")}, record_refs=data["gap_id"])
        row["status"] = data["status"]
        row["event_id"] = _append_ref(row["event_id"], event_id)
        path = root / DETAIL_DIRS["gap"] / f"{data['gap_id']}.md"
        if not path.is_file():
            raise RecordError(f"missing detail record {path}")
        content = path.read_text(encoding="utf-8")
        content += (
            f"\n\n## Manager resolution trace ({event_id})\n\n"
            f"- Previous status: {previous}\n- New status: {data['status']}\n\n"
            f"{data['resolution'].strip()}\n"
        )
        files[path] = content.encode("utf-8")
        return {"gap_id": data["gap_id"], "event_id": event_id}

    if kind in {"discussion", "intervention", "decision"}:
        fields = {"discussion": ("source_type", "source_reference", "review_status", "source_access"),
                  "intervention": ("category", "trigger", "impact"),
                  "decision": ("title", "status", "rationale")}[kind]
        _require(data, *fields)
        prefix = {"discussion": "DR", "intervention": "HI", "decision": "ADR"}[kind]
        record_id = _allocate(tables, root, reserved, prefix)
        task_id = data.get("task_id", "")
        default_event_type = {
            "discussion": "discussion", "intervention": "human_intervention", "decision": "maintainer_decision"
        }[kind]
        event_id = _event(tables, root, reserved, {
                       "summary": data.get("summary", f"Added {kind} {record_id}"),
                       "event_type": data.get("event_type", default_event_type),
                       "outcome_status": data.get("outcome_status", "observed"),
                       "evidence_refs": data.get("evidence_refs", "")},
                       task_id=task_id, record_refs=record_id)
        title = data.get("title", f"{kind.title()} record")
        rel_dir = DETAIL_DIRS[kind]
        detail_name = f"{record_id}.md" if kind != "decision" else f"{record_id}-{_slug(title)}.md"
        path = root / rel_dir / detail_name
        if kind == "discussion":
            row = {"discussion_id": record_id, "event_id": event_id, "source_type": data["source_type"],
                   "source_reference": data["source_reference"], "summary_path": str(path.relative_to(root.parent)),
                   "review_status": data["review_status"], "source_access": data["source_access"]}
            tables["discussions.csv"].append(row)
        elif kind == "intervention":
            row = {"intervention_id": record_id, "event_id": event_id, "task_id": task_id,
                   "category": data["category"], "trigger": data["trigger"], "impact": data["impact"],
                   "record_path": str(path.relative_to(root.parent)), "review_status": data.get("review_status", "pending")}
            tables["human_interventions.csv"].append(row)
        else:
            path = root / rel_dir / detail_name
        metadata = [("Event ID", f"`{event_id}`"), ("Task ID", f"`{task_id}`" if task_id else "not linked")]
        metadata.extend((field.replace("_", " ").title(), str(data[field])) for field in fields)
        narrative = data.get("narrative", data.get("rationale", ""))
        files[path] = _detail(path, f"{record_id}: {title}", metadata, narrative)
        return {"record_id": record_id, "event_id": event_id}

    raise RecordError(f"unknown operation: {kind!r}")


def _slug(value: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", value.lower()).strip("-") or "record"


def _append_ref(old: str, new: str) -> str:
    refs = [part for part in old.split(";") if part]
    if new not in refs:
        refs.append(new)
    return ";".join(refs)


def _resolve(value: Any, symbols: dict[str, str]) -> Any:
    if isinstance(value, str) and value.startswith("$"):
        key = value[1:]
        if key not in symbols:
            raise RecordError(f"unknown batch reference ${key}")
        return symbols[key]
    if isinstance(value, list):
        return [_resolve(item, symbols) for item in value]
    if isinstance(value, dict):
        return {key: _resolve(item, symbols) for key, item in value.items()}
    return value


def _snapshot(paths: list[Path]) -> dict[Path, str | None]:
    return {path: hashlib.sha256(path.read_bytes()).hexdigest() if path.exists() else None for path in paths}


def submit(operations: list[dict[str, Any]], root: Path = ROOT, dry_run: bool = False) -> dict[str, Any]:
    """Validate, stage, and transactionally apply a group of record operations."""
    if not operations:
        raise RecordError("batch must contain at least one operation")
    lock_path = root / ".record_manager.lock"
    lock_path.parent.mkdir(parents=True, exist_ok=True)
    with lock_path.open("a+") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        tables = read_tables(root)
        original_tables = {name: [row.copy() for row in rows] for name, rows in tables.items()}
        requests_path = root / ".manager_requests.jsonl"
        original_paths = [root / name for name in SCHEMAS]
        guarded_paths = original_paths + list((root / "records").rglob("*.md"))
        guarded_paths += list((root / "decisions").glob("ADR-*.md")) + [requests_path]
        request_id = next((str(op.get("request_id", "")) for op in operations if op.get("request_id")), "")
        request_hash = hashlib.sha256(json.dumps(operations, sort_keys=True, ensure_ascii=False).encode("utf-8")).hexdigest()
        requests = []
        if requests_path.exists():
            try:
                requests = [json.loads(line) for line in requests_path.read_text(encoding="utf-8").splitlines() if line]
            except json.JSONDecodeError as exc:
                raise RecordError(f"idempotency ledger is invalid: {exc}") from exc
            seen_keys: set[str] = set()
            for item in requests:
                if (not isinstance(item, dict) or not re.fullmatch(r"[A-Za-z0-9._:-]{1,128}", str(item.get("request_id", "")))
                        or not re.fullmatch(r"[0-9a-f]{64}", str(item.get("request_hash", "")))
                        or not isinstance(item.get("results"), list) or item["request_id"] in seen_keys):
                    raise RecordError("idempotency ledger contains an invalid or duplicate entry")
                seen_keys.add(item["request_id"])
        if request_id:
            if not re.fullmatch(r"[A-Za-z0-9._:-]{1,128}", request_id):
                raise RecordError("request_id may contain letters, numbers, dot, underscore, colon, or hyphen (max 128)")
            previous = next((item for item in requests if item["request_id"] == request_id), None)
            if previous:
                if previous.get("request_hash") != request_hash:
                    raise RecordError(f"request_id {request_id!r} was already used with different content")
                return {"dry_run": False, "duplicate_request": True, "results": previous["results"],
                        "changed_files": []}
        snapshots = _snapshot(guarded_paths)
        # Refuse to build on an already inconsistent archive.
        _, errors, _ = validate_records(root)
        if errors:
            raise RecordError("existing research archive has validation errors; repair/review them first: " + errors[0])
        files: dict[Path, bytes] = {}
        reserved: dict[str, set[str]] = {}
        symbols: dict[str, str] = {}
        results = []
        for op in operations:
            result = apply_operation(tables, root, files, reserved, op, symbols)
            results.append(result)
            if op.get("as"):
                symbols[str(op["as"])] = next(iter(result.values()))
        for name in SCHEMAS:
            if tables[name] != original_tables[name]:
                files[root / name] = _serialize_table(name, tables[name])
        if request_id and not dry_run:
            requests.append({"request_id": request_id, "request_hash": request_hash, "results": results})
            files[requests_path] = ("".join(json.dumps(item, sort_keys=True) + "\n" for item in requests)).encode("utf-8")
        if dry_run:
            return {"dry_run": True, "results": results,
                    "changed_files": sorted(str(path.relative_to(root.parent)) for path in files)}
        if _snapshot(guarded_paths) != snapshots:
            raise RecordError("research tables or detail files changed while preparing update; reload and retry")
        unexpected = [path for path in files if path not in snapshots and path.exists()]
        if unexpected:
            raise RecordError("new record path appeared during update; refusing overwrite: " + str(unexpected[0]))
        return _commit_files(files, root, results)


def _commit_files(files: dict[Path, bytes], root: Path, results: list[dict[str, str]]) -> dict[str, Any]:
    before = {path: path.read_bytes() if path.exists() else None for path in files}
    replaced: list[Path] = []
    try:
        for path, content in files.items():
            path.parent.mkdir(parents=True, exist_ok=True)
            fd, temp_name = tempfile.mkstemp(prefix=f".{path.name}.", dir=path.parent)
            try:
                with os.fdopen(fd, "wb") as stream:
                    stream.write(content)
                    stream.flush()
                    os.fsync(stream.fileno())
                os.replace(temp_name, path)
            finally:
                if os.path.exists(temp_name):
                    os.unlink(temp_name)
            replaced.append(path)
        _, errors, _ = validate_records(root)
        if errors:
            raise RecordError("updated archive failed validation: " + errors[0])
    except Exception:
        for path in reversed(replaced):
            old = before[path]
            if old is None:
                path.unlink(missing_ok=True)
            else:
                fd, temp_name = tempfile.mkstemp(prefix=f".{path.name}.rollback.", dir=path.parent)
                with os.fdopen(fd, "wb") as stream:
                    stream.write(old)
                    stream.flush()
                    os.fsync(stream.fileno())
                os.replace(temp_name, path)
        raise
    return {"dry_run": False, "results": results,
            "changed_files": sorted(str(path.relative_to(root.parent)) for path in files)}


def find_record(record_id: str, tables: dict[str, list[dict[str, str]]], root: Path = ROOT) -> tuple[str, dict[str, str] | Path] | None:
    for name, (column, prefix) in ID_COLUMNS.items():
        for row in tables[name]:
            if row[column] == record_id:
                return name.removesuffix(".csv"), row
    task_detail = root / "records" / f"{record_id}.md"
    if task_detail.is_file():
        return "task_detail", task_detail
    for directory in DETAIL_DIRS:
        for path in (root / directory).glob(f"{record_id}*.md"):
            return directory, path
    for directory in (root / "decisions", root / "records/decisions"):
        for path in directory.glob(f"{record_id}*.md"):
            return "decision", path
    return None


def records_for(root: Path = ROOT) -> list[tuple[str, dict[str, str] | Path]]:
    tables = read_tables(root)
    records: list[tuple[str, dict[str, str] | Path]] = []
    for filename, rows in tables.items():
        for row in rows:
            id_column = ID_COLUMNS[filename][0]
            records.append((filename.removesuffix(".csv"), row))
    for kind, directory in DETAIL_DIRS.items():
        records.extend((kind, path) for path in (root / directory).glob("*.md"))
    records.extend(("task_detail", path) for path in (root / "records").glob("DT-*.md"))
    records.extend(("decision", path) for path in (root / "decisions").glob("ADR-*.md"))
    records.extend(("decision", path) for path in (root / "records/decisions").glob("ADR-*.md"))
    return records


def validate(root: Path = ROOT) -> tuple[dict[str, list[dict[str, str]]], list[str], list[str]]:
    return validate_records(root)
