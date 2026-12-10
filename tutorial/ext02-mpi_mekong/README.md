# ext02 — MPI/OpenMP Parallelization with the Mekong Sample

This Extension Tutorial is for users who have completed [Tutorial01](../tutorial01-get_started/README.md) and know how to build and run CaMa-Flood. It uses a small Mekong 15-minute domain to explore the existing basin-based MPI option and compare OpenMP, MPI, and hybrid execution. It is an instructional example, **not an HPC benchmark**.

The workflow has two parts: prepare Tutorial-owned MPI region maps, then run four otherwise matched configurations and compare their recorded wall time. The MPI code and scientific algorithms are not changed here.

![Conceptual comparison of the four parallel layouts](sample_figure/concept01-parallel_configuration.svg)

*Concept Figure 01. OMP1 uses one process and one thread; the other three layouts use four total workers. This schematic explains configurations and is not a model result.*

## 1. What the configurations mean

OpenMP runs multiple threads within one process and shares that process's memory. MPI runs separate processes (ranks) that communicate with each other. A hybrid run combines MPI ranks with OpenMP threads within each rank. In these experiments, the MPI rank count must equal the number of regions in the selected MPI map; OpenMP thread count is **per process**.

| Experiment | MPI ranks | OpenMP threads per process | Total workers | MPI region map |
| --- | ---: | ---: | ---: | --- |
| OMP1 | disabled | 1 | 1 | none |
| OMP4 | disabled | 4 | 4 | none |
| MPI2-OMP2 | 2 | 2 | 4 | `mpireg-2.nc` |
| MPI4-OMP1 | 4 | 1 | 4 | `mpireg-4.nc` |

OMP1 is the timing reference. Comparing the three four-worker layouts helps illustrate how the same small domain behaves under different parallel layouts. It does not guarantee equal work per worker or equal scientific routing: the MPI partition can omit bifurcation paths that are not active in a process-local model vector.

## 2. Prepare a local build and MPI launcher

The model needs GNU Fortran, GNU Make, OpenMP, and NetCDF-Fortran. The MPI runs additionally need an MPI Fortran wrapper backed by GNU Fortran and a compatible launcher. Python 3.10 or later with the repository's plotting and map-tool packages is used for map preparation and figures.

From the repository root, configure `CMF_V50_ROOT`. Then open a new terminal so the updated shell startup file is read, return to the repository root, and establish the root variable used throughout this guide:

```bash
cd /path/to/cmf_v5_beta
bash s00-configure_cama_root.sh
# Open a new terminal, then:
cd /path/to/cmf_v5_beta
pwd
cmf_root="$(pwd -P)"
export CMF_V50_ROOT="${cmf_root}"
bash s01-setup_fortran.sh
```

`s01-setup_fortran.sh` checks compiler and library support, attempts a 2-rank × 2-thread MPI/OpenMP smoke test when the required components and four CPUs are available, and then offers local build and launcher configurations. Review each prompt. `config/Mkinclude` and `config/Mkinclude_mpi` are separate machine-specific build configurations; generating a candidate does not activate it. `config/Launcher` is also local and machine-specific. Save a launcher only after its smoke test passes. The MPI experiment scripts call the shared `cmf_launch` helper, which reads this file.

The map and figure scripts also need Python packages (including NumPy, netCDF4, and Matplotlib). The repository `.venv` is recommended; from the repository root, run `./s02-python_setup.sh`, then `./s03-activate_cmf_pyenv.sh`. Review their prompts before accepting local changes; see the [Python environment guide](../../docs/python_environment.md) for the setup and activation details. In the new terminal, return to the repository root, re-establish the session variables, and activate with `cmfpy`:

```bash
cd /path/to/cmf_v5_beta
cmf_root="$(pwd -P)"
export CMF_V50_ROOT="${cmf_root}"
cmfpy
```

A user-managed Conda, shared, or site Python environment is also suitable if the required packages are available. When using a virtual environment without activating it, pass its interpreter through `PYTHON_CMD` to the map/figure shell scripts.

