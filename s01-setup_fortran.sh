#!/usr/bin/env bash
# Diagnose v5 build and runtime requirements and optionally write local configurations.
set -eu

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
TMP_ROOT=${TMPDIR:-/tmp}
TMP_DIR=$(mktemp -d "$TMP_ROOT/cmf-fortran-setup.XXXXXX") || {
    printf '[ERROR] Could not create a temporary directory for compiler checks.\n' >&2
    exit 1
}
STAGED_CONFIG=""
ACTIVE_STAGED_CONFIG=""
ACTIVE_UPDATED=no
LAUNCHER_STAGED_CONFIG=""
SETUP_SUMMARY_READY=no
SUMMARY_PRINTED=no

print_final_summary() {
    [ "$SUMMARY_PRINTED" = yes ] && return
    SUMMARY_PRINTED=yes
    printf '\n=== CaMa-Flood v5 System Summary ===\n\n'
    printf 'System Information\n  OS: %s\n  Architecture: %s\n  Physical CPU cores: %s\n  Logical CPUs: %s\n  Available CPUs: %s\n  Total memory: %s\n  Available disk space: %s\n' \
        "$SYSTEM_NAME" "$CPU_ARCH" "$PHYSICAL_CORES" "$LOGICAL_CPUS" "$AVAILABLE_CPUS" "$TOTAL_MEMORY" "$AVAILABLE_DISK"
    printf '\nCompiler and Libraries\n  GNU Fortran: %s\n  OpenMP: %s\n  NetCDF-Fortran: %s\n  MPI Fortran: %s\n' \
        "${GFORTRAN_READY:-no}" "${OPENMP_READY:-no}" "${NETCDF_READY:-no}" "${MPI_READY:-no}"
    printf '\nExecution Environment\n  MPI Launcher: %s\n  Hybrid smoke test: %s (%s)\n' \
        "${MPI_LAUNCHER_INFO:-unavailable}" "${MPI_COMBINED_READY:-no}" "${MPI_COMBINED_INFO:-not run}"
    if [ "${MPI_COMBINED_READY:-no}" = yes ]; then
        printf '\nRecommended Build\n  GNU Fortran + MPI/OpenMP Hybrid (2 ranks x 2 threads verified locally)\n  Non-MPI GNU Fortran/OpenMP remains available when MPI is absent.\n'
    else
        printf '\nRecommended Build\n  GNU Fortran + OpenMP; MPI/OpenMP Hybrid unavailable or not verified locally.\n'
    fi
    printf '\nConfiguration Files\n  config/Mkinclude: %s\n  config/Mkinclude_mpi: %s\n  config/Launcher: %s\n' \
        "$( [ -f "$SCRIPT_DIR/config/Mkinclude" ] && printf 'present (preserved)' || printf 'not generated/active' )" \
        "$( [ -f "$SCRIPT_DIR/config/Mkinclude_mpi" ] && printf 'present (preserved)' || printf 'not generated/active' )" \
        "$( [ -f "$SCRIPT_DIR/config/Launcher" ] && printf 'present (machine-local)' || printf 'not saved' )"
}

cleanup() {
    if [ -n "$STAGED_CONFIG" ]; then
        rm -f "$STAGED_CONFIG"
    fi
    if [ -n "$ACTIVE_STAGED_CONFIG" ]; then
        rm -f "$ACTIVE_STAGED_CONFIG"
    fi
    if [ -n "$LAUNCHER_STAGED_CONFIG" ]; then
        rm -f "$LAUNCHER_STAGED_CONFIG"
    fi
    rm -rf "$TMP_DIR"
    if [ "$ACTIVE_UPDATED" = no ]; then
        printf '[INFO] Active build configuration unchanged\n'
    fi
    if [ "$SETUP_SUMMARY_READY" = yes ]; then
        print_final_summary
    fi
}

trap cleanup 0
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

OS_NAME=$(uname -s 2>/dev/null || printf 'Unknown')
CPU_ARCH=$(uname -m 2>/dev/null || printf 'Unknown')
SYSTEM_NAME=$OS_NAME
NATIVE_WINDOWS=no
case "$OS_NAME" in
    Darwin)
        SYSTEM_NAME="macOS"
        case "$CPU_ARCH" in
            arm64|aarch64) SYSTEM_NAME="macOS / Apple Silicon" ;;
            x86_64) SYSTEM_NAME="macOS / Intel" ;;
        esac
        ;;
    Linux)
        if [ -r /proc/version ] && grep -qi microsoft /proc/version; then
            SYSTEM_NAME="Linux / WSL"
        else
            SYSTEM_NAME="Linux"
        fi
        ;;
    MINGW*|MSYS*|CYGWIN*)
        SYSTEM_NAME="Windows shell ($OS_NAME)"
        NATIVE_WINDOWS=yes
        ;;
esac

# Resource information is advisory; unknown values never stop setup.
PHYSICAL_CORES="Unknown"
LOGICAL_CPUS="Unknown"
AVAILABLE_CPUS="Unknown"
AVAILABLE_CPU_COUNT=""
TOTAL_MEMORY="Unknown"
AVAILABLE_DISK="Unknown"

if [ "$OS_NAME" = Darwin ]; then
    PHYSICAL_CORES=$(sysctl -n hw.physicalcpu 2>/dev/null || printf 'Unknown')
    LOGICAL_CPUS=$(sysctl -n hw.logicalcpu 2>/dev/null || printf 'Unknown')
    MEMORY_BYTES=$(sysctl -n hw.memsize 2>/dev/null || printf '')
    if [[ "$MEMORY_BYTES" =~ ^[0-9]+$ ]]; then
        TOTAL_MEMORY=$(awk -v b="$MEMORY_BYTES" 'BEGIN {printf "%.1f GiB", b/1073741824}')
    fi
    if ! [[ "$LOGICAL_CPUS" =~ ^[0-9]+$ ]] && command -v getconf >/dev/null 2>&1; then
        LOGICAL_CPUS=$(getconf _NPROCESSORS_ONLN 2>/dev/null || printf 'Unknown')
    fi
    if [[ ${SLURM_CPUS_ON_NODE:-} =~ ^[0-9]+$ ]]; then
        AVAILABLE_CPU_COUNT=$SLURM_CPUS_ON_NODE
        AVAILABLE_CPUS="$AVAILABLE_CPU_COUNT (Slurm allocation)"
    elif [[ "$LOGICAL_CPUS" =~ ^[0-9]+$ ]]; then
        AVAILABLE_CPU_COUNT=$LOGICAL_CPUS
        AVAILABLE_CPUS="$AVAILABLE_CPU_COUNT (online CPUs; no scheduler limit detected)"
    fi
