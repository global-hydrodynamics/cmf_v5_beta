#!/usr/bin/env bash
# Diagnose Python and optionally create/update the repository-local environment.
set -eu

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
VENV_DIR="$SCRIPT_DIR/.venv"
REQUIREMENTS="$SCRIPT_DIR/requirements.txt"
REQUIREMENTS_2024="$SCRIPT_DIR/config/python/requirements_2024.txt"
REQUIREMENTS_2022="$SCRIPT_DIR/config/python/requirements_2022.txt"
REQUIREMENTS_2020="$SCRIPT_DIR/config/python/requirements_2020.txt"
CMF_COLORMAP_DIR="$SCRIPT_DIR/visualization/cmf_colormap"
VENV_BASE_PYTHON=""
VENV_TRIAL_DIR=""
VENV_BACKUP_DIR=""
VENV_REPLACEMENT_STARTED=0

fail() {
    printf '[ERROR] %s\n' "$1" >&2
    exit 1
}

check_python() {
    "$1" -c 'import sys; raise SystemExit(0 if sys.version_info.major == 3 and sys.version_info >= (3, 10) else 1)' \
        >/dev/null 2>&1
}

check_venv_tools() {
    "$1" -c 'import ensurepip, venv' >/dev/null 2>&1
}

validate_environment() {
    printf '\n[INFO] Check installed dependency consistency.\n'
    if ! "$VENV_PYTHON" -m pip check; then
        return 1
    fi

    printf '\n[INFO] Check required Python imports and CMF Colormaps.\n'
    if ! "$VENV_PYTHON" - <<'PY'
import importlib
import traceback

modules = (
    "numpy", "pandas", "xarray", "netCDF4", "scipy", "matplotlib",
    "rasterio", "tifffile", "f90nml", "PIL", "requests", "param",
)

for module in modules:
    try:
        importlib.import_module(module)
    except Exception:
        print(f"[ERROR] Python import failed: {module}")
        traceback.print_exc()
        raise SystemExit(1)

try:
    from cmf_colormap import get_cmap
    cmap = get_cmap("shade_rainbow")
    if cmap.name != "shade_rainbow":
        raise RuntimeError(f"unexpected colormap name: {cmap.name}")
except Exception:
    print("[ERROR] CMF Colormaps shade_rainbow validation failed")
    traceback.print_exc()
    raise SystemExit(1)

print("[INFO] Principal dependency imports and shade_rainbow: PASS")
PY
    then
        return 1
    fi

    return 0
}

install_requirements() {
    local profile="$1"

    "$VENV_PYTHON" -m pip install --only-binary=rasterio \
        -r "$profile" -e "$CMF_COLORMAP_DIR"
}

cleanup_setup() {
    local exit_status=$?
    trap - EXIT INT TERM

    if [[ "$VENV_REPLACEMENT_STARTED" -eq 1 ]]; then
        if [[ -d "$VENV_BACKUP_DIR" ]]; then
            if ! rm -rf "$VENV_DIR" || ! mv "$VENV_BACKUP_DIR" "$VENV_DIR"; then
                printf '\n[ERROR] The previous environment could not be restored automatically.\n' >&2
                printf 'Previous environment backup: %s\n' "$VENV_BACKUP_DIR" >&2
                exit 1
            fi
            printf '\n[INFO] The new environment was not activated; restored the previous .venv.\n' >&2
        elif ! rm -rf "$VENV_DIR"; then
            printf '\n[ERROR] The incomplete .venv could not be removed.\n' >&2
            exit 1
        fi
    fi

    if [[ -n "$VENV_TRIAL_DIR" && -e "$VENV_TRIAL_DIR" ]]; then
        rm -rf "$VENV_TRIAL_DIR"
    fi
    exit "$exit_status"
}

prepare_trial_venv() {
    local profile_name="$1"

    VENV_TRIAL_DIR="$SCRIPT_DIR/.venv.setup.$$"
    if [[ -e "$VENV_TRIAL_DIR" ]]; then
        printf '[ERROR] Temporary environment path already exists: %s\n' "$VENV_TRIAL_DIR" >&2
        return 1
    fi

    printf '[INFO] Creating a clean temporary environment for %s.\n' "$profile_name"
    trap 'exit 130' INT
    trap 'exit 143' TERM
    if ! "$VENV_BASE_PYTHON" -m venv --prompt cmf50 "$VENV_TRIAL_DIR"; then
        printf '[ERROR] Could not create a temporary environment for %s.\n' "$profile_name" >&2
        rm -rf "$VENV_TRIAL_DIR"
        VENV_TRIAL_DIR=""
        return 1
    fi
    VENV_PYTHON="$VENV_TRIAL_DIR/bin/python"
    [[ -x "$VENV_PYTHON" ]]
}

