# SPDX-License-Identifier: Apache-2.0
"""Resolve NetCDF map variables with the shared variable registry."""
from __future__ import annotations

import csv
from functools import lru_cache
from fnmatch import fnmatchcase
from pathlib import Path


class VariableResolutionError(ValueError):
    """A registered map variable name is missing or ambiguous."""


def normalize_variable_name(name: str) -> str:
    """Apply the cross-language ASCII map-variable normalization contract."""
    normalized = []
    for character in name:
        if character in ' -_.':
            continue
        if 'A' <= character <= 'Z':
            character = chr(ord(character) + ord('a') - ord('A'))
        normalized.append(character)
    return ''.join(normalized)


def _registry_default() -> Path:
    return Path(__file__).resolve().parents[3] / 'variable_table' / 'map_variables.csv'


@lru_cache(maxsize=4)
def load_variable_registry(path: str | Path | None = None) -> tuple[dict[str, str], ...]:
    """Read the shared CSV once and cache records for the process lifetime."""
    registry_path = Path(path) if path is not None else _registry_default()
    registry_path = registry_path.resolve()
    try:
        with registry_path.open(newline='', encoding='utf-8-sig') as stream:
            reader = csv.DictReader(stream)
            required = {'filename', 'name', 'alt_name'}
            missing = required.difference(reader.fieldnames or ())
            if missing:
                raise ValueError(f'missing required column(s): {", ".join(sorted(missing))}')
            return tuple(dict(row) for row in reader)
    except (OSError, csv.Error, ValueError) as error:
        raise ValueError(f'cannot read map variable registry {registry_path}: {error}') from error


def _filename_match(pattern: str, product_filename: str) -> bool:
    product = Path(product_filename).as_posix().removeprefix('./')
    pattern = pattern.strip().replace('<HIRES>', '*').replace('<AREA>', '*')
    pattern = pattern.replace('<ROFFTAG>', '*')
    candidate = product if '/' in pattern else Path(product).name
    return fnmatchcase(candidate, pattern)


def _product_rows(product_filename: str, registry: tuple[dict[str, str], ...]) -> list[dict[str, str]]:
    matching: list[tuple[int, dict[str, str]]] = []
    for row in registry:
        patterns = [value.strip() for value in row['filename'].split(';') if value.strip()]
        for pattern in patterns:
            if _filename_match(pattern, product_filename):
                matching.append((int('<' not in pattern), row))
                break
    if not matching:
        return []
    specificity = max(score for score, _ in matching)
    return [row for score, row in matching if score == specificity]


def resolve_netcdf_variables(
    available_names,
    product_filename: str,
    requested_names,
    registry_path: str | Path | None = None,
    *,
    log=None,
    allow_missing: bool = False,
) -> dict[str, str]:
    """Map standard names to actual NetCDF variable names without data fallback."""
    available = [str(name) for name in available_names]
    normalized: dict[str, list[str]] = {}
    for name in available:
        normalized.setdefault(normalize_variable_name(name), []).append(name)
    registry = load_variable_registry(registry_path)
    product_rows = _product_rows(product_filename, registry)
    resolved: dict[str, str] = {}
    claimed: dict[str, str] = {}

    for standard_name in requested_names:
        standard_name = str(standard_name)
        selected = standard_name if standard_name in available else None
        if selected is None:
            candidates = normalized.get(normalize_variable_name(standard_name), [])
            if len(candidates) > 1:
                raise VariableResolutionError(
                    f'{product_filename}: normalized standard name {standard_name!r} is ambiguous: '
                    f'{", ".join(candidates)}'
                )
            selected = candidates[0] if candidates else None

        row = next((item for item in product_rows if item['name'] == standard_name), None)
        aliases = [value.strip() for value in (row.get('alt_name', '') if row else '').split(';') if value.strip()]
        if selected is None:
            for alias in aliases:
                alias_key = normalize_variable_name(alias)
                alias_owners = {
                    item['name']
                    for item in product_rows
                    if item.get('name')
                    and alias_key in {
                        normalize_variable_name(item['name']),
                        *(normalize_variable_name(value.strip()) for value in item.get('alt_name', '').split(';')
                          if value.strip()),
                    }
                }
                if len(alias_owners) > 1:
                    raise VariableResolutionError(
                        f'{product_filename}: registered alias {alias!r} is ambiguous between '
                        f'{", ".join(sorted(alias_owners))}'
                    )
                candidates = normalized.get(normalize_variable_name(alias), [])
                if len(candidates) > 1:
                    raise VariableResolutionError(
                        f'{product_filename}: alias {alias!r} for {standard_name!r} is ambiguous: '
                        f'{", ".join(candidates)}'
                    )
                if candidates:
                    selected = candidates[0]
                    break

        if selected is None:
            if allow_missing:
                continue
            registered = ';'.join(aliases) or '(none)'
            raise VariableResolutionError(
                f'{product_filename}: required variable {standard_name!r} not found; '
                f'registered alt_name={registered}; available variables={", ".join(available)}'
            )
        if selected in claimed:
            raise VariableResolutionError(
                f'{product_filename}: actual variable {selected!r} was selected for both '
                f'{claimed[selected]!r} and {standard_name!r}'
            )
        claimed[selected] = standard_name
        resolved[standard_name] = selected
        if log is not None and selected != standard_name:
            log(f'[Map I/O] {product_filename}: {standard_name} resolved to {selected}')
    return resolved


def find_alias_collisions(rows) -> list[str]:
    """Return normalized name/alias collisions across logical variables per product."""
    products: dict[str, list[dict[str, str]]] = {}
    for row in rows:
        if (row.get('product_kind') or '').strip() not in {'binary_map', 'binary_mult', 'netcdf'}:
            continue
        for filename in (row.get('filename') or '').split(';'):
            if filename.strip():
                products.setdefault(filename.strip(), []).append(row)

    errors = []
    for filename, product_rows in products.items():
        owners: dict[str, str] = {}
        for row in product_rows:
            logical = row['name'].strip()
            names = [logical, *(item.strip() for item in row.get('alt_name', '').split(';') if item.strip())]
            for name in names:
                normalized = normalize_variable_name(name)
                prior = owners.get(normalized)
                if prior is not None and prior != logical:
                    errors.append(
                        f'{filename}: normalized name {name!r} collides between {prior!r} and {logical!r}'
                    )
                else:
                    owners[normalized] = logical
    return errors