elif [ "$OS_NAME" = Linux ]; then
    if command -v lscpu >/dev/null 2>&1; then
        PHYSICAL_CORES=$(lscpu -p=CORE,SOCKET 2>/dev/null | awk -F, '!/^#/ {key=$1 "," $2; if (!seen[key]++) count++} END {print count+0}')
        LOGICAL_CPUS=$(lscpu 2>/dev/null | awk -F: '/^CPU\(s\):/ {gsub(/[[:space:]]/,"",$2); print $2; exit}')
    fi
    if [ -r /proc/meminfo ]; then
        TOTAL_MEMORY=$(awk '/^MemTotal:/ {printf "%.1f GiB", $2/1048576; exit}' /proc/meminfo)
    fi
    if [[ ${SLURM_CPUS_ON_NODE:-} =~ ^[0-9]+$ ]]; then
        AVAILABLE_CPU_COUNT=$SLURM_CPUS_ON_NODE
        AVAILABLE_CPUS="$AVAILABLE_CPU_COUNT (Slurm allocation)"
    elif command -v nproc >/dev/null 2>&1; then
        AVAILABLE_CPU_COUNT=$(nproc 2>/dev/null || printf '')
        [[ "$AVAILABLE_CPU_COUNT" =~ ^[0-9]+$ ]] && AVAILABLE_CPUS="$AVAILABLE_CPU_COUNT (process-available CPUs)"
    fi
fi
if [ -z "$AVAILABLE_CPU_COUNT" ] && [[ ${SLURM_CPUS_PER_TASK:-} =~ ^[0-9]+$ ]]; then
    AVAILABLE_CPU_COUNT=$SLURM_CPUS_PER_TASK
    AVAILABLE_CPUS="$AVAILABLE_CPU_COUNT (Slurm CPUs per task; conservative)"
fi
if [ -z "$AVAILABLE_CPU_COUNT" ] && [[ "$LOGICAL_CPUS" =~ ^[0-9]+$ ]]; then
    AVAILABLE_CPU_COUNT=$LOGICAL_CPUS
    AVAILABLE_CPUS="$AVAILABLE_CPU_COUNT (online logical CPUs)"
fi
if command -v df >/dev/null 2>&1; then
    AVAILABLE_DISK=$(df -Pk "$SCRIPT_DIR" 2>/dev/null | awk 'END {if (NF >= 4) printf "%.1f GiB", $(NF-2)/1048576}')
    [ -n "$AVAILABLE_DISK" ] || AVAILABLE_DISK="Unknown"
fi

PACKAGE_MANAGER="Not detected"
if command -v brew >/dev/null 2>&1; then
    PACKAGE_MANAGER="Homebrew"
elif command -v apt-get >/dev/null 2>&1; then
    PACKAGE_MANAGER="APT"
elif command -v dnf >/dev/null 2>&1; then
    PACKAGE_MANAGER="DNF"
elif command -v yum >/dev/null 2>&1; then
    PACKAGE_MANAGER="YUM"
fi

MAKE_READY=no
MAKE_INFO="not found"
if command -v make >/dev/null 2>&1; then
    MAKE_INFO=$(make --version 2>/dev/null | sed -n '1p' || printf 'version unavailable')
    case "$MAKE_INFO" in
        *"GNU Make"*) MAKE_READY=yes ;;
        *) MAKE_INFO="not GNU Make ($(command -v make))" ;;
    esac
fi

GFORTRAN_READY=no
GFORTRAN_INFO="not found"
GFORTRAN_PATH=""
if command -v gfortran >/dev/null 2>&1; then
    GFORTRAN_PATH=$(command -v gfortran)
    GFORTRAN_INFO=$(gfortran --version 2>/dev/null | sed -n '1p' || printf '%s' "$GFORTRAN_PATH")
    cat > "$TMP_DIR/basic.f90" <<'EOF'
program compiler_check
  print *, "Fortran compiler check"
end program compiler_check
EOF
    if gfortran "$TMP_DIR/basic.f90" -o "$TMP_DIR/basic" \
        >"$TMP_DIR/basic.log" 2>&1; then
        GFORTRAN_READY=yes
    else
        GFORTRAN_INFO="$GFORTRAN_INFO (compile/link test failed)"
    fi
fi

OPENMP_READY=no
OPENMP_INFO="not available"
if [ "$GFORTRAN_READY" = yes ]; then
    cat > "$TMP_DIR/openmp.f90" <<'EOF'
program openmp_check
  use omp_lib
  print *, omp_get_max_threads()
end program openmp_check
EOF
    if gfortran -fopenmp "$TMP_DIR/openmp.f90" -o "$TMP_DIR/openmp" \
        >"$TMP_DIR/openmp.log" 2>&1 && "$TMP_DIR/openmp" >/dev/null 2>&1; then
        OPENMP_READY=yes
        OPENMP_INFO="-fopenmp compile, link, and run passed"
    else
        OPENMP_INFO="-fopenmp compile/link test failed"
    fi
fi