discard_trial_venv() {
    if [[ -n "$VENV_TRIAL_DIR" && -e "$VENV_TRIAL_DIR" ]]; then
        rm -rf "$VENV_TRIAL_DIR"
    fi
    VENV_TRIAL_DIR=""
}

rewrite_trial_venv_paths() {
    "$VENV_BASE_PYTHON" - "$VENV_TRIAL_DIR" "$VENV_DIR" <<'PY'
from pathlib import Path
import sys

source = sys.argv[1]
destination = sys.argv[2]
trial = Path(source)
paths = [trial / "pyvenv.cfg", *(trial / "bin").rglob("*")]
updated_files = 0

for path in paths:
    if path.is_symlink() or not path.is_file():
        continue
    try:
        contents = path.read_bytes().decode("utf-8")
    except UnicodeDecodeError:
        continue
    if source in contents:
        path.write_text(contents.replace(source, destination), encoding="utf-8")
        updated_files += 1

activation = (trial / "bin" / "activate").read_text(encoding="utf-8")
if source in activation or destination not in activation:
    raise SystemExit("The temporary activation script does not contain the final .venv path.")

print(f"[INFO] Updated temporary environment paths in {updated_files} text files.")
PY
}

activate_trial_venv() {
    if ! rewrite_trial_venv_paths; then
        printf '[ERROR] Could not prepare the environment for its final .venv path.\n' >&2
        return 1
    fi

    if [[ -e "$VENV_DIR" ]]; then
        VENV_BACKUP_DIR="$SCRIPT_DIR/.venv.backup.$$"
        if [[ -e "$VENV_BACKUP_DIR" ]]; then
            printf '[ERROR] Environment backup path already exists: %s\n' "$VENV_BACKUP_DIR" >&2
            return 1
        fi
        if ! mv "$VENV_DIR" "$VENV_BACKUP_DIR"; then
            printf '[ERROR] Could not preserve the existing .venv.\n' >&2
            return 1
        fi
    fi

    VENV_REPLACEMENT_STARTED=1
    if ! mv "$VENV_TRIAL_DIR" "$VENV_DIR"; then
        printf '[ERROR] Could not activate the validated temporary environment.\n' >&2
        return 1
    fi
    VENV_TRIAL_DIR=""
    VENV_PYTHON="$VENV_DIR/bin/python"
    if ! "$VENV_PYTHON" - "$VENV_DIR" <<'PY'
from pathlib import Path
import sys

expected = Path(sys.argv[1]).resolve()
actual = Path(sys.prefix).resolve()
if actual != expected:
    print(f"[ERROR] Activated Python prefix is {actual}, expected {expected}.", file=sys.stderr)
    raise SystemExit(1)
PY
    then
        printf '[ERROR] The promoted Python environment does not resolve to .venv.\n' >&2
        return 1
    fi
    if ! bash -c 'source "$1/bin/activate" && [[ "$VIRTUAL_ENV" == "$1" && "$(command -v python3)" == "$1/bin/python3" ]]' _ "$VENV_DIR"; then
        printf '[ERROR] The promoted activation script does not select .venv/bin/python3.\n' >&2
        return 1
    fi
    VENV_REPLACEMENT_STARTED=0

    if [[ -n "$VENV_BACKUP_DIR" && -e "$VENV_BACKUP_DIR" ]]; then
        if rm -rf "$VENV_BACKUP_DIR"; then
            printf '[INFO] Removed the previous .venv after the replacement passed validation.\n'
            VENV_BACKUP_DIR=""
        else
            printf '[WARNING] The validated .venv is ready, but the previous environment remains at %s\n' \
                "$VENV_BACKUP_DIR" >&2
        fi
    fi
    trap - EXIT INT TERM
}

