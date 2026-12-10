#!/usr/bin/env bash
# Source this file from a Bash workflow to load the local MPI launcher and use
# the same rank/thread launch interface as the setup smoke test.

if [[ -z ${BASH_VERSION:-} ]]; then
    printf '[ERROR] tools/cmf_mpi_launcher.sh requires Bash.\n' >&2
    return 1 2>/dev/null || exit 1
fi

: "${CMF_V50_ROOT:?CMF_V50_ROOT is not set. Run s00-configure_cama_root.sh first.}"
CMF_MPI_LAUNCHER_CONFIG=${CMF_MPI_LAUNCHER_CONFIG:-"$CMF_V50_ROOT/config/Launcher"}
if [[ ! -r $CMF_MPI_LAUNCHER_CONFIG ]]; then
    printf '[ERROR] MPI Launcher configuration not found: %s\n' "$CMF_MPI_LAUNCHER_CONFIG" >&2
    printf 'Run s01-setup_fortran.sh and save a tested Launcher configuration.\n' >&2
    return 1 2>/dev/null || exit 1
fi

# Launcher files are trusted, user-owned Bash configuration.
# shellcheck source=/dev/null
source "$CMF_MPI_LAUNCHER_CONFIG"

if ! declare -p MPI_LAUNCHER 2>/dev/null | grep -q '^declare -a MPI_LAUNCHER=' || \
   ! declare -p MPI_NP_FLAG 2>/dev/null | grep -q '^declare -a MPI_NP_FLAG=' || \
   ! declare -p MPI_LAUNCHER_OPTS 2>/dev/null | grep -q '^declare -a MPI_LAUNCHER_OPTS='; then
    printf '[ERROR] Launcher config must define MPI_LAUNCHER, MPI_NP_FLAG, and MPI_LAUNCHER_OPTS arrays.\n' >&2
    return 1 2>/dev/null || exit 1
fi
if [[ ${#MPI_LAUNCHER[@]} -eq 0 || ${#MPI_NP_FLAG[@]} -eq 0 ]]; then
    printf '[ERROR] MPI_LAUNCHER and MPI_NP_FLAG must not be empty.\n' >&2
    return 1 2>/dev/null || exit 1
fi

cmf_launch() {
    if [[ $# -lt 3 || ! $1 =~ ^[1-9][0-9]*$ || ! $2 =~ ^[1-9][0-9]*$ ]]; then
        printf '[ERROR] Usage: cmf_launch MPI_RANKS OMP_THREADS EXECUTABLE [ARG ...]\n' >&2
        return 2
    fi
    local ranks=$1 threads=$2
    shift 2
    local restore_nounset=no status=0
    # Empty array expansion under `set -u` varies across supported Bash versions.
    case $- in
        *u*) restore_nounset=yes; set +u ;;
    esac
    OMP_NUM_THREADS=$threads OMP_DYNAMIC=FALSE \
        "${MPI_LAUNCHER[@]}" "${MPI_LAUNCHER_OPTS[@]}" \
        "${MPI_NP_FLAG[@]}" "$ranks" "$@" || status=$?
    if [[ $restore_nounset == yes ]]; then
        set -u
    fi
    return "$status"
}