Build the non-MPI and MPI executables using their separate configurations:

```bash
cd "${cmf_root}"
make -C src_main all
make -C src_main/mpi clean all
```

The ordinary build creates `src_main/MAIN_cmf`; the MPI build creates `src_main/mpi/MAIN_cmf_mpi`. The MPI build uses `config/Mkinclude_mpi` and does not replace the ordinary configuration. If setup cannot verify MPI/OpenMP, the ordinary build remains available, but the MPI experiments in this Tutorial cannot be run until the local MPI toolchain and launcher are configured.

On the macOS arm64 workstation used for the recorded validation, the setup smoke test passed with two MPI ranks, two OpenMP threads per rank, MPI collectives, and a NetCDF-Fortran read/write check. Linux, WSL, and HPC launcher configurations have not been validated for this Tutorial. HPC users should use the compiler, NetCDF, MPI modules, and launcher options supported by their site and run only inside an allocated job.

### Learning Check

- Why are `Mkinclude` and `Mkinclude_mpi` separate?
- In `MPI2-OMP2`, how many processes are launched, and how many OpenMP threads run in each process?
- What must be verified before attempting the MPI GOSH scripts?

## 3. How basin decomposition is prepared

The current MPI implementation assigns whole aggregated basins to MPI regions. Aggregation first joins connected basins along channel bifurcation paths and then considers the remaining overland pathways. The `standard` mode uses a 6% combined-basin threshold, with a 0.1% small-basin exception; it is not a strict upper bound on every resulting basin. The `small_basins` mode uses a 3% threshold with the same exception.

The region tool visits positive aggregated basin IDs in ascending order and assigns each basin to the currently least-loaded region. This approximately balances the **number of river cells** in the map; it does not measure computation time or guarantee balanced runtime load.

![Conceptual basin aggregation and MPI region assignment](sample_figure/concept02-basin_decomposition.svg)

*Concept Figure 02. Basin aggregation precedes region assignment. Main-channel connectivity is retained within the partitions; some inter-region bifurcation pathways can be dropped. This schematic is explanatory, not a data-derived map.*

### Learning Check

- Which basins are eligible to be assigned to different MPI regions?
- Why is an approximate cell-count balance not a guarantee of equal execution time?

## 4. Prepare and inspect the MPI maps

The map workflow reads the shared Mekong `params.nml`, `basin.nc`, `bifprm.csv`, and standard `nextxy.nc` as inputs. It copies the required files into Tutorial-owned `map_work/`, aggregates basins once, and makes two and four region maps from the same aggregated result. The shared base map remains read-only. The retained `bifbsn_mpi.nc` and `bifcol_mpi.nc` are preparation/display products; `mpireg-N.nc` is the process-region map used by the matching N-rank run.

At the repository root, run the map preparation and then the map Figure workflow:

```bash
cd "${cmf_root}"
bash tutorial/ext02-mpi_mekong/s01-mpi_map_setup.sh
bash tutorial/ext02-mpi_mekong/f01-mpi_region_map.sh
```

The map Figure compares original basins, aggregated basins, and both MPI region maps at a common geographic extent. For the existing Mekong sample it reports 414 original basins and 372 aggregated basins. The two-region assignment contains 3,283 river cells in each region. The four-region assignment contains 1,641–1,642 cells per region, out of 6,566 assigned river cells.

The dropped-path diagnostics report 21 of 425 bifurcation paths for `mpireg-2.nc` and 30 of 425 for `mpireg-4.nc`. A path is classified using the maintained diagnostic's process-local vector membership and downstream extension rules. A difference between two region IDs alone is not enough to classify a pathway as dropped. These path counts are **not** fractions of water volume, flood impact, or discharge error.

![Reference Figure 01 — basin aggregation and MPI region maps](sample_figure/f01-mpi_region_map.png)