describe_origin() {
    local python_path="$1"
    local base_prefix
    local stdlib_dir
    local externally_managed

    if ! base_prefix=$("$python_path" -c 'import sys; print(sys.base_prefix)' 2>/dev/null); then
        printf 'Origin not identified; system-managed: Unknown\n'
        return
    fi
    if ! stdlib_dir=$("$python_path" -c 'import sysconfig; print(sysconfig.get_path("stdlib"))' 2>/dev/null); then
        printf 'Origin not identified; system-managed: Unknown\n'
        return
    fi
    if [[ -f "$stdlib_dir/EXTERNALLY-MANAGED" ]]; then
        externally_managed="Yes (PEP 668)"
    else
        externally_managed="Unknown"
    fi

    if command -v conda >/dev/null 2>&1 && [[ -d "$base_prefix/conda-meta" ]]; then
        if [[ "${CONDA_EXE:-}" == *miniforge* || "${CONDA_EXE:-}" == *Miniforge* ]]; then
            printf 'Conda/Miniforge; system-managed: No\n'
        else
            printf 'Conda environment; system-managed: No\n'
        fi
        return
    fi

    if [[ -n "$BREW_PREFIX" && -n "$BREW_PYTHON" && "$base_prefix" == "$BREW_PREFIX"/* ]]; then
        printf 'Homebrew Python; system-managed: No\n'
        return
    fi

    if [[ -n "$PYENV_ROOT_PATH" && "$base_prefix" == "$PYENV_ROOT_PATH"/versions/* ]]; then
        printf 'pyenv Python; system-managed: No\n'
        return
    fi

    if [[ "$externally_managed" == "Yes (PEP 668)" ]]; then
        printf 'Origin not identified; system-managed: Yes (PEP 668)\n'
    else
        printf 'Origin not identified; system-managed: Unknown\n'
    fi
}

print_python_candidate() {
    local candidate="$1"
    local executable
    local version
    local origin
    local suitability

    if ! command -v "$candidate" >/dev/null 2>&1; then
        return
    fi
    executable=$(command -v "$candidate")
    if [[ -n "${SEEN_PYTHON_PATHS:-}" && "|$SEEN_PYTHON_PATHS|" == *"|$executable|"* ]]; then
        return
    fi
    SEEN_PYTHON_PATHS="${SEEN_PYTHON_PATHS:-}|$executable"
    version=$("$candidate" --version 2>&1 || printf 'version check failed')
    origin=$(describe_origin "$candidate")

    suitability="Python 3.10+ and venv tools unavailable"
    if check_python "$candidate" && check_venv_tools "$candidate"; then
        suitability="suitable for a local .venv"
        if [[ -z "$FIRST_SUITABLE_PYTHON" ]]; then
            FIRST_SUITABLE_PYTHON="$candidate"
        fi
    elif check_python "$candidate"; then
        suitability="Python 3.10+, but venv/ensurepip unavailable"
    elif "$candidate" -c 'import sys; raise SystemExit(0 if sys.version_info.major == 3 else 1)' \
        >/dev/null 2>&1; then
        suitability="Python is older than 3.10"
    else
        suitability="not a usable Python 3 interpreter"
    fi
    printf '  [INFO] %-12s %-22s %s\n' "$candidate" "$version" "$executable"
    printf '         %s; %s\n' "$origin" "$suitability"
}

if [[ "$(uname -s 2>/dev/null || true)" == "Darwin" ]]; then
    PYTHON_SYSTEM="macOS"
elif [[ "$(uname -s 2>/dev/null || true)" == "Linux" ]]; then
    if [[ -r /proc/version ]] && grep -qi microsoft /proc/version; then
        PYTHON_SYSTEM="Linux / WSL"
    else
        PYTHON_SYSTEM="Linux"
    fi
else
    PYTHON_SYSTEM="$(uname -s 2>/dev/null || printf 'Unknown')"
fi

printf '==================================================\n'
printf 'CaMa-Flood Python Setup\n'
printf '==================================================\n\n'
printf 'System: %s\n\n' "$PYTHON_SYSTEM"
if [[ "$PYTHON_SYSTEM" == MINGW* || "$PYTHON_SYSTEM" == MSYS* || "$PYTHON_SYSTEM" == CYGWIN* ]]; then
    printf '[ERROR] Use WSL2 with Ubuntu for these Python setup scripts:\n'
    printf '  https://learn.microsoft.com/windows/wsl/install\n'
    exit 1
fi
printf 'Available Python interpreters:\n'
SEEN_PYTHON_PATHS=""
FIRST_SUITABLE_PYTHON=""
BREW_PREFIX=""
BREW_PYTHON=""
PYENV_ROOT_PATH=""
if command -v brew >/dev/null 2>&1; then
    BREW_PREFIX=$(brew --prefix 2>/dev/null || true)
    BREW_PYTHON=$(brew list --versions 2>/dev/null | grep -E '^python(@[^[:space:]]+)?[[:space:]]' || true)
fi
if command -v pyenv >/dev/null 2>&1; then
    PYENV_ROOT_PATH=$(pyenv root 2>/dev/null || true)
fi
for candidate in python3 python3.14 python3.13 python3.12 python3.11 python3.10 python; do
    print_python_candidate "$candidate"
done
if [[ -n "${PYTHON:-}" ]]; then
    print_python_candidate "$PYTHON"
fi

VENV_PYTHON=""
VENV_STATE="not present"
if [[ -L "$VENV_DIR" ]]; then
    VENV_STATE="invalid: .venv is a symbolic link"
elif [[ -d "$VENV_DIR/conda-meta" ]]; then
    VENV_STATE="invalid: .venv is a Conda environment"
elif [[ -e "$VENV_DIR" ]]; then
    VENV_PYTHON="$VENV_DIR/bin/python"
    if [[ ! -x "$VENV_PYTHON" ]]; then
        VENV_STATE="invalid: .venv/bin/python is unavailable"
    elif ! "$VENV_PYTHON" -c 'import sys; raise SystemExit(0 if sys.prefix != sys.base_prefix else 1)' \
        >/dev/null 2>&1; then
        VENV_STATE="invalid: .venv is not isolated"
    elif ! check_python "$VENV_PYTHON"; then
        VENV_STATE="invalid: .venv Python is older than 3.10"
    elif ! check_venv_tools "$VENV_PYTHON"; then
        VENV_STATE="invalid: venv or ensurepip tools are unavailable"
    elif ! "$VENV_PYTHON" -m pip --version >/dev/null 2>&1; then
        VENV_STATE="invalid: pip is unavailable in .venv"
    else
        VENV_STATE="valid and reusable"
    fi
fi
printf '\nRepository environment:\n'
if [[ "$VENV_STATE" == "valid and reusable" ]]; then
    printf '  [OK] %s (%s)\n' "$VENV_DIR" "$("$VENV_PYTHON" --version 2>&1)"
else
    printf '  [--] %s\n' "$VENV_STATE"
fi

if [[ ! -f "$REQUIREMENTS" ]]; then
    fail "requirements.txt was not found beside this script."
fi
for profile in "$REQUIREMENTS_2024" "$REQUIREMENTS_2022" "$REQUIREMENTS_2020"; do
    if [[ ! -f "$profile" ]]; then
        fail "Python compatibility profile was not found at $profile."
    fi
done
if [[ ! -f "$CMF_COLORMAP_DIR/pyproject.toml" ]]; then
    fail "CMF Colormaps package was not found at $CMF_COLORMAP_DIR."
fi

if [[ "$VENV_STATE" == invalid:* ]]; then
    fail "$VENV_STATE. Move the existing environment aside manually before retrying."
fi

if [[ "$VENV_STATE" != "valid and reusable" ]]; then
    if [[ -n "${PYTHON:-}" ]]; then
        if ! command -v "$PYTHON" >/dev/null 2>&1; then
            printf '\n[--] PYTHON override was not found: %s\n' "$PYTHON"
            SELECTED_PYTHON=""
        elif ! check_python "$PYTHON" || ! check_venv_tools "$PYTHON"; then
            printf '\n[--] PYTHON override needs Python 3.10+, venv, and ensurepip: %s\n' "$PYTHON"
            SELECTED_PYTHON=""
        else
            SELECTED_PYTHON="$PYTHON"
        fi
    else
        SELECTED_PYTHON="$FIRST_SUITABLE_PYTHON"
    fi
else
    SELECTED_PYTHON=""
fi

if [[ "$VENV_STATE" != "valid and reusable" && -z "$SELECTED_PYTHON" ]]; then
    printf '\n[ERROR] No suitable Python 3.10+ interpreter with venv and ensurepip was found.\n' >&2
    printf 'Install a user-managed Python environment such as Miniforge, then rerun this script.\n' >&2
    printf 'Official instructions: https://github.com/conda-forge/miniforge\n' >&2
    exit 1
fi

if [[ "$VENV_STATE" == "valid and reusable" ]]; then
    printf '\nSelected action: build and validate a clean environment, then replace the existing .venv.\n'
else
    printf '\nSelected interpreter for the isolated setup attempts: %s (%s)\n' \
        "$SELECTED_PYTHON" "$(command -v "$SELECTED_PYTHON")"
    printf 'Packages will be installed only in temporary repository-local environments, never into the system interpreter.\n'
fi

if [[ ! -t 0 || ! -t 1 ]]; then
    printf '\nNo interactive terminal detected; diagnosis only. Rerun in a terminal to create/update .venv.\n'
    exit 0
fi

printf '\nCreate/update .venv and install requirements? [Y/n]: '
IFS= read -r answer || answer=""
case "$answer" in
    ""|Y|y|YES|yes|Yes) ;;
    *) printf 'Python environment was not changed.\n'; exit 0 ;;
esac

if [[ "$VENV_STATE" == "valid and reusable" ]]; then
    VENV_BASE_PYTHON=$("$VENV_PYTHON" -c 'import sys; print(sys._base_executable)')
else
    VENV_BASE_PYTHON=$(command -v "$SELECTED_PYTHON")
fi
if [[ ! -x "$VENV_BASE_PYTHON" ]]; then
    fail "could not locate the base Python for isolated setup attempts."
fi

printf '\n[STEP 1/3] Prepare isolated Python setup attempts.\n'
VENV_TRIAL_DIR="$SCRIPT_DIR/.venv.setup.$$"
VENV_BACKUP_DIR="$SCRIPT_DIR/.venv.backup.$$"
if [[ -e "$VENV_TRIAL_DIR" || -e "$VENV_BACKUP_DIR" ]]; then
    fail "a temporary Python setup path already exists; inspect and move it before retrying."
fi
trap cleanup_setup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

printf '\n[STEP 2/3] Install and validate requirements in order: standard, 2024, 2022, 2020.\n'
PROFILE_NAMES=("Standard" "2024 Compatibility" "2022 Experimental" "2020 Experimental")
PROFILE_PATHS=("$REQUIREMENTS" "$REQUIREMENTS_2024" "$REQUIREMENTS_2022" "$REQUIREMENTS_2020")
SELECTED_PROFILE=""
PROFILE_COUNT=${#PROFILE_NAMES[@]}
for ((profile_index = 0; profile_index < PROFILE_COUNT; profile_index++)); do
    PROFILE_NAME="${PROFILE_NAMES[$profile_index]}"
    PROFILE_PATH="${PROFILE_PATHS[$profile_index]}"
    attempt=$((profile_index + 1))
    printf '\n[ATTEMPT %s/%s] Requirements: %s (%s)\n' \
        "$attempt" "$PROFILE_COUNT" "$PROFILE_NAME" "${PROFILE_PATH#$SCRIPT_DIR/}"

    if ! prepare_trial_venv "$PROFILE_NAME"; then
        discard_trial_venv
        continue
    fi
    if ! "$VENV_PYTHON" -m pip --version >/dev/null 2>&1; then
        printf '[WARNING] pip is unavailable in the temporary environment for %s.\n' "$PROFILE_NAME" >&2
        discard_trial_venv
        continue
    fi
    if ! install_requirements "$PROFILE_PATH"; then
        printf '[WARNING] Installation failed for %s. Discarding this environment and continuing.\n' \
            "$PROFILE_NAME" >&2
        discard_trial_venv
        continue
    fi
    if ! validate_environment; then
        printf '[WARNING] Validation failed for %s. Discarding this environment and continuing.\n' \
            "$PROFILE_NAME" >&2
        discard_trial_venv
        continue
    fi

    SELECTED_PROFILE="$PROFILE_NAME"
    break
done

if [[ -z "$SELECTED_PROFILE" ]]; then
    printf '\n[ERROR] All Python requirements profiles failed: standard, 2024, 2022, and 2020.\n' >&2
    printf 'The existing .venv, if any, has been preserved. Review the pip and validation diagnostics above.\n' >&2
    exit 1
fi

printf '\n[INFO] Successfully installed and validated requirements: %s\n' "$SELECTED_PROFILE"
printf '\n[STEP 3/3] Activate the validated environment as .venv.\n'
if ! activate_trial_venv; then
    fail "could not activate the validated environment; the previous .venv will be restored if present."
fi

printf '\n[INFO] Selected Python version: %s\n' "$("$VENV_PYTHON" --version 2>&1)"
printf '[INFO] Dependency profile: %s\n' "$SELECTED_PROFILE"

printf '\n[SUCCESS] Python environment ready.\n\n'
printf 'To configure convenient Python environment activation, run:\n\n'
printf '    ./s03-activate_cmf_pyenv.sh\n'
