---
name: earth-science-interoperability
description: Review interoperability between earth-science data products, scientific tools, and model workflows. Use when a compatibility review is requested or is materially useful at a data-interface or distribution boundary; not for routine development checks.
---

# Earth Science Interoperability Review

Assess whether a representative earth-science data product can be inspected,
read, interpreted, and passed between the requested tools without confusing
file-format support with scientific validity. This is an optional review
workflow, not a default gate for ordinary development or release certification.

## Review approach

1. Read the applicable repository and component instructions, authoritative
   data contracts, and recent evidence. Identify the exact product/version,
   tool, operation, and scientific meaning under review.
2. Separate three questions: **tool interoperability** (can the tool open and
   represent the file?), **data-product interoperability** (do variables,
   coordinates, units, time labels, masks, and layouts agree with the receiving
   workflow?), and **scientific-data standards** (are metadata and semantics
   described consistently with relevant conventions?). A pass in one category
   does not establish the others.
3. Inventory the tools, data, credentials, and storage actually available.
   Select a small number of representative operations. Prefer read-only checks
   and existing local evidence. Do not install packages, download large data,
   alter scientific data, or modify model dependencies unless separately
   authorized.
4. Compare observed behavior with the owning data contract and the relevant
   external product documentation. Preserve source data and scientific
   behavior. Do not automatically repair files or add a test framework.
5. Report **PASS**, **FAIL**, **PARTIAL**, **UNTESTED**, or **N/A** with the
   precise operation and its limits. Separate reproduced compatibility issues
   from potential concerns, tool/environment limitations, and unknowns. An
   opened file is not proof of correct scientific interpretation.

When useful, describe the established compatibility pathway separately as
**DIRECT** (used without a special conversion), **CONFIGURED** (works through
existing settings), **CONVERTED** (uses an established conversion workflow),
**CUSTOM** (requires case-specific conversion), **UNSUPPORTED** (no established
usable path), or **UNKNOWN** (not established). These pathway labels are not
validation outcomes: for example, a CONVERTED path may still be UNTESTED at the
model boundary. Use priority labels High/Medium/Low only as advisory findings,
not automatic release blockers.

Do not add review-only tools to the model's standard dependencies or setup.
Do not change Python requirements, install packages, or upgrade shared
environments as a side effect of the review.

## Model-specific profile

For CaMa-Flood v5, start with the repository's [external tool compatibility
profile](../../../docs/external_tool_compatibility.md) and the
[package validation checklist](../../../package/validation/compatibility_checklist.md).
Consult the owning component's instructions and product contract. The
checklist is a discovery aid, not a completeness requirement or a substitute
for existing specifications.

Read only the reference needed for the current review:

- [Common scientific tools](references/common_tools.md) for representative
  inspection operations and tool boundaries.
- [Representative operations](references/representative_operations.md) for
  bounded read-only checks across scientific formats.
- [Meteorological and climate data](references/meteorological_climate_data.md)
  for ECMWF, forecast, accumulation, calendar, and grid interpretation.

Keep review-only tools outside the model's standard dependency set. If a tool
is unavailable, record the operation as untested or environment-limited and
continue with other feasible evidence. Do not infer support for an untested
product from support for a similar format or product.