# Compare installation roots, treating Homebrew's separate C/Fortran formulae
# as one installation. Resolving directory symlinks also handles opt prefixes.
netcdf_install_root() {
    prefix=$1
    if [ -d "$prefix" ]; then
        prefix=$(CDPATH= cd "$prefix" && pwd -P)
    fi
    case "$prefix" in
        */Cellar/*) printf '%s\n' "${prefix%%/Cellar/*}" ;; # Remove the formula/version suffix.
        *) printf '%s\n' "$prefix" ;;
    esac
}

NETCDF_READY=no
NETCDF_INFO="nf-config not found"
NETCDF_FFLAGS=""
NETCDF_FLIBS=""
NETCDF_CLIBS=""
NETCDF_RPATHS=""
NETCDF_SELECTION_NOTE=""
NF_CONFIG_PATH=$(command -v nf-config || :)
PATH_NC_CONFIG=$(command -v nc-config || :)
NC_CONFIG_PATH=$PATH_NC_CONFIG
if [ -n "$NF_CONFIG_PATH" ]; then
    NF_PREFIX=$("$NF_CONFIG_PATH" --prefix 2>/dev/null || :)
    NF_INSTALL_ROOT=$(netcdf_install_root "$NF_PREFIX")
    NF_PHYSICAL_PREFIX=$NF_PREFIX
    if [ -d "$NF_PREFIX" ]; then
        NF_PHYSICAL_PREFIX=$(CDPATH= cd "$NF_PREFIX" && pwd -P)
    fi
    NF_HOMEBREW_ROOT=""
    case "$NF_PHYSICAL_PREFIX" in
        */Cellar/netcdf-fortran/*) NF_HOMEBREW_ROOT=${NF_PHYSICAL_PREFIX%%/Cellar/*} ;;
    esac
    if [ -n "$PATH_NC_CONFIG" ]; then
        PATH_NC_PREFIX=$("$PATH_NC_CONFIG" --prefix 2>/dev/null || :)
        PATH_NC_ROOT=$(netcdf_install_root "$PATH_NC_PREFIX")
        if [ -n "$NF_INSTALL_ROOT" ] && [ -n "$PATH_NC_ROOT" ] && \
           [ "$NF_INSTALL_ROOT" != "$PATH_NC_ROOT" ]; then
            NETCDF_SELECTION_NOTE="PATH tools use different installation prefixes ($NF_PREFIX / $PATH_NC_PREFIX)."
        fi
    fi
    # Prefer C from the same Homebrew tree, even when Conda leads PATH.
    # Do not change PATH: the user's Conda Python remains available.
    if [ -n "$NF_HOMEBREW_ROOT" ]; then
        NC_CONFIG_PATH=""
        for candidate in "$NF_HOMEBREW_ROOT/opt/netcdf/bin/nc-config" \
                         "$NF_HOMEBREW_ROOT/bin/nc-config"; do
            if [ -x "$candidate" ]; then
                NC_CONFIG_PATH=$candidate
                break
            fi
        done
        if [ -z "$NC_CONFIG_PATH" ]; then
            NETCDF_SELECTION_NOTE="$NETCDF_SELECTION_NOTE Homebrew companion nc-config not found; using nf-config flags only."
        fi
    elif [ -x "$NF_PREFIX/bin/nc-config" ]; then
        NC_CONFIG_PATH="$NF_PREFIX/bin/nc-config"
    fi
fi

if [ "$GFORTRAN_READY" = yes ] && [ -n "$NF_CONFIG_PATH" ]; then
    NETCDF_INFO=$("$NF_CONFIG_PATH" --version 2>/dev/null || printf 'version unavailable')
    if NETCDF_FFLAGS=$("$NF_CONFIG_PATH" --fflags 2>/dev/null) && \
       NETCDF_FLIBS=$("$NF_CONFIG_PATH" --flibs 2>/dev/null); then
        if [ -n "$NC_CONFIG_PATH" ]; then
            NETCDF_CLIBS=$("$NC_CONFIG_PATH" --libs 2>/dev/null | sed 's/-lnetcdf//g')
        fi
        if [ "$OS_NAME" = Darwin ]; then
            # -L finds libraries at link time; macOS also needs their runtime paths.
            # Config tools return whitespace-separated flags, as used below.
            for flag in $NETCDF_FLIBS $NETCDF_CLIBS; do
                case "$flag" in
                    -L*)
                        rpath_flag="-Wl,-rpath,${flag#-L}" # Strip -L to get the directory.
                        case " $NETCDF_RPATHS " in
                            *" $rpath_flag "*) ;; # C and Fortran may share one library directory.
                            *) NETCDF_RPATHS="$NETCDF_RPATHS $rpath_flag" ;;
                        esac
                        ;;
                esac
            done
        fi
        cat > "$TMP_DIR/netcdf.f90" <<'EOF'
program netcdf_check
  use netcdf
  implicit none
  integer :: ncid, dimid, varid, status
  real(kind=8) :: input_value(1), output_value(1)

  input_value(1) = 123.25_8
  status = nf90_create("netcdf_check.nc", NF90_CLOBBER, ncid)
  if (status /= NF90_NOERR) then
    print *, nf90_strerror(status)
    stop 1
  endif
  status = nf90_def_dim(ncid, "sample", 1, dimid)
  if (status /= NF90_NOERR) then
    print *, nf90_strerror(status)
    stop 2
  endif
  status = nf90_def_var(ncid, "value", NF90_DOUBLE, (/dimid/), varid)
  if (status /= NF90_NOERR) then
    print *, nf90_strerror(status)
    stop 3
  endif
  status = nf90_enddef(ncid)
  if (status /= NF90_NOERR) then
    print *, nf90_strerror(status)
    stop 4
  endif
  status = nf90_put_var(ncid, varid, input_value)
  if (status /= NF90_NOERR) then
    print *, nf90_strerror(status)
    stop 5
  endif
  status = nf90_get_var(ncid, varid, output_value)
  if (status /= NF90_NOERR) then
    print *, nf90_strerror(status)
    stop 6
  endif
  status = nf90_close(ncid)
  if (status /= NF90_NOERR) then
    print *, nf90_strerror(status)
    stop 7
  endif
  if (output_value(1) /= input_value(1)) stop 8
end program netcdf_check
EOF
        # nf-config returns compiler flags as a word-separated command-line string.
        if (cd "$TMP_DIR" && gfortran $NETCDF_FFLAGS netcdf.f90 \
            $NETCDF_FLIBS $NETCDF_CLIBS $NETCDF_RPATHS -o netcdf_check >netcdf.log 2>&1 && \
            ./netcdf_check >>netcdf.log 2>&1); then
            NETCDF_READY=yes
        else
            NETCDF_INFO="$NETCDF_INFO (NF90_DOUBLE read/write test failed)"
        fi
    else
        NETCDF_INFO="$NETCDF_INFO (nf-config flags unavailable)"
    fi
fi

MPI_READY=no
MPI_INFO="MPI Fortran wrapper not found"
MPI_WRAPPER=""
MPI_BACKEND=""
MPI_BACKEND_INFO="not identified"
MPI_LAUNCHER_PATH=""
MPI_LAUNCHER_NAME=""
MPI_NP_FLAG="-n"
MPI_LAUNCHER_INFO="not found"
MPI_COMBINED_READY=no
MPI_COMBINED_INFO="requires GNU-backed MPI, OpenMP, NetCDF-Fortran, 4 available CPUs, and a compatible launcher"
MPI_SUCCESS_CONFIG=""
MPI_DETECTED_CONFIG="$TMP_DIR/Launcher.detected"
MPI_ACTIVE_LAUNCHER_CONFIG="$SCRIPT_DIR/config/Launcher"

if [ "$GFORTRAN_READY" = yes ]; then
    cat > "$TMP_DIR/mpi.f90" <<'EOF'
program mpi_check
  use mpi
  implicit none
  integer :: ierr
  call MPI_Init(ierr)
  call MPI_Finalize(ierr)
end program mpi_check
EOF
    for candidate in mpifort mpif90; do
        if ! command -v "$candidate" >/dev/null 2>&1; then
            continue
        fi
        MPI_WRAPPER_PATH=$(command -v "$candidate")
        MPI_BACKEND_LINE=$("$MPI_WRAPPER_PATH" --showme:command 2>/dev/null || :)
        if [ -z "$MPI_BACKEND_LINE" ]; then
            MPI_BACKEND_LINE=$("$MPI_WRAPPER_PATH" -show 2>/dev/null || :)
        fi
        MPI_BACKEND=${MPI_BACKEND_LINE%% *}
        MPI_BACKEND_VERSION=""
        if [ -n "$MPI_BACKEND" ] && [ -x "$MPI_BACKEND" ]; then
            MPI_BACKEND_VERSION=$("$MPI_BACKEND" --version 2>/dev/null | sed -n '1p' || :)
        elif command -v "$MPI_BACKEND" >/dev/null 2>&1; then
            MPI_BACKEND_VERSION=$("$MPI_BACKEND" --version 2>/dev/null | sed -n '1p' || :)
        fi
        case "$MPI_BACKEND_VERSION" in
            *"GNU Fortran"*) ;;
            *)
                MPI_INFO="$candidate backend is not verified as GNU Fortran${MPI_BACKEND_VERSION:+ ($MPI_BACKEND_VERSION)}"
                continue
                ;;
        esac
        if "$MPI_WRAPPER_PATH" "$TMP_DIR/mpi.f90" -o "$TMP_DIR/mpi_check" \
            >"$TMP_DIR/mpi.log" 2>&1; then
            MPI_READY=yes
            MPI_WRAPPER=$MPI_WRAPPER_PATH
            MPI_BACKEND_INFO="$MPI_BACKEND_VERSION"
            MPI_INFO="$candidate uses $MPI_BACKEND_INFO; MPI compile/link passed"
            break
        fi
        MPI_INFO="$candidate uses GNU Fortran but MPI compile/link failed"
    done
fi

# Prefer a scheduler launcher only from inside its allocation; otherwise use
# the first workstation launcher found. The smoke test verifies the pairing.
if [ -n "${SLURM_JOB_ID:-}" ] && command -v srun >/dev/null 2>&1; then
    MPI_LAUNCHER_PATH=$(command -v srun)
    MPI_LAUNCHER_NAME=srun
    MPI_NP_FLAG=-n
else
    for candidate in mpiexec mpirun; do
        if command -v "$candidate" >/dev/null 2>&1; then
            MPI_LAUNCHER_PATH=$(command -v "$candidate")
            MPI_LAUNCHER_NAME=$candidate
            case "$candidate" in mpirun) MPI_NP_FLAG=-np ;; *) MPI_NP_FLAG=-n ;; esac
            break
        fi
    done
fi
if [ -n "$MPI_LAUNCHER_PATH" ]; then
    MPI_LAUNCHER_INFO="$MPI_LAUNCHER_NAME ($MPI_LAUNCHER_PATH), rank flag $MPI_NP_FLAG"
    if [ -e "$MPI_ACTIVE_LAUNCHER_CONFIG" ]; then
        MPI_LAUNCHER_INFO="$MPI_LAUNCHER_INFO; local config exists"
    fi
    {
        printf '# Tested local MPI Launcher configuration generated by s01-setup_fortran.sh.\n'
        printf 'MPI_LAUNCHER=(%q)\n' "$MPI_LAUNCHER_PATH"
        printf 'MPI_NP_FLAG=(%q)\n' "$MPI_NP_FLAG"
        printf 'MPI_LAUNCHER_OPTS=()\n'
    } > "$MPI_DETECTED_CONFIG"
fi

if [ "$MPI_READY" = yes ] && [ "$OPENMP_READY" = yes ] && \
   [ "$NETCDF_READY" = yes ] && [ -n "$MPI_LAUNCHER_PATH" ]; then
    cat > "$TMP_DIR/mpi_hybrid.f90" <<'EOF'
program mpi_openmp_netcdf_check
  use mpi
  use omp_lib
  use netcdf
  implicit none
  integer :: ierr, provided, rank, nproc, local_threads, all_threads
  integer :: rank_sum, rank_value, ncid, dimid, varid, status
  real(kind=8) :: written(1), read_back(1)

  call MPI_Init_thread(MPI_THREAD_FUNNELED, provided, ierr)
  if (provided < MPI_THREAD_FUNNELED) call MPI_Abort(MPI_COMM_WORLD, 1, ierr)
  call MPI_Comm_rank(MPI_COMM_WORLD, rank, ierr)
  call MPI_Comm_size(MPI_COMM_WORLD, nproc, ierr)
  if (nproc /= 2) call MPI_Abort(MPI_COMM_WORLD, 2, ierr)

  call omp_set_dynamic(.false.)
  local_threads = 0
  !$omp parallel num_threads(2) reduction(+:local_threads)
  local_threads = local_threads + 1
  !$omp end parallel
  if (local_threads /= 2) call MPI_Abort(MPI_COMM_WORLD, 3, ierr)
  call MPI_Allreduce(local_threads, all_threads, 1, MPI_INTEGER, MPI_SUM, MPI_COMM_WORLD, ierr)
  rank_value = rank + 1
  call MPI_Allreduce(rank_value, rank_sum, 1, MPI_INTEGER, MPI_SUM, MPI_COMM_WORLD, ierr)
  if (all_threads /= 4 .or. rank_sum /= 3) call MPI_Abort(MPI_COMM_WORLD, 4, ierr)

  if (rank == 0) then
    written(1) = 123.25_8
    status = nf90_create("mpi_hybrid_check.nc", NF90_CLOBBER, ncid)
    if (status /= NF90_NOERR) call MPI_Abort(MPI_COMM_WORLD, 5, ierr)
    status = nf90_def_dim(ncid, "sample", 1, dimid)
    if (status /= NF90_NOERR) call MPI_Abort(MPI_COMM_WORLD, 6, ierr)
    status = nf90_def_var(ncid, "value", NF90_DOUBLE, (/dimid/), varid)
    if (status /= NF90_NOERR) call MPI_Abort(MPI_COMM_WORLD, 7, ierr)
    status = nf90_enddef(ncid)
    if (status /= NF90_NOERR) call MPI_Abort(MPI_COMM_WORLD, 8, ierr)
    status = nf90_put_var(ncid, varid, written)
    if (status /= NF90_NOERR) call MPI_Abort(MPI_COMM_WORLD, 9, ierr)
    status = nf90_get_var(ncid, varid, read_back)
    if (status /= NF90_NOERR) call MPI_Abort(MPI_COMM_WORLD, 10, ierr)
    status = nf90_close(ncid)
    if (status /= NF90_NOERR) call MPI_Abort(MPI_COMM_WORLD, 11, ierr)
    if (read_back(1) /= written(1)) call MPI_Abort(MPI_COMM_WORLD, 12, ierr)
  endif
  call MPI_Barrier(MPI_COMM_WORLD, ierr)
  print *, "Hybrid smoke passed: rank", rank, " OpenMP threads", local_threads, " total threads", all_threads
  call MPI_Finalize(ierr)
end program mpi_openmp_netcdf_check
EOF
    if [ -n "$AVAILABLE_CPU_COUNT" ] && [ "$AVAILABLE_CPU_COUNT" -ge 4 ]; then
        if (cd "$TMP_DIR" && "$MPI_WRAPPER" -fopenmp $NETCDF_FFLAGS mpi_hybrid.f90 \
            $NETCDF_FLIBS $NETCDF_CLIBS $NETCDF_RPATHS -o mpi_hybrid_check \
            >mpi_hybrid_compile.log 2>&1); then
            MPI_COMPILE_READY=yes
        else
            MPI_COMPILE_READY=no
        fi
        if [ "$MPI_COMPILE_READY" = yes ]; then
            if [ -r "$MPI_ACTIVE_LAUNCHER_CONFIG" ]; then
                if (cd "$TMP_DIR" && CMF_V50_ROOT="$SCRIPT_DIR" \
                    CMF_MPI_LAUNCHER_CONFIG="$MPI_ACTIVE_LAUNCHER_CONFIG" \
                    source "$SCRIPT_DIR/tools/cmf_mpi_launcher.sh" && \
                    cmf_launch 2 2 ./mpi_hybrid_check >mpi_hybrid.log 2>&1); then
                    MPI_COMBINED_READY=yes
                    MPI_COMBINED_INFO="2 ranks x 2 OpenMP threads, MPI_Allreduce, and NetCDF read/write passed with config/Launcher"
                    MPI_SUCCESS_CONFIG=$MPI_ACTIVE_LAUNCHER_CONFIG
                else
                    MPI_EXISTING_LAUNCHER_FAILED=yes
                    MPI_COMBINED_INFO="existing config/Launcher failed the hybrid smoke test"
                    if [ -s "$TMP_DIR/mpi_hybrid.log" ]; then
                        MPI_COMBINED_INFO="$(sed -n '1p' "$TMP_DIR/mpi_hybrid.log")"
                    fi
                fi
            fi
            if (cd "$TMP_DIR" && CMF_V50_ROOT="$SCRIPT_DIR" \
                CMF_MPI_LAUNCHER_CONFIG="$MPI_DETECTED_CONFIG" \
                source "$SCRIPT_DIR/tools/cmf_mpi_launcher.sh" && \
                cmf_launch 2 2 ./mpi_hybrid_check >mpi_hybrid_detected.log 2>&1); then
                MPI_DETECTED_READY=yes
                if [ -z "$MPI_SUCCESS_CONFIG" ]; then
                    MPI_COMBINED_READY=yes
                    MPI_COMBINED_INFO="2 ranks x 2 OpenMP threads, MPI_Allreduce, and NetCDF read/write passed with detected launcher"
                    MPI_SUCCESS_CONFIG=$MPI_DETECTED_CONFIG
                fi
            elif [ -s "$TMP_DIR/mpi_hybrid_detected.log" ]; then
                MPI_COMBINED_INFO="$(sed -n '1p' "$TMP_DIR/mpi_hybrid_detected.log")"
            fi
        else
            MPI_COMBINED_INFO="MPI/OpenMP/NetCDF compile-link test failed"
            if [ -s "$TMP_DIR/mpi_hybrid_compile.log" ]; then
                MPI_COMBINED_INFO="$(sed -n '1p' "$TMP_DIR/mpi_hybrid_compile.log")"
            fi
        fi
    else
        MPI_COMBINED_INFO="hybrid smoke test skipped: 4 available CPUs required; found ${AVAILABLE_CPUS}"
    fi
fi

PYTHON_READY=no
PYTHON_INFO="Python 3 not found"
if command -v python3 >/dev/null 2>&1; then
    PYTHON_INFO=$(python3 --version 2>&1)
    if python3 -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 10) else 1)' \
        >/dev/null 2>&1; then
        PYTHON_READY=yes
    else
        PYTHON_INFO="$PYTHON_INFO (requires Python 3.10+)"
    fi
fi

print_component() {
    label=$1
    ready=$2
    detail=$3
    if [ "$ready" = yes ]; then
        printf '  [OK] %-18s %s\n' "$label" "$detail"
    else
        printf '  [--] %-18s %s\n' "$label" "$detail"
    fi
}

printf '==================================================\n'
printf 'CaMa-Flood Fortran Setup\n'
printf '==================================================\n\n'
printf 'System: %s (%s)\n' "$SYSTEM_NAME" "$CPU_ARCH"
printf 'Package manager: %s\n\n' "$PACKAGE_MANAGER"
printf 'System resources (reference only):\n'
printf '  Physical CPU cores: %s\n  Logical CPUs: %s\n  Available CPUs: %s\n' \
    "$PHYSICAL_CORES" "$LOGICAL_CPUS" "$AVAILABLE_CPUS"
printf '  Total memory: %s\n  Available disk space at repository: %s\n\n' \
    "$TOTAL_MEMORY" "$AVAILABLE_DISK"
printf 'Installed components:\n'
print_component "GNU Make" "$MAKE_READY" "$MAKE_INFO"
print_component "GNU Fortran" "$GFORTRAN_READY" "$GFORTRAN_INFO"
print_component "OpenMP" "$OPENMP_READY" "$OPENMP_INFO"
print_component "NetCDF-Fortran" "$NETCDF_READY" "$NETCDF_INFO"
printf '    nf-config:    %s\n' "${NF_CONFIG_PATH:-not found}"
printf '    nc-config:    %s\n' "${NC_CONFIG_PATH:-not found (nf-config flags only)}"
if [ -n "$NETCDF_SELECTION_NOTE" ]; then
    printf '    NetCDF selection: %s\n' "$NETCDF_SELECTION_NOTE"
fi
if [ "$PATH_NC_CONFIG" != "$NC_CONFIG_PATH" ] && [ -n "$PATH_NC_CONFIG" ]; then
    printf '    PATH nc-config (not selected): %s\n' "$PATH_NC_CONFIG"
fi
print_component "MPI Fortran" "$MPI_READY" "$MPI_INFO"
print_component "MPI launcher" "$( [ -n "$MPI_LAUNCHER_PATH" ] && printf yes || printf no )" "$MPI_LAUNCHER_INFO"
print_component "MPI/OpenMP Hybrid" "$MPI_COMBINED_READY" "$MPI_COMBINED_INFO"
if [ -n "$GFORTRAN_PATH" ]; then
    printf '    gfortran path: %s\n' "$GFORTRAN_PATH"
fi
if [ -n "$MPI_WRAPPER" ]; then
    printf '    MPI wrapper:  %s\n' "$MPI_WRAPPER"
fi
if [ "$PYTHON_READY" = yes ]; then
    printf '    Python:       %s (%s)\n' "$PYTHON_INFO" "$(command -v python3)"
fi
if [ "$GFORTRAN_READY" != yes ] && [ -s "$TMP_DIR/basic.log" ]; then
    printf '    Compiler check detail: %s\n' "$(sed -n '1p' "$TMP_DIR/basic.log")"
fi
if [ "$OPENMP_READY" != yes ] && [ -s "$TMP_DIR/openmp.log" ]; then
    printf '    OpenMP check detail: %s\n' "$(sed -n '1p' "$TMP_DIR/openmp.log")"
fi
if [ "$NETCDF_READY" != yes ] && [ -s "$TMP_DIR/netcdf.log" ]; then
    printf '    NetCDF check detail: %s\n' "$(sed -n '1p' "$TMP_DIR/netcdf.log")"
fi
if [ "$MPI_READY" != yes ] && [ -s "$TMP_DIR/mpi.log" ]; then
    printf '    MPI check detail: %s\n' "$(sed -n '1p' "$TMP_DIR/mpi.log")"
fi

printf '\nSample build readiness (not a claim that simulations have run):\n'
if [ "$GFORTRAN_READY" = yes ] && [ "$MAKE_READY" = yes ] && \
   [ "$PYTHON_READY" = yes ]; then
    printf '  [READY] mek01 - Compiler, GNU Make, and CTL-tool Python requirements available.\n'
else
    printf '  [--]    mek01 - Requires GNU Fortran, GNU Make, and Python 3.10+ for CTL tools.\n'
fi
if [ "$GFORTRAN_READY" = yes ] && [ "$MAKE_READY" = yes ] && \
   [ "$NETCDF_READY" = yes ]; then
    printf '  [READY] mek02 - NetCDF simulation build requirements available.\n'
else
    printf '  [--]    mek02 - Requires working GNU Fortran, GNU Make, and NetCDF-Fortran.\n'
fi
if [ "$MPI_COMBINED_READY" = yes ]; then
    printf '  [READY] MPI/OpenMP Hybrid - 2 ranks x 2 threads passed.\n'
else
    printf '  [--]    MPI/OpenMP Hybrid - %s\n' "$MPI_COMBINED_INFO"
fi
printf '  These labels describe compiler/library readiness only.\n'

MEK01_DATA=yes
for file in \
    map/mekong_15min/params.nml map/mekong_15min/nextxy.nc \
    map/mekong_15min/ctmare.nc map/mekong_15min/elevtn.nc \
    map/mekong_15min/nxtdst.nc map/mekong_15min/rivlen.nc \
    map/mekong_15min/fldhgt.nc map/mekong_15min/rivwth_merit.nc \
    map/mekong_15min/rivhgt.nc map/mekong_15min/rivman.nc \
    map/mekong_15min/diminfo_repo-mek_1deg.nml \
    map/mekong_15min/inpmat_repo-mek_1deg.nc \
    inp/repo-mek_1deg_bin/runoff/Roff____200001.one \
    inp/repo-mek_1deg_bin/runoff/Roff____200002.one; do
    if [ ! -f "$SCRIPT_DIR/$file" ]; then
        MEK01_DATA=no
    fi
done
if [ ! -f "$SCRIPT_DIR/map/mekong_15min/bifprm.csv" ]; then
    MEK01_DATA=no
fi

MEK02_DATA=yes
for file in \
    map/mekong_15min/params.nml map/mekong_15min/diminfo_repo-mek_1deg.nml \
    map/mekong_15min/inpmat_repo-mek_1deg.nc \
    map/mekong_15min/nextxy.nc \
    map/mekong_15min/ctmare.nc map/mekong_15min/elevtn.nc \
    map/mekong_15min/nxtdst.nc map/mekong_15min/rivlen.nc \
    map/mekong_15min/fldhgt.nc map/mekong_15min/rivwth_merit.nc \
    map/mekong_15min/rivhgt.nc map/mekong_15min/rivman.nc \
    map/mekong_15min/bifprm.nc \
    inp/repo-mek_1deg/runoff2000.nc inp/repo-mek_1deg/runoff2001.nc; do
    if [ ! -f "$SCRIPT_DIR/$file" ]; then
        MEK02_DATA=no
    fi
done
printf '\nMekong sample inputs:\n'
if [ "$MEK01_DATA" = yes ]; then
    printf '  [OK] mek01 Binary inputs found.\n'
else
    printf '  [--] mek01 inputs are incomplete in this checkout.\n'
fi
if [ "$MEK02_DATA" = yes ]; then
    printf '  [OK] mek02 NetCDF and Binary inputs found.\n'
else
    printf '  [--] mek02 inputs are incomplete in this checkout.\n'
fi

recommendations_needed=no
if [ "$MAKE_READY" != yes ] || [ "$GFORTRAN_READY" != yes ]; then
    recommendations_needed=yes
fi
if [ "$NETCDF_READY" != yes ] || [ "$OPENMP_READY" != yes ]; then
    recommendations_needed=yes
fi
if [ "$recommendations_needed" = yes ]; then
    printf '\nRecommended installation guidance (nothing will be installed automatically):\n'
    case "$OS_NAME:$PACKAGE_MANAGER" in
        Darwin:Homebrew)
            if [ "$GFORTRAN_READY" != yes ] || [ "$NETCDF_READY" != yes ] || \
               [ "$OPENMP_READY" != yes ]; then
                printf '  brew install gcc netcdf-fortran\n'
            fi
            if [ "$MAKE_READY" != yes ]; then
                printf '  brew install make\n'
            fi
            ;;
        Darwin:*)
            printf '  Install Homebrew from https://brew.sh, then run: brew install gcc netcdf-fortran\n'
            printf '  Install Apple command-line tools for make: xcode-select --install\n'
            ;;
        Linux:APT)
            if [ -n "${MODULEPATH:-}" ]; then
                printf '  HPC modules detected: check module avail and site-supported compiler/NetCDF modules first.\n'
            fi
            if [ "$NETCDF_READY" = yes ]; then
                printf '  sudo apt install gfortran make\n'
            else
                printf '  sudo apt install gfortran make libnetcdff-dev\n'
            fi
            ;;
        Linux:DNF|Linux:YUM)
            printf '  Install GNU Fortran, GNU Make, and NetCDF-Fortran development packages\n'
            printf '  from enabled repositories; package names vary by distribution.\n'
            printf '  On Rocky/RHEL or HPC, check site repositories and environment modules first.\n'
            ;;
        Linux:*)
            printf '  Install GNU Fortran, GNU Make, and (for mek02) NetCDF-Fortran.\n'
            if [ -n "${MODULEPATH:-}" ]; then
                printf '  HPC modules detected: try module avail and load the site-supported toolchain.\n'
            fi
            ;;
    esac
fi
if [ "$NATIVE_WINDOWS" = yes ]; then
    printf '\nWindows users: use WSL2 with Ubuntu for this build workflow:\n'
    printf '  https://learn.microsoft.com/windows/wsl/install\n'
fi
if [ "$MPI_READY" != yes ]; then
    case "$OS_NAME:$PACKAGE_MANAGER" in
        Darwin:Homebrew) printf 'If MPI is needed: brew install open-mpi\n' ;;
        Darwin:*) printf 'If MPI is needed: install Homebrew, then brew install open-mpi\n' ;;
        Linux:APT) printf 'If MPI is needed: sudo apt install openmpi-bin libopenmpi-dev\n' ;;
        *) printf 'If MPI is needed: use the MPI package or environment module supported by your system.\n' ;;
    esac
fi

if [ "$GFORTRAN_READY" != yes ] || [ "$MAKE_READY" != yes ]; then
    printf '\n[ERROR] Basic Fortran build requirements are not ready; no Mkinclude was generated.\n' >&2
    exit 1
fi
if [ "$NATIVE_WINDOWS" = yes ]; then
    printf '\n[ERROR] Native Windows shells are not a supported build environment; use WSL2.\n' >&2
    exit 1
fi

if [ "$NETCDF_READY" != yes ]; then
    printf '\n[ERROR] Working NetCDF-Fortran is required for the standard v5 configuration.\n' >&2
    printf 'Install NetCDF-Fortran, ensure nf-config is on PATH, and rerun this script.\n' >&2
    printf 'No configuration was generated; existing files were left unchanged.\n' >&2
    exit 1
fi

printf '\nRecommended configuration:\n'
OMP_CONFIG="OpenMP unavailable"
if [ "$OPENMP_READY" = yes ]; then
    OMP_CONFIG="OpenMP enabled"
fi
printf '  Compiler: GNU Fortran (%s)\n' "$OMP_CONFIG"
if [ "$NETCDF_READY" = yes ]; then
    printf '  NetCDF: Enabled (NF90_DOUBLE read/write test passed)\n'
else
    printf '  NetCDF: Required for the standard v5 configuration; check failed\n'
fi
if [ "$MPI_COMBINED_READY" = yes ]; then
    printf '  MPI/OpenMP Hybrid: Recommended where MPI is available (2 ranks x 2 threads smoke-tested)\n'
else
    printf '  MPI/OpenMP Hybrid: Not verified; non-MPI GNU Fortran/OpenMP remains available\n'
fi
printf '  Precision: SinglePrec_CMF, matching standard GNU templates\n'

if [ ! -t 0 ] || [ ! -t 1 ]; then
    SETUP_SUMMARY_READY=yes
    printf '\nNo interactive terminal detected; diagnostics only. Local configuration files were not changed.\n'
    exit 0
fi
SETUP_SUMMARY_READY=yes

# Save only a launcher configuration that passed the shared 2 x 2 smoke test.
MPI_SAVE_LAUNCHER=no
if [ -n "$MPI_SUCCESS_CONFIG" ]; then
    if [ "$MPI_SUCCESS_CONFIG" = "$MPI_ACTIVE_LAUNCHER_CONFIG" ]; then
        if [ "${MPI_DETECTED_READY:-no}" = yes ]; then
            printf '\nExisting and detected Launcher configurations both passed.\n'
            printf 'Keep the existing file [Y] or update from the detected configuration [u]? '
            IFS= read -r answer || answer=""
            case "$answer" in
                U|u) MPI_SUCCESS_CONFIG=$MPI_DETECTED_CONFIG; MPI_SAVE_LAUNCHER=yes ;;
                *) printf 'Existing Launcher configuration was preserved.\n' ;;
            esac
        else
            printf '\n[SUCCESS] Existing config/Launcher passed the shared Hybrid smoke test; it was preserved.\n'
        fi
    else
        if [ -e "$MPI_ACTIVE_LAUNCHER_CONFIG" ]; then
            printf '\nThe detected Launcher candidate passed; the existing config/Launcher did not.\n'
            printf 'Replace the existing Launcher configuration with the tested candidate? [y/N]: '
        else
            printf '\nSave the tested MPI Launcher configuration to config/Launcher? [y/N]: '
        fi
        IFS= read -r answer || answer=""
        case "$answer" in Y|y|YES|yes|Yes) MPI_SAVE_LAUNCHER=yes ;; esac
    fi
fi

if [ "$MPI_SAVE_LAUNCHER" = yes ]; then
    if [ -e "$MPI_ACTIVE_LAUNCHER_CONFIG" ]; then
        LAUNCHER_BACKUP=$(mktemp "$MPI_ACTIVE_LAUNCHER_CONFIG.bak.XXXXXX") || {
            printf '[ERROR] Could not back up the existing Launcher configuration.\n' >&2; exit 1;
        }
        cp -p "$MPI_ACTIVE_LAUNCHER_CONFIG" "$LAUNCHER_BACKUP" || {
            rm -f "$LAUNCHER_BACKUP"; printf '[ERROR] Launcher backup failed.\n' >&2; exit 1;
        }
        printf '[INFO] Previous Launcher configuration backed up: %s\n' "$LAUNCHER_BACKUP"
    fi
    LAUNCHER_STAGED_CONFIG=$(mktemp "$SCRIPT_DIR/config/.Launcher.XXXXXX") || {
        printf '[ERROR] Could not stage config/Launcher.\n' >&2; exit 1;
    }
    if cp "$MPI_SUCCESS_CONFIG" "$LAUNCHER_STAGED_CONFIG" && \
       chmod 644 "$LAUNCHER_STAGED_CONFIG" && \
       mv -f "$LAUNCHER_STAGED_CONFIG" "$MPI_ACTIVE_LAUNCHER_CONFIG"; then
        LAUNCHER_STAGED_CONFIG=""
        printf '[SUCCESS] Tested Launcher configuration saved: %s\n' "$MPI_ACTIVE_LAUNCHER_CONFIG"
    else
        printf '[ERROR] Could not save config/Launcher.\n' >&2; exit 1
    fi
fi

TARGET_CONFIG="$SCRIPT_DIR/Mkinclude"
ACTIVE_CONFIG="$SCRIPT_DIR/config/Mkinclude"
printf '\nConfiguration files:\n'
printf '  Generated candidate: %s\n' "$TARGET_CONFIG"
printf '  Active build configuration: %s\n' "$ACTIVE_CONFIG"
printf 'Generating the candidate alone does NOT update the active configuration.\n'
printf 'Activation is a separate, explicit confirmation below.\n'

# Offer an independent MPI candidate; the normal Mkinclude remains untouched.
if [ "$MPI_COMBINED_READY" = yes ]; then
    MPI_TARGET_CONFIG="$SCRIPT_DIR/Mkinclude_mpi"
    MPI_ACTIVE_CONFIG="$SCRIPT_DIR/config/Mkinclude_mpi"
    printf '\nMPI candidate configuration: %s\n' "$MPI_TARGET_CONFIG"
    printf 'Independent MPI build configuration: %s\n' "$MPI_ACTIVE_CONFIG"
    printf 'Generate candidate ./Mkinclude_mpi? [y/N]: '
    IFS= read -r answer || answer=""
    case "$answer" in
        Y|y|YES|yes|Yes)
            if [ -e "$MPI_TARGET_CONFIG" ]; then
                printf 'Overwrite generated candidate %s? [y/N]: ' "$MPI_TARGET_CONFIG"
                IFS= read -r answer || answer=""
                case "$answer" in Y|y|YES|yes|Yes) ;; *) answer=no ;; esac
            fi
            if [ "$answer" != no ]; then
                STAGED_CONFIG=$(mktemp "$SCRIPT_DIR/.Mkinclude_mpi.XXXXXX") || {
                    printf '[ERROR] Could not stage MPI configuration.\n' >&2
                    exit 1
                }
                {
                    printf '# Local MPI build configuration; generated by s01-setup_fortran.sh.\n'
                    printf 'MPIFC = %s\n' "$MPI_WRAPPER"
                    printf 'FC = $(MPIFC)\nFCMP = $(MPIFC) -fopenmp\n'
                    printf 'FFLAGS = -O3 -Wall -cpp -ffree-line-length-none -fimplicit-none -ftree-vectorize\nLFLAGS =\n'
                    printf 'NF_CONFIG ?= %s\nNC_CONFIG ?= %s\n' "$NF_CONFIG_PATH" "$NC_CONFIG_PATH"
                    printf 'NETCDF_RPATHS ?= %s\n' "$NETCDF_RPATHS"
                    cat <<'EOF'
NF_FFLAGS ?= $(shell "$(NF_CONFIG)" --fflags 2>/dev/null)
NF_FLIBS ?= $(shell "$(NF_CONFIG)" --flibs 2>/dev/null)
NC_LIBS ?= $(shell "$(NC_CONFIG)" --libs 2>/dev/null | sed 's/-lnetcdf//g')
INC ?= $(NF_FFLAGS)
LIB ?= $(NF_FLIBS) $(NC_LIBS) $(NETCDF_RPATHS)
DMPI = -DUseMPI_CMF
DCDF = -DUseCDF_CMF
DSINGLE = -DSinglePrec_CMF
CFLAGS = $(DMPI) $(DCDF) $(DSINGLE)
EOF
                } > "$STAGED_CONFIG"
                chmod 644 "$STAGED_CONFIG"
                mv -f "$STAGED_CONFIG" "$MPI_TARGET_CONFIG"
                STAGED_CONFIG=""
                printf '[SUCCESS] Generated MPI candidate: %s\n' "$MPI_TARGET_CONFIG"
                if [ -e "$MPI_ACTIVE_CONFIG" ]; then
                    printf 'Active MPI configuration exists: %s\n' "$MPI_ACTIVE_CONFIG"
                    printf 'Activate the generated candidate over it? [y/N]: '
                else
                    printf 'Activate the MPI candidate at %s? [y/N]: ' "$MPI_ACTIVE_CONFIG"
                fi
                IFS= read -r answer || answer=""
                case "$answer" in
                    Y|y|YES|yes|Yes)
                        if [ -e "$MPI_ACTIVE_CONFIG" ]; then
                            BACKUP_CONFIG=$(mktemp "$MPI_ACTIVE_CONFIG.bak.XXXXXX") || {
                                printf '[ERROR] Could not create MPI configuration backup.\n' >&2; exit 1;
                            }
                            cp -p "$MPI_ACTIVE_CONFIG" "$BACKUP_CONFIG"
                            printf '[INFO] Previous MPI configuration backed up: %s\n' "$BACKUP_CONFIG"
                        fi
                        ACTIVE_STAGED_CONFIG=$(mktemp "$SCRIPT_DIR/config/.Mkinclude_mpi.XXXXXX") || {
                            printf '[ERROR] Could not stage active MPI configuration.\n' >&2; exit 1;
                        }
                        cp "$MPI_TARGET_CONFIG" "$ACTIVE_STAGED_CONFIG"
                        chmod 644 "$ACTIVE_STAGED_CONFIG"
                        mv -f "$ACTIVE_STAGED_CONFIG" "$MPI_ACTIVE_CONFIG"
                        ACTIVE_STAGED_CONFIG=""
                        printf '[SUCCESS] MPI build configuration updated: %s\n' "$MPI_ACTIVE_CONFIG"
                        ;;
                    *) printf 'Active MPI configuration unchanged.\n' ;;
                esac
            else
                printf 'Existing MPI candidate kept unchanged.\n'
            fi
            ;;
        *) printf 'No MPI candidate configuration was written.\n' ;;
    esac
else
    printf '\n[INFO] MPI configuration generation skipped: %s.\n' "$MPI_COMBINED_INFO"
fi

printf '\nGenerate candidate ./Mkinclude? [y/N]: '
IFS= read -r answer || answer=""
case "$answer" in
    Y|y|YES|yes|Yes) ;;
    *) printf 'No configuration file was written.\n'; exit 0 ;;
esac

if [ -e "$TARGET_CONFIG" ]; then
    printf 'Overwrite generated candidate %s? [y/N]: ' "$TARGET_CONFIG"
    IFS= read -r answer || answer=""
    case "$answer" in
        Y|y|YES|yes|Yes) ;;
        *) printf 'Existing ./Mkinclude was kept unchanged.\n'; exit 0 ;;
    esac
fi

STAGED_CONFIG=$(mktemp "$SCRIPT_DIR/.Mkinclude.XXXXXX") || {
    printf '[ERROR] Could not create a temporary configuration file.\n' >&2
    exit 1
}
write_recommended_config() {
    cat <<'EOF'
# Recommended CaMa-Flood v5 configuration for GNU Fortran on macOS/Linux.
# Review this machine-specific staging file before activating it in config/.
FC = gfortran
EOF
    if [ "$OPENMP_READY" = yes ]; then
        printf 'FCMP = gfortran -fopenmp\n'
    else
        printf 'FCMP = gfortran\n'
    fi
    cat <<'EOF'
FFLAGS = -O3 -Wall -cpp -ffree-line-length-none -fimplicit-none -ftree-vectorize
LFLAGS =

# Keep the tested NetCDF pair when a Python environment changes PATH.
EOF
    printf 'NF_CONFIG ?= %s\n' "$NF_CONFIG_PATH"
    printf 'NC_CONFIG ?= %s\n' "$NC_CONFIG_PATH"
    printf 'NETCDF_RPATHS ?= %s\n' "$NETCDF_RPATHS"
    cat <<'EOF'
NF_FFLAGS ?= $(shell "$(NF_CONFIG)" --fflags 2>/dev/null)
NF_FLIBS ?= $(shell "$(NF_CONFIG)" --flibs 2>/dev/null)
NC_LIBS ?= $(shell "$(NC_CONFIG)" --libs 2>/dev/null | sed 's/-lnetcdf//g')
INC ?= $(NF_FFLAGS)
LIB ?= $(NF_FLIBS) $(NC_LIBS) $(NETCDF_RPATHS)

# Preprocessing options
# DMPI=-DUseMPI_CMF        : activate MPI parallelization
# DCDF=-DUseCDF_CMF        : activate NetCDF input/output
# DSINGLE=-DSinglePrec_CMF : activate Single Precision Mode
# DHEATLINK=-Dheatlink     : activate river water temperature calculation
#DMPI = -DUseMPI_CMF
DCDF = -DUseCDF_CMF
DSINGLE = -DSinglePrec_CMF
#DHEATLINK=-Dheatlink
CFLAGS = $(DMPI) $(DCDF) $(DSINGLE) $(DHEATLINK)
EOF
    :
}

if write_recommended_config > "$STAGED_CONFIG"; then
    :
else
    printf '[ERROR] Could not write the recommended configuration.\n' >&2
    exit 1
fi
chmod 644 "$STAGED_CONFIG"
mv -f "$STAGED_CONFIG" "$TARGET_CONFIG" || {
    printf '[ERROR] Could not install ./Mkinclude.\n' >&2
    exit 1
}
STAGED_CONFIG=""

printf '\n[SUCCESS] Generated candidate: %s\n' "$TARGET_CONFIG"
printf 'The candidate is not used by builds until activated as %s.\n' "$ACTIVE_CONFIG"

if [ -e "$ACTIVE_CONFIG" ] || [ -L "$ACTIVE_CONFIG" ]; then
    if cmp -s "$ACTIVE_CONFIG" "$TARGET_CONFIG"; then
        printf '[INFO] Active configuration already matches the generated candidate.\n'
        exit 0
    else
        COMPARE_STATUS=$?
        if [ "$COMPARE_STATUS" -ne 1 ]; then
            printf '[ERROR] Could not compare active configuration: %s\n' "$ACTIVE_CONFIG" >&2
            exit 1
        fi
    fi
    printf '\n[INFO] The active configuration differs from the generated candidate.\n'
    printf 'Overwrite active build configuration: %s\n' "$ACTIVE_CONFIG"
else
    printf '\nCreate active build configuration: %s\n' "$ACTIVE_CONFIG"
fi
printf 'Activate the generated candidate at this path? [y/N]: '
IFS= read -r answer || answer=""
case "$answer" in
    Y|y|YES|yes|Yes) ;;
    *) exit 0 ;;
esac

if [ -e "$ACTIVE_CONFIG" ]; then
    # mktemp chooses a unique backup name; never replace an earlier backup.
    BACKUP_CONFIG=$(mktemp "$ACTIVE_CONFIG.bak.XXXXXX") || {
        printf '[ERROR] Could not create a backup; active configuration was not updated.\n' >&2
        exit 1
    }
    if cp -p "$ACTIVE_CONFIG" "$BACKUP_CONFIG"; then
        printf '[INFO] Previous configuration backed up: %s\n' "$BACKUP_CONFIG"
    else
        rm -f "$BACKUP_CONFIG"
        printf '[ERROR] Backup failed; active configuration was not updated.\n' >&2
        exit 1
    fi
fi

# Stage beside the active file, then rename it to avoid a partial update.
# Renaming also replaces a symlink itself rather than changing its target.
ACTIVE_STAGED_CONFIG=$(mktemp "$SCRIPT_DIR/config/.Mkinclude.XXXXXX") || {
    printf '[ERROR] Could not stage the active configuration update.\n' >&2
    exit 1
}
if cp "$TARGET_CONFIG" "$ACTIVE_STAGED_CONFIG" && \
   chmod 644 "$ACTIVE_STAGED_CONFIG" && \
   mv -f "$ACTIVE_STAGED_CONFIG" "$ACTIVE_CONFIG"; then
    ACTIVE_STAGED_CONFIG=""
    ACTIVE_UPDATED=yes
else
    printf '[ERROR] Active configuration update failed.\n' >&2
    exit 1
fi
printf '\n[SUCCESS] Active build configuration updated: %s\n' "$ACTIVE_CONFIG"
printf 'Recompile the model and any affected tools to use this configuration.\n'
printf 'Existing executables are not changed by updating Mkinclude.\n'
