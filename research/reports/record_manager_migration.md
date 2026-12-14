# Research Record Manager preservation and efficiency report

## Scope and baseline

- Baseline revision: `d2c436fc1fd315f666fc735360fa95fa08a94490` (`feature/package-builder`).
- Canonical source tables were retained at their existing paths; no archive-wide conversion, Markdown rewrite, or file relocation was selected.
- The only historical schema extension is a trailing `lifecycle_status` column in `development_tasks.csv`; all 295 existing values are empty because status cannot be inferred safely from old outcome prose.
- `legacy_validation_refs.csv` remains an inference-only ledger; no missing validation report was reconstructed.

## Automated before/after comparison

Command: `python3 research/check_record_preservation.py --revision d2c436fc1fd315f666fc735360fa95fa08a94490`

| Dataset | Baseline records compared | Result |
| --- | ---: | --- |
| events.csv | 1,094 | All prior IDs and field values preserved |
| development_tasks.csv | 295 | All original columns and values preserved; added lifecycle field blank |
| discussions.csv | 68 | All prior IDs and field values preserved |
| knowledge_gaps.csv | 44 | All prior IDs and field values preserved |
| human_interventions.csv | 20 | All prior IDs and field values preserved |
| validation_runs.csv | 262 | All prior IDs and field values preserved |
| legacy_validation_refs.csv | 12 | All inference-only entries preserved |
| Research record Markdown and ADR narratives | 552 files | Byte-identical to baseline |

The comparator also confirms that old column names and order remain a prefix of each current CSV schema, then invokes `manage_records.py export --legacy-schema` and compares each exported baseline row by ID and parsed field values. New task status fields are explicit-only; the archival information is not silently normalized.

## Compatibility and efficiency observations

Repository search found the validator and its focused tests as direct code consumers of the research CSV schemas; no separate Python, R, Shell, or notebook consumer was found. The current tables remain in place, with shared schemas imported by both Manager and validator. CSV export is deterministic and uses the compatible current table schemas. The legacy validation ID suggestion command remains available but is no longer needed for ordinary recording.

An isolated end-to-end fixture recorded a task, linked validation, and completion in one batch invocation. It completed in 0.1039 seconds in the measured local run and touched three canonical tables (`events.csv`, `development_tasks.csv`, `validation_runs.csv`) plus the idempotency ledger. The equivalent documented manual path required a separate ID-preview command, direct edits across those tables, manual reference synchronization, and full validation. This comparison measures observed command/file operations only; it does not establish historical agent time, token, or cost savings. Narrative files are generated only when requested or when the record type requires one.

## Residual limitations

- IDs are local to a synchronized Git history; separate worktrees or machines do not reserve numbers globally. Git reconciliation remains required.
- A retained lock serializes local Manager processes only. Manual edits are protected by hash checks during a transaction, but there is no distributed transaction protocol.
- Historical task lifecycle remains unknown for all 295 rows. Twelve historical VR references remain acknowledged inference-only; their source reports are still unavailable.
- Current `status` reports 71 historical validation rows with `partial_pass`, `inconclusive`, or `fail`; this is a result inventory, not a claim that 71 current tasks are blocked.
- No model build, hydrological simulation, or scientific validation was part of this record-management task.
