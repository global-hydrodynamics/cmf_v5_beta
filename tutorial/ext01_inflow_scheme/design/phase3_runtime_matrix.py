#!/usr/bin/env python3
"""Run the focused CSV/NetCDF × SEQ/YEAR/MON/DAY runtime comparison.

This developer check reads the retained two-year Tutorial CSV, prepares only a
four-day year-boundary slice in a temporary directory, runs eight short model
cases, and requires exact outflw/runoff agreement with the CSV/SEQ case.
"""

from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
import tempfile
from datetime import datetime
from pathlib import Path

import numpy as np
from netCDF4 import Dataset

REPO_ROOT = Path(__file__).resolve().parents[3]
TOOLS_DIR = REPO_ROOT / "inflow" / "tools"
sys.path.insert(0, str(TOOLS_DIR))

from inflow_dataset_common import (  # noqa: E402
    expected_times,
    read_csv_partitions,
    read_points,
    validate_values,
    write_csv_partitions,
    write_netcdf_partitions,
)


START = datetime(2000, 12, 30)
END = datetime(2001, 1, 3)
INTERVAL_HOURS = 24


def write_namelist(run_dir: Path, data_dir: Path, fmt: str, partition: str) -> None:
    """Write the fixed Mekong test configuration with only input format varied."""
    map_dir = REPO_ROOT / "map" / "mekong_15min"
    overlay = REPO_ROOT / "tutorial" / "ext01_inflow_scheme" / "map" / "vientiane_ubon"
    runoff_dir = REPO_ROOT / "inp" / "repo-mek_1deg"
    point_path = REPO_ROOT / "tutorial" / "ext01_inflow_scheme" / "inflow" / "vientiane_ubon" / "inflow_points.csv"
    lines = [
        "&NRUNVER", "LKINE=.FALSE.", "LFPLAIN=.TRUE.", "LPTHOUT=.TRUE.",
        "LDAMOUT=.FALSE.", "LSLPMIX=.FALSE.", "LADPSTP=.TRUE.",
        "LRESTART=.FALSE.", "LLEAPYR=.TRUE.", "LUPSINF=.TRUE.", "/",
        "&NDIMTIME", f'CDIMINFO="{map_dir / "diminfo_repo-mek_1deg.nml"}"',
        "DT=600", "IFRQ_INP=24", "/",
        "&NPARAM", "PMANRIV=0.03D0", "PMANFLD=0.10D0", "PDSTMTH=10000.D0",
        "PCADP=0.7D0", "/",
        "&NSIMTIME", "SYEAR=2000", "SMON=12", "SDAY=30", "SHOUR=0",
        "EYEAR=2001", "EMON=1", "EDAY=3", "EHOUR=0", "/",
        "&NMAP", "LMAPCDF=.FALSE.", f'CNEXTXY="{overlay / "nextxy_inflow.nc"}"',
        f'CGRAREA="{map_dir / "ctmare.nc"}"', f'CELEVTN="{map_dir / "elevtn.nc"}"',
        f'CNXTDST="{map_dir / "nxtdst.nc"}"', f'CRIVLEN="{map_dir / "rivlen.nc"}"',
        f'CFLDHGT="{map_dir / "fldhgt.nc"}"', f'CRIVWTH="{map_dir / "rivwth_merit.nc"}"',
        f'CRIVHGT="{map_dir / "rivhgt.nc"}"', f'CRIVMAN="{map_dir / "rivman.nc"}"',
        f'CPTHOUT="{map_dir / "bifprm.nc"}"', "/",
        "&NRESTART", 'CRESTSTO="NONE"', 'CRESTDIR="./"', 'CVNREST="restart"',
        "LRESTCDF=.TRUE.", "IFRQ_RST=0", "/",
        "&NFORCE", "LINPCDF=.TRUE.", 'CROFFREQ="YEAR"', "LINTERP=.TRUE.",
        "LITRPCDF=.TRUE.", f'CINPMAT="{map_dir / "inpmat_repo-mek_1deg.nc"}"',
        'CVNTIME="time"', 'CVNROF="runoff"', f'CROFDIR="{runoff_dir}"',
        'CROFPRE="runoff"', 'CROFSUF=".nc"', "DROFUNIT=86400000", "/",
        "&NOUTPUT", f'CMF_BASE="{REPO_ROOT}"', 'COUTVAR_TABLE=""',
        'COUTDIR="./"', 'CVARSOUT="outflw,runoff"',
        f'COUTTAG="phase3_{fmt.lower()}_{partition.lower()}"',
        "LOUTCDF=.TRUE.", "IFRQ_OUT=1", "/",
        "&NUPSINF", f'CINFFMT="{fmt}"', f'CINFREQ="{partition}"',
        f'IFRQ_INF={INTERVAL_HOURS}', f'CINFDIR="{data_dir}"',
        f'CINFPOINT="{point_path}"', 'CINFPRE="inflow"',
        f'CINFSUF=".{"csv" if fmt == "CSV" else "nc"}"', "/",
    ]
    (run_dir / "input_cmf.nam").write_text("\n".join(lines) + "\n", encoding="utf-8")


def read_output(path: Path, variable: str) -> np.ma.MaskedArray:
    with Dataset(path) as source:
        return np.ma.asarray(source.variables[variable][:]).copy()


