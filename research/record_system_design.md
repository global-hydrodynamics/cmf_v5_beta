# Research Record Manager design

## Purpose and selected architecture

The Manager reduces mechanical record-entry and retrieval work while leaving scientific interpretation, historical reconstruction, and maintainer decisions with people and AI agents. The existing per-type CSV tables remain the canonical structured records and analysis-compatible exports. Existing Markdown detail files remain the narrative source for discussions, gaps, interventions, decisions, substantial task context, and optional validation context. The Manager creates and links both representations together; it does not introduce a second structured archive or relocate existing record narratives.

This choice follows the current framework's explicit table contracts, stable IDs, direct human readability, and use of the CSV tables as analysis products. The survey found no independent Python/R/Shell analysis consumer beyond the validator/tests, but the tables are public repository interfaces and are kept at their existing paths. `lifecycle_status` is appended to the task table for explicit new-task lifecycle tracking; historic rows are blank because their prose cannot be reliably normalized.

## Canonical records, fields, and identity

| Record | Canonical structured source | Stable ID | Detail |
| --- | --- | --- | --- |
| Events | `events.csv` | EV | concise row |
| Development tasks | `development_tasks.csv` | DT | concise row plus optional task narrative |
| Validation runs | `validation_runs.csv` | VR | concise row; optional detail file |
| Knowledge gaps | `knowledge_gaps.csv` | KG | indexed row plus required Markdown |
| Discussions | `discussions.csv` | DR | indexed row plus reviewed Markdown summary |
| Human interventions | `human_interventions.csv` | HI | indexed row plus Markdown |
| Decisions | decision Markdown | ADR | `decisions/` or `records/decisions/`, shared ID sequence |
| Missing historical validations | `legacy_validation_refs.csv` | VR | inference-only ledger row; never a recovered validation |

Field names/order and controlled values are centralized in `record_schema.py` and checked by the existing `validate_records.py`. Cross-references use stable IDs; multi-value fields retain semicolon-separated semantics. Existing IDs and historical fields are immutable through routine add/update commands. The manager allocates one above the greatest existing ID, considers detail-only records and the legacy VR ledger, and does not reserve IDs across separate worktrees.

Events retain occurrence timestamp and precision separately from manager invocation time. Historical events require the caller to supply their timestamp and evidence class. Current time, Git branch, and current commit may be filled only when available and semantically appropriate. The final commit hash is not guessed or self-referenced.

## Lifecycle and evidence semantics

New task `lifecycle_status` values are `active`, `implementation_complete`, `pending_maintainer_review`, `completed_scope`, `deferred`, and `blocked`. A blank historic value means unknown/not normalized. `finish` records the supplied outcome and status; it does not infer completion from a validation or prose. Knowledge-gap status uses the existing controlled vocabulary and resolution requires a supplied evidence-linked explanation. Validation result remains separate from task lifecycle. The Manager never generates scientific findings, decisions, or missing evidence.

Narratives are optional for routine work and required for knowledge gaps and reviewed discussion summaries. Reuse existing Markdown templates when a long explanation is warranted; the Manager supplies stable headings and mechanical metadata. Keep exact public/restricted/unavailable evidence classifications and never submit raw private transcripts or credentials.

## CLI contracts

Primary entry point: `python3 research/manage_records.py`.

- `start` creates DT + instruction EV and fills observed branch/start commit when available.
- `finish` creates a completion EV and updates the task; optional linked VR IDs are checked.
- `add event|validation|gap|discussion|intervention|decision --data JSON` adds reviewed facts and links an EV.
- `resolve KG-####` appends a resolution event and trace without deleting the discovery narrative.
- `batch FILE.json` accepts a list of operations, `as` symbolic names, and `$name` references; `--dry-run` previews allocated IDs and files.
- Optional `request_id` makes an identical retry return its original assigned IDs using `.manager_requests.jsonl`; reuse of the key for different content is rejected.
- `show`, `list`, `search`, `related`, `recent`, and `status` provide concise read-only retrieval; `--json` emits structured output.
- `export --output-dir DIR` writes deterministic copies of canonical tables; `--legacy-schema` omits the additive lifecycle field for existing strict-schema consumers.
- `validate` delegates to the existing read-only validator.

Batch operations validate the current archive first, stage all rows/details, check relationships and unchanged source hashes, then atomically replace only owned files. A validation failure restores prior bytes; invalid plans do not write. `.record_manager.lock` serializes local manager calls. This is local filesystem coordination only; independent worktrees/machines still reconcile IDs through Git. Manual edits made concurrently are detected when their source tables or record Markdown are in the guarded set. Never use the Manager to overwrite unrelated files.

## Export, validation, and preservation

CSV export order and schema come from `record_schema.py`; UTF-8, CSV quoting, stable IDs, original column meanings, and blank values are preserved. The new lifecycle field is the only current schema extension. `validate_records.py` remains the authoritative comprehensive structural/reference/Markdown-link check and imports shared schemas. Each completed manager batch validates once after application, with a preflight validation to avoid building on an already-invalid archive.

No wholesale migration was selected. `migrate_record_manager.py` adds one empty status column to historical tasks only, refusing unexpected source headers/row widths. `check_record_preservation.py` compares pre-change rows by ID and every original field, and byte-compares existing Markdown narratives against a Git revision. This keeps original record paths and IDs intact and makes the small schema addition auditable.

## Maintenance and efficiency evidence

The Manager is standard-library-only and local. Current validation and preservation commands are explicit maintenance operations; ordinary add/batch calls perform structural preflight and postflight. `research/README.md` provides agent examples. The migration report records observed file/command counts only; no historical agent wall time, token, or cost savings are claimed. Future tasks may optionally note manager invocations and direct files touched when that overhead is relevant, without adding a required metric.