*Reference Figure 01 is a reviewed output from the existing Mekong map data. The left panels show display-color indices and basin-ID boundaries; the right panels show region assignments, main channels, retained and dropped bifurcation paths, and cell-count balance.*

### Learning Check

- Why does aggregation happen before region assignment?
- Does the 6% threshold guarantee every final basin is at most 6% of the domain? Why not?
- What do the 21 and 30 dropped-path counts tell you, and what do they not measure?

## 5. The matched experiment conditions

All four GOSH scripts use the same 60-day simulation and scientific input conditions. Only the parallel layout and its corresponding region map differ.

| Setting | Value |
| --- | --- |
| Model map | Mekong 15-minute map; standard `nextxy.nc` |
| Period | 2000-01-01 00:00 to 2000-03-01 00:00, end exclusive (60 days) |
| Runoff | `inp/repo-mek_1deg/runoff2000.nc`, annual NetCDF, daily 1° fields, mm day⁻¹ |
| Runoff mapping | `map/mekong_15min/inpmat_repo-mek_1deg.nc` |
| Base timestep | 3,600 seconds; adaptive stepping enabled |
| Bifurcation routing | Enabled |
| Output | Daily NetCDF `outflw` and an end-of-run NetCDF Restart |
| Initial Restart | None |

The annual runoff file covers calendar year 2000, including the leap day; this experiment uses the first 60 daily records. The model writes 60 daily output records labelled 2000-01-02 through 2000-03-01. Those labels reflect the model's daily output timing; the simulation interval itself still ends at the exclusive 2000-03-01 00:00 boundary.

### Learning Check

- Which experiment settings are held constant, and which settings differ by design?
- Why do the 60 output time labels not begin at the simulation start timestamp?

## 6. Run the four configurations

Run each script once, sequentially, from the repository root. Sequential execution avoids running these measurements at the same time on the same machine. Each script creates its own `out/` directory with a generated Namelist, executable copy, standard-output log, model log, timing log, `outflw` file, and Restart.

```bash
cd "${cmf_root}"
bash tutorial/ext02-mpi_mekong/s02-run_OMP1.sh
bash tutorial/ext02-mpi_mekong/s03-run_OMP4.sh
bash tutorial/ext02-mpi_mekong/s04-run_MPI2_OMP2.sh
bash tutorial/ext02-mpi_mekong/s05-run_MPI4_OMP1.sh
```

The run locations are `tutorial/ext02-mpi_mekong/out/omp1/`, `out/omp4/`, `out/mpi2-omp2/`, and `out/mpi4-omp1/`. For MPI runs, confirm that the rank count matches the map: two ranks with `mpireg-2.nc`, and four with `mpireg-4.nc`. The process-local logs and `run_time.log` record the selected configuration and exit status. `run_time.log` is the timing input to the next step; the NetCDF output and Restart are operational outputs, not by themselves evidence of scientific accuracy.

To inspect the outputs after the runs:

```bash
cd "${cmf_root}"
ls -lhF tutorial/ext02-mpi_mekong/out/omp1/
cat tutorial/ext02-mpi_mekong/out/omp1/run_time.log
```

The same file roles appear in each experiment directory. The `*` marker from `ls -F` indicates executable files; filenames and timestamps depend on the local run.

### Learning Check

- Which experiment is the one-worker reference, and which three use four total workers?
- Why must the MPI rank count agree with the region-map count?
- Name two outputs that let you check whether a run completed as configured.

## 7. Summarize and visualize elapsed time

The s06 step reads only the four structured `run_time.log` files. It rejects missing, failed, or invalid measurements and writes one ordered CSV. The f06 step reads that CSV only; it does not rerun simulations or reparse logs.

```bash
cd "${cmf_root}"
bash tutorial/ext02-mpi_mekong/s06-computation_time.sh
bash tutorial/ext02-mpi_mekong/f06-computation_time.sh
cat tutorial/ext02-mpi_mekong/out/analysis/computation_time.csv
```