def require_input_rejection(model: Path, root: Path, label: str, data_dir: Path, message: str) -> None:
    """Check one intentionally invalid NetCDF dataset fails at its contract check."""
    run_dir = root / "invalid_runs" / label
    run_dir.mkdir(parents=True)
    shutil.copy2(model, run_dir / "MAIN_cmf")
    write_namelist(run_dir, data_dir, "NC", "SEQ")
    with (run_dir / "console.log").open("w", encoding="utf-8") as log:
        result = subprocess.run(
            ["./MAIN_cmf"], cwd=run_dir, stdout=log,
            stderr=subprocess.STDOUT, check=False,
        )
    output = (run_dir / "console.log").read_text(encoding="utf-8", errors="replace")
    log_path = run_dir / "log_CaMa.txt"
    if log_path.is_file():
        output += log_path.read_text(encoding="utf-8", errors="replace")
    if result.returncode == 0 or message not in output:
        raise AssertionError(
            f"{label}: expected rejection containing {message!r}; "
            f"exit={result.returncode}; output={output[-1000:]}"
        )
    print(f"NC/{label}: rejected with the expected diagnostic")


def run_reference_case(model: Path, data_dir: Path, root: Path) -> dict[str, np.ma.MaskedArray]:
    """Run the CSV/SEQ case with a supplied reference executable."""
    run_dir = root / "reference_run"
    run_dir.mkdir(parents=True)
    shutil.copy2(model, run_dir / "MAIN_cmf")
    write_namelist(run_dir, data_dir, "CSV", "SEQ")
    with (run_dir / "console.log").open("w", encoding="utf-8") as log:
        subprocess.run(["./MAIN_cmf"], cwd=run_dir, stdout=log, stderr=subprocess.STDOUT, check=True)
    return {
        variable: read_output(
            run_dir / f"o_{variable}phase3_csv_seq.nc", variable
        )
        for variable in ("outflw", "runoff")
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--reference-model",
        type=Path,
        help="optional pre-change MAIN_cmf executable for direct CSV/SEQ comparison",
    )
    args = parser.parse_args()
    points_path = REPO_ROOT / "tutorial" / "ext01_inflow_scheme" / "inflow" / "vientiane_ubon" / "inflow_points.csv"
    source_dir = points_path.parent
    model = REPO_ROOT / "src_main" / "MAIN_cmf"
    expected = expected_times(START, END, INTERVAL_HOURS)
    points = read_points(points_path)
    full_period = expected_times(datetime(2000, 1, 1), datetime(2002, 1, 1), INTERVAL_HOURS)
    full_times, full_values = read_csv_partitions(source_dir, points, "SEQ", full_period)
    validate_values(full_times, full_values, full_period, INTERVAL_HOURS)
    selected = [index for index, timestamp in enumerate(full_times) if START <= timestamp < END]
    times = [full_times[index] for index in selected]
    values = full_values[selected]
    validate_values(times, values, expected, INTERVAL_HOURS)

    if not model.is_file():
        raise FileNotFoundError(f"build the model first: {model}")
    if args.reference_model is not None and not args.reference_model.is_file():
        raise FileNotFoundError(f"reference model not found: {args.reference_model}")
    with tempfile.TemporaryDirectory(prefix="cmf-upsinf-phase3-") as temporary:
        root = Path(temporary)
        datasets = root / "datasets"
        baseline_outputs: dict[str, np.ma.MaskedArray] = {}
        for fmt in ("CSV", "NC"):
            for partition in ("SEQ", "YEAR", "MON", "DAY"):
                data_dir = datasets / f"{fmt}_{partition}"
                data_dir.mkdir(parents=True)
                if fmt == "CSV":
                    shutil.copy2(points_path, data_dir / points_path.name)
                    write_csv_partitions(data_dir, points, partition, times, values)
                else:
                    write_netcdf_partitions(
                        data_dir, points, partition, times, values, INTERVAL_HOURS,
                        START, "Phase 3 focused runtime matrix",
                    )

                run_dir = root / "runs" / f"{fmt}_{partition}"
                run_dir.mkdir(parents=True)
                shutil.copy2(model, run_dir / "MAIN_cmf")
                write_namelist(run_dir, data_dir, fmt, partition)
                with (run_dir / "console.log").open("w", encoding="utf-8") as log:
                    subprocess.run(
                        ["./MAIN_cmf"], cwd=run_dir, stdout=log,
                        stderr=subprocess.STDOUT, check=True,
                    )
                for variable in ("outflw", "runoff"):
                    result = read_output(run_dir / f"o_{variable}phase3_{fmt.lower()}_{partition.lower()}.nc", variable)
                    if fmt == "CSV" and partition == "SEQ":
                        baseline_outputs[variable] = result
                    elif not np.ma.allequal(baseline_outputs[variable], result):
                        raise AssertionError(f"{fmt}/{partition} {variable} differs from CSV/SEQ")
                print(f"{fmt}/{partition}: exact outflw/runoff match")

        if args.reference_model is not None:
            reference_outputs = run_reference_case(
                args.reference_model, datasets / "CSV_SEQ", root
            )
            for variable, reference in reference_outputs.items():
                if not np.ma.allequal(baseline_outputs[variable], reference):
                    raise AssertionError(f"current and reference {variable} differ")
            print("Current/reference CSV/SEQ: exact outflw/runoff match")

        for label, message in (
            ("bad_units", "NetCDF inflow units must represent m3/s"),
            ("missing_value", "NetCDF inflow contains its missing_value"),
        ):
            invalid_data = datasets / label
            shutil.copytree(datasets / "NC_SEQ", invalid_data)
            with Dataset(invalid_data / "inflow.nc", "r+") as source:
                inflow = source.variables["inflow"]
                if label == "bad_units":
                    inflow.units = "kg/s"
                else:
                    inflow.missing_value = np.float32(12345.0)
                    inflow[0, 0] = np.float32(12345.0)
            require_input_rejection(model, root, label, invalid_data, message)
    print("All eight Phase 3 format/partition comparisons passed.")


if __name__ == "__main__":
    main()
