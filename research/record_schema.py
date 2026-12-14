"""Shared structured schemas for the local research record tables."""

SCHEMAS = {
    "events.csv": [
        "event_id", "timestamp", "timestamp_precision", "event_type", "actor", "actor_type",
        "summary", "outcome_status", "evidence_class", "task_id", "record_refs", "evidence_refs",
        "privacy_status",
    ],
    "development_tasks.csv": [
        "task_id", "objective", "branch", "owner", "start_event_id", "start_commit", "issue_url",
        "pr_url", "agent", "model_version", "outcome", "end_event_id", "end_commit",
        "validation_ids", "elapsed_seconds", "elapsed_basis", "human_effort_minutes", "effort_basis",
        "tokens", "token_basis", "cost_usd", "cost_basis", "lifecycle_status",
    ],
    "discussions.csv": ["discussion_id", "event_id", "source_type", "source_reference", "summary_path", "review_status", "source_access"],
    "knowledge_gaps.csv": ["gap_id", "event_id", "category", "evidence_basis", "status", "record_path", "formalized_in", "verification_ref"],
    "human_interventions.csv": ["intervention_id", "event_id", "task_id", "category", "trigger", "impact", "record_path", "review_status"],
    "validation_runs.csv": [
        "validation_id", "event_id", "task_id", "source_commit", "working_tree_state", "command",
        "environment_ref", "dataset_ref", "expected", "observed", "result", "comparison_method",
        "absolute_error", "relative_error", "tolerance", "scientific_interpretation", "evidence_refs",
    ],
    "legacy_validation_refs.csv": [
        "legacy_validation_id", "event_id", "task_id", "likely_scope", "likely_outcome",
        "candidate_validation_id", "confidence", "evidence_basis", "record_status",
    ],
}

ID_COLUMNS = {
    "events.csv": ("event_id", "EV"),
    "development_tasks.csv": ("task_id", "DT"),
    "discussions.csv": ("discussion_id", "DR"),
    "knowledge_gaps.csv": ("gap_id", "KG"),
    "human_interventions.csv": ("intervention_id", "HI"),
    "validation_runs.csv": ("validation_id", "VR"),
    "legacy_validation_refs.csv": ("legacy_validation_id", "VR"),
}

TABLE_PREFIX = {
    "event": ("events.csv", "event_id", "EV"),
    "task": ("development_tasks.csv", "task_id", "DT"),
    "discussion": ("discussions.csv", "discussion_id", "DR"),
    "gap": ("knowledge_gaps.csv", "gap_id", "KG"),
    "intervention": ("human_interventions.csv", "intervention_id", "HI"),
    "validation": ("validation_runs.csv", "validation_id", "VR"),
}

TASK_LIFECYCLE = {
    "active", "implementation_complete", "pending_maintainer_review",
    "completed_scope", "deferred", "blocked",
}