`elapsed_seconds` is the wall time from the model command's start through exit. It includes launcher/startup, model initialization, calculation, I/O, and shutdown; it excludes preparation such as executable copying and Namelist generation. `speedup` is OMP1 elapsed time divided by the experiment's elapsed time. A value above 1 means the recorded run was faster than OMP1 for this measurement.

The existing one-run results on the recorded macOS workstation are:

| Experiment | Workers | Elapsed time (s) | Speedup vs OMP1 |
| --- | ---: | ---: | ---: |
| OMP1 | 1 | 3.512 | 1.000 |
| OMP4 | 4 | 6.345 | 0.554 |
| MPI2-OMP2 | 4 | 4.560 | 0.770 |
| MPI4-OMP1 | 4 | 1.476 | 2.379 |

![Reference Figure 06 — elapsed time and OMP1-relative speedup](sample_figure/f06-computation_time.png)

*Reference Figure 06 displays the existing 60-day measurements. The elapsed-time and speedup panels use the same experiment order and neutral comparison colors.*

### Learning Check

- Which steps read simulation logs, and which step reads the summary CSV?
- Which parts of the workflow are included in the elapsed time?
- How would you interpret a speedup of 0.554 without claiming a general property of OpenMP?

## 8. Interpretation and limitations

In this recorded run, MPI4-OMP1 had the shortest elapsed time; OMP4 and MPI2-OMP2 took longer than OMP1. Thread synchronization, launcher costs, or other overheads could contribute, but no profiling was done to establish a cause. Run order, hardware, domain size, and the one-shot measurement also affect the result. Do not conclude that MPI is generally faster than OpenMP from this example.

The partition-specific dropped pathways are another reason not to treat this as a pure performance benchmark. The counts reveal a structural difference in the active bifurcation pathways but do not quantify its effect on water exchange or discharge. This Tutorial does not provide a detailed hydrologic comparison among the four outputs. A scientific application should evaluate both runtime and relevant output differences for its own map, partition, and question.

The larger-domain and scalability study is a separate future `large01-mpi_global` Tutorial. It is not part of this Mekong Extension Tutorial.

### Learning Check

- What can this single timing comparison establish for the tested run?
- What evidence would be needed before making a hydrologic or general scaling claim?

## 9. Applying the workflow to another case

For a different map or study, begin by identifying the target map's basin and bifurcation products and confirming that its MPI region-map input matches the model's network. Adapt the settings and input paths in `s01-mpi_map_setup.sh`, then request region counts that match the MPI ranks you intend to run. Recreate the maps with the maintained tools rather than editing region IDs by hand.

Forcing, input matrix, simulation period, and physical parameters should be selected for the scientific study and kept consistent across the parallel layouts being compared. Edit the corresponding GOSH settings and use separate output directories. Re-run the timing and figure steps only after the experiment scripts have generated fresh logs. For HPC, configure the local launcher and resource allocation according to the site's rules; `config/Launcher` is machine-specific and is not a portable scheduler profile.

### Learning Check

- Which inputs would need to change when applying the workflow to another map?
- Which timing or hydrologic claims still require additional evidence for your study?

## Reference material and scope

- [Tutorial design and experiment specification](tutorial_design.md)
- [Map preparation script](s01-mpi_map_setup.sh) and [Figure 01 workflow](f01-mpi_region_map.sh)
- [Four experiment scripts](s02-run_OMP1.sh), ([OMP4](s03-run_OMP4.sh), [MPI2-OMP2](s04-run_MPI2_OMP2.sh), [MPI4-OMP1](s05-run_MPI4_OMP1.sh))
- [Timing analysis](s06-computation_time.sh) and [Figure 06 workflow](f06-computation_time.sh)

This guide reflects the recorded macOS arm64 reference workflow. Linux, WSL, and HPC execution have not been validated here. Package assembly and distribution validation, repeated benchmarking, output-equivalence analysis, and detailed scientific assessment are outside its scope.
