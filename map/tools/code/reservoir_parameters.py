"""Assemble the header-first reservoir parameter table for future Phase 4.

Inputs: river allocations, keyed discharge estimates, and keyed storage estimates.
Outputs: model-parameter candidate CSV and a separate selection/exclusion report.
Calculation: retain the v4 Qf and 37% storage fallback rules, then select one
reservoir per map cell by total capacity, flood storage, and input drainage area.
Remaining ties are reported as ambiguous. The current count-prefixed Fortran
reader cannot yet read the header-first output; Phase 4 adds that interface.
"""

from __future__ import annotations

import argparse
import csv
from collections import defaultdict
from pathlib import Path

import numpy as np

from reservoir_common import csv_number, read_allocations, write_csv_atomic


PARAMETER_FIELDS = (
    "GRAND_ID", "DamName", "DamLat_deg", "DamLon_deg", "UpArea_km2",
    "DamIX", "DamIY", "FloodStorage_mcm", "ConservationStorage_mcm",
    "TotalStorage_mcm", "Qn_m3s", "Qf_m3s", "ConstructionYear",
)
SELECTION_FIELDS = (
    "GRAND_ID", "DamName", "DamIX", "DamIY", "Status", "Reason",
    "TotalStorage_mcm", "FloodStorage_mcm", "AreaInput_km2",
)


def _read_by_id(path: Path) -> dict[int, dict[str, str]]:
    with path.open(newline="", encoding="utf-8-sig") as stream:
        reader = csv.DictReader(stream)
        if not reader.fieldnames or "GRAND_ID" not in reader.fieldnames:
            raise ValueError(f"{path}: requires a GRAND_ID column")
        output = {}
        for line_number, row in enumerate(reader, start=2):
            grand_id = int(row["GRAND_ID"])
            if grand_id in output:
                raise ValueError(f"{path}:{line_number}: duplicate GRanD ID {grand_id}")
            output[grand_id] = row
    return output


def assemble_parameters(allocation_path: Path, flow_path: Path, storage_path: Path,
                         minimum_upstream_area_km2: float):
    """Join keyed estimates, apply eligibility rules, and screen same-cell dams."""
    allocations = read_allocations(allocation_path)
    flows = _read_by_id(flow_path)
    storage = _read_by_id(storage_path)
    eligible = []
    decisions = []
    for item in allocations:
        reason = ""
        flow = flows.get(item.grand_id)
        store = storage.get(item.grand_id)
        if item.upstream_area_km2 < minimum_upstream_area_km2:
            reason = "below_minimum_upstream_area"
        elif flow is None or store is None:
            reason = "missing_estimate_record"
        elif not flow.get("Qn_m3s") or not flow.get("Q100_m3s"):
            reason = flow.get("Reason") or "missing_discharge_estimate"
        if reason:
            decisions.append(_decision(item, "excluded", reason, store))
            continue

        qn = float(flow["Qn_m3s"])
        q100 = float(flow["Q100_m3s"])
        total_storage = float(store["TotalStorage_mcm"])
        flood_storage_text = store.get("FloodStorage_mcm", "")
        try:
            flood_storage = float(flood_storage_text)
        except (TypeError, ValueError):
            flood_storage = np.nan
        fallback_reason = store.get("FallbackReason", "")
        if not np.isfinite(flood_storage) or flood_storage < 0:
            flood_storage = total_storage * 0.37
            storage_method = "37_percent_total_capacity"
            fallback_reason = fallback_reason or "invalid_storage_estimate"
        else:
            storage_method = store.get("Method", "estimated")
        flood_storage = min(flood_storage, total_storage)
        conservation = total_storage - flood_storage

        qf = q100 * 0.3
        if qf < qn:
            # v4 PR #105 raised this fallback from 1.1*Qn to 2.0*Qn because
            # the smaller value could invert the effective storage-outflow curve.
            qf = q100 * 0.4 if q100 * 0.4 >= qn else qn * 2.0
        record = {
            "allocation": item,
            "Qn_m3s": qn,
            "Qf_m3s": qf,
            "TotalStorage_mcm": total_storage,
            "FloodStorage_mcm": flood_storage,
            "ConservationStorage_mcm": conservation,
        }
        eligible.append(record)
        decisions.append(_decision(item, "candidate", storage_method + (f";{fallback_reason}" if fallback_reason else ""), store))

    by_cell: dict[tuple[int, int], list[dict]] = defaultdict(list)
    for record in eligible:
        item = record["allocation"]
        by_cell[(item.ix, item.iy)].append(record)
    selected_ids = set()
    for cell_records in by_cell.values():
        if len(cell_records) == 1:
            item = cell_records[0]["allocation"]
            selected_ids.add(item.grand_id)
            _set_decision(decisions, item.grand_id, "selected", "unique_in_cell")
            continue
        max_total = max(r["TotalStorage_mcm"] for r in cell_records)
        tied = [r for r in cell_records if r["TotalStorage_mcm"] == max_total]
        criterion = "highest_total_storage"
        if len(tied) > 1:
            max_flood = max(r["FloodStorage_mcm"] for r in tied)
            total_tied = tied
            tied = [r for r in tied if r["FloodStorage_mcm"] == max_flood]
            for record in total_tied:
                if record not in tied:
                    _set_decision(decisions, record["allocation"].grand_id,
                                  "excluded", "lower_flood_storage")
            criterion = "highest_flood_storage"
        if len(tied) > 1:
            # area_Input is a practical proxy for downstream position within a
            # shared model cell; it does not establish tributary connectivity.
            if any(not np.isfinite(r["allocation"].input_area_km2) for r in tied):
                for record in tied:
                    item = record["allocation"]
                    _set_decision(decisions, item.grand_id, "ambiguous",
                                  "same_cell_tie_input_area_missing_or_invalid")
                for record in cell_records:
                    item = record["allocation"]
                    if record not in tied and _decision_status(decisions, item.grand_id) != "excluded":
                        _set_decision(decisions, item.grand_id, "excluded", "lower_selection_priority")
            else:
                max_input_area = max(r["allocation"].input_area_km2 for r in tied)
                area_tied = [r for r in tied if r["allocation"].input_area_km2 == max_input_area]
                for record in tied:
                    if record not in area_tied:
                        _set_decision(decisions, record["allocation"].grand_id,
                                      "excluded", "lower_input_upstream_area")
                tied = area_tied
                criterion = "largest_input_upstream_area"
        if len(tied) == 1:
            selected_ids.add(tied[0]["allocation"].grand_id)
            _set_decision(decisions, tied[0]["allocation"].grand_id,
                          "selected", criterion)
            for record in cell_records:
                if record is not tied[0]:
                    item = record["allocation"]
                    if _decision_status(decisions, item.grand_id) != "excluded":
                        if record["TotalStorage_mcm"] < max_total:
                            reason = "lower_total_storage"
                        elif record["FloodStorage_mcm"] < max_flood:
                            reason = "lower_flood_storage"
                        else:
                            reason = "lower_input_upstream_area"
                        _set_decision(decisions, item.grand_id, "excluded", reason)
        elif all(_decision_status(decisions, record["allocation"].grand_id) != "ambiguous"
                 for record in tied):
            for record in tied:
                item = record["allocation"]
                _set_decision(decisions, item.grand_id, "ambiguous",
                              "same_cell_total_flood_and_input_area_tie")
            for record in cell_records:
                if record not in tied:
                    item = record["allocation"]
                    if _decision_status(decisions, item.grand_id) != "excluded":
                        _set_decision(decisions, item.grand_id, "excluded", "lower_selection_priority")

    parameter_rows = []
    for record in eligible:
        item = record["allocation"]
        if item.grand_id not in selected_ids:
            continue
        parameter_rows.append({
            "GRAND_ID": item.grand_id,
            "DamName": item.name,
            "DamLat_deg": csv_number(item.latitude),
            "DamLon_deg": csv_number(item.longitude),
            "UpArea_km2": csv_number(item.upstream_area_km2),
            "DamIX": item.ix,
            "DamIY": item.iy,
            "FloodStorage_mcm": csv_number(record["FloodStorage_mcm"]),
            "ConservationStorage_mcm": csv_number(record["ConservationStorage_mcm"]),
            "TotalStorage_mcm": csv_number(record["TotalStorage_mcm"]),
            "Qn_m3s": csv_number(record["Qn_m3s"]),
            "Qf_m3s": csv_number(record["Qf_m3s"]),
            "ConstructionYear": item.construction_year,
        })
    return parameter_rows, decisions


def _decision(item, status, reason, storage):
    return {
        "GRAND_ID": item.grand_id,
        "DamName": item.name,
        "DamIX": item.ix,
        "DamIY": item.iy,
        "Status": status,
        "Reason": reason,
        "TotalStorage_mcm": storage.get("TotalStorage_mcm", "") if storage else "",
        "FloodStorage_mcm": storage.get("FloodStorage_mcm", "") if storage else "",
        "AreaInput_km2": csv_number(item.input_area_km2),
    }


def _set_decision(decisions, grand_id, status, reason):
    for row in decisions:
        if row["GRAND_ID"] == grand_id:
            row["Status"] = status
            row["Reason"] = reason
            return


def _decision_status(decisions, grand_id):
    return next(row["Status"] for row in decisions if row["GRAND_ID"] == grand_id)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--allocation", type=Path, required=True)
    parser.add_argument("--flow-estimates", type=Path, required=True)
    parser.add_argument("--storage-estimates", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--selection-report", type=Path, required=True)
    parser.add_argument("--minimum-upstream-area-km2", type=float, default=0.0)
    args = parser.parse_args()
    parameters, decisions = assemble_parameters(args.allocation, args.flow_estimates,
                                                args.storage_estimates,
                                                args.minimum_upstream_area_km2)
    write_csv_atomic(args.output, PARAMETER_FIELDS, parameters)
    write_csv_atomic(args.selection_report, SELECTION_FIELDS, decisions)
    counts = {}
    for decision in decisions:
        counts[decision["Status"]] = counts.get(decision["Status"], 0) + 1
    print(f"Wrote {len(parameters)} selected reservoir parameters: {args.output}")
    print(f"Selection report: {args.selection_report}; {counts}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
