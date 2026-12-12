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

`s01-setup_fortran.sh` checks the compiler and libraries and, when the required components and four CPUs are available, attempts a 2-rank × 2-thread MPI/OpenMP smoke test. It checks actual OpenMP team size, MPI collectives, and NetCDF-Fortran read/write. Review each prompt. `config/Mkinclude` and `config/Mkinclude_mpi` are separate machine-specific build configurations; generating a candidate does not activate it. `config/Launcher` is also local and machine-specific. Save a launcher only after its smoke test passes. The MPI experiment scripts call the shared `cmf_launch` helper, which reads this file.

The saved [Phase 1 validation record](../../research/records/validation_runs/VR-0327.md) reports the following setup result on the reference macOS arm64 workstation:

> The combined 2-rank × 2-thread smoke program passed. The interactive resource summary reported 8 physical/logical CPUs, 8 available CPUs, 16.0 GiB RAM and 208.3 GiB free repository disk space.

The same record identifies GNU Fortran 16.2.0, Open MPI's GNU-backed MPI Fortran wrapper and `mpiexec`, GNU Make 3.81, NetCDF-Fortran 4.6.4, and NetCDF-C 4.10.1. It records OpenMP, MPI collectives, real 2 × 2 threading, and NetCDF-Fortran read/write as passing. Existing `config/Mkinclude` and `config/Mkinclude_mpi` were preserved rather than regenerated; `config/Launcher` was saved after confirmation and uses `mpiexec -n`. The original setup console transcript was not retained, so this is the saved validation record's summary, not a recreated terminal transcript.

Proceed to the MPI experiments only after the setup reports a usable MPI Fortran toolchain, a compatible launcher, a passing Hybrid smoke test, and a ready MPI build configuration. Keep the ordinary `Mkinclude` and MPI `Mkinclude_mpi` roles distinct, and confirm the saved Launcher is appropriate for the machine or allocated job. Linux, WSL, and HPC configurations remain unvalidated here.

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

### Learning Check

- Why are `Mkinclude` and `Mkinclude_mpi` separate?
- In `MPI2-OMP2`, how many processes are launched, and how many OpenMP threads run in each process?
- What must be verified before attempting the MPI GOSH scripts?

## 3. How basin decomposition is prepared

### Why basin-based MPI decomposition?

River hydrodynamics transfers water between upstream and downstream grid cells. A conventional spatial split can put connected cells on different processes and require river-flow exchange across partition boundaries. The current CaMa-Flood MPI implementation does not implement that inter-region river-flow exchange, so its decomposition keeps main-channel connectivity within each MPI region. Most hydrodynamic calculations can then be carried out within the process assigned that basin network. An MPI region may contain several basins that are not geographically contiguous. This does not mean MPI communication is absent: the model still uses MPI collective operations, for example to combine distributed results.

### Why aggregate basins before assigning regions?

Basins that are separate in the main-channel network can still exchange water through bifurcation pathways. Aggregation therefore joins connected basins before region assignment, to retain as many of these hydrological connections as possible. River-channel bifurcations are handled first, followed by remaining floodplain pathways. Basin-size constraints leave flexibility to balance the number of river cells among regions; avoiding dropped pathways and balancing computational work are competing considerations.

The `standard` mode uses a 6% combined-basin threshold, with a 0.1% small-basin exception; this is not a strict upper bound on every resulting basin. The `small_basins` mode uses a 3% threshold with the same exception. The region tool visits positive aggregated basin IDs in ascending order and assigns each basin to the currently least-loaded region. This approximately balances the **number of river cells** in the map; it does not measure computation time or guarantee balanced runtime load.

### How can bifurcation pathways be dropped?

Even after aggregation, some pathways cannot be retained within one MPI process. The model activates a pathway only when both endpoints are present in the same process-local computation vector. Downstream vector extension can include an endpoint whose assigned region ID differs from the other endpoint, so comparing region IDs alone does not determine whether a path is active. A dropped pathway results from the aggregation and region assignment together; the current implementation does not rank omissions by pathway elevation or hydrological importance.

![Conceptual basin aggregation and MPI region assignment](sample_figure/concept02-basin_decomposition.svg)

*Concept Figure 02. Schematic illustration of basin-based MPI decomposition. Main-channel connectivity is preserved within each MPI region, while some bifurcation pathways between regions may be omitted. This schematic is explanatory, not a data-derived map.*

### Learning Check

- Why does basin-based decomposition avoid the need for inter-region
  river-flow exchange, and what MPI communication is still used?
- Why aggregate connected basins before assigning regions?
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

The dropped-path diagnostics report 21 of 425 bifurcation paths for `mpireg-2.nc` and 30 of 425 for `mpireg-4.nc`. The classification follows the model's process-local vector rule described in Section 3. These path counts are **not** fractions of water volume, flood impact, or discharge error.

![Reference Figure 01 — basin aggregation and MPI region maps](sample_figure/f01-mpi_region_map.png)

*Reference Figure 01 is a reviewed output from the existing Mekong map data. The left panels show display-color indices and basin-ID boundaries; the right panels show region assignments, main channels, retained and dropped bifurcation paths, and cell-count balance.*

### Learning Check

- What do the dropped-path diagnostic counts describe, and what do they not measure?
- What does the cell-count balance show, and why is it not a runtime measurement?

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

For example, `s04-run_MPI2_OMP2.sh` exposes the three settings that define its parallel layout:

```bash
MPI_NPROCS=2
OMP_NUM_THREADS=2
REGION_MAP="$SCRIPT_DIR/map_work/mpireg-2.nc"
```

`MPI_NPROCS` is the number of MPI processes. `OMP_NUM_THREADS` is the number of OpenMP threads **per process**, so this configuration has four total workers. `REGION_MAP` selects the MPI region map, whose region count must match the MPI process count. If you change the MPI rank count, prepare and select a map with the corresponding number of regions; the same requirement applies to `s05-run_MPI4_OMP1.sh` and its four-region map.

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

In this recorded run, MPI4-OMP1 had the shortest elapsed time; OMP4 and MPI2-OMP2 took longer than OMP1. In a small domain, the amount of work available to each OpenMP thread is limited, so synchronization and other parallel overheads may outweigh the saved computation. A larger domain may provide more work per thread and reduce the relative importance of those overheads. By contrast, basin-based MPI keeps main-channel connectivity within each process and allows much of the hydrodynamic work to proceed locally; MPI4-OMP1 was faster in this particular run. These are possible explanations, not profiling results: no detailed performance profile was made, and launcher costs, domain size, hardware, run order, and the single measurement also affect the result. Do not conclude that MPI is generally faster than OpenMP from this example.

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

## Technical Notes — Internal MPI Design

This optional section is for model developers and AI coding agents who want to understand or modify the MPI implementation. It is not required to run the Tutorial experiments. The descriptions below reflect the current source and the [approved MPI refactoring specification](../../docs/mpi_module_refactoring_spec.md); they are not a proposal for future behavior.

### T1. MPI module architecture

MPI-specific runtime control, communicator use, domain validation, and collective communication are kept in [`cmf_ctrl_mpi_mod.F90`](../../src_main/cmf_ctrl_mpi_mod.F90). The common [`VEC2MAP` interface in `cmf_utils_mod.F90`](../../src_main/cmf_utils_mod.F90) lets callers restore a vector to a map without embedding MPI-specific branches in scientific or output code. Physics modules perform their calculations on process-local vectors; Output and Restart code select a restoration scope according to where a complete map is needed.

This separation keeps MPI datatypes, collectives, and rank ownership out of the scientific calculation. Developers can use the same vector-to-map call in MPI and non-MPI builds while the utility and MPI control module implement the appropriate behavior.

### T2. Distributed model data structures

River and mouth cells are assigned to MPI regions, with each registered computational cell owned by one rank. Main-channel connectivity is retained within each region so the current hydrodynamic calculations can operate mainly on process-local vectors. The MPI validation routines check that the process count matches the Region Map and that the local vector coordinates and ownership cover the registered cells consistently.

Bifurcation Path arrays use a different layout: their global Path IDs are retained on every rank, while each rank computes the pathways active for its local computational domain. When a complete Path array is needed, the rank-local results are combined collectively. Basin aggregation and the effect of dropped pathways are explained in [Section 3](#3-how-basin-decomposition-is-prepared); this section focuses on the data structures passed between model components.

| Variable | Meaning |
|---|---|
| `NSEQRIV` | End of the downstream-connected river-cell sequence. |
| `NSEQALL` | End of the registered river-and-mouth-cell sequence. |
| `NSEQMAX` | Allocated river-vector capacity. |

In the current model, `NSEQRIV <= NSEQALL` and `NSEQALL == NSEQMAX`. These values describe different concepts even when two extents are currently equal; `NSEQMAX` leaves room for future cell types and should not be treated as the active cell count. See the declarations in [`yos_cmf_map.F90`](../../src_main/yos_cmf_map.F90).

### T3. Vector-to-map restoration scopes

`VEC2MAP` is a common interface for converting a local River Vector to the model's full `(NX, NY)` map grid. Its optional, case-sensitive `SCOPE` selects where the restored map is available:

```fortran
CALL VEC2MAP(VEC, MAP, SCOPE='ROOT')
CALL VEC2MAP(VEC, MAP, SCOPE='LOCAL')
CALL VEC2MAP(VEC, MAP, SCOPE='ALL')
```

The figure illustrates the three scopes for standalone MPI. The cells are schematic and do not represent the Mekong Map or model output.

![Concept Figure 03 — Vector-to-map restoration scopes in standalone MPI](sample_figure/concept03-vec2map_scope.svg)

*Concept Figure 03. Vector-to-map restoration scopes in standalone MPI. ROOT restores the complete map on the root rank, LOCAL restores only rank-local values, and ALL restores the complete map on every rank. This is a conceptual diagram, not a data-derived figure.*

| Scope | Map available on (standalone MPI) | Map contents | MPI communication |
|---|---|---|---|
| `ROOT` | Root rank only | Complete map | `MPI_Gatherv` |
| `LOCAL` | Each rank | Local cells only, on the full map grid | None |
| `ALL` | Every rank | Complete map | Map `MPI_Allreduce` |

**ROOT** is for output or restart work that needs a complete map on only one rank. In standalone MPI, every rank enters the collective call; vector values are gathered and the root restores them at their map coordinates. The global receive vector is a temporary communication buffer, not additional scientific model state. Output can then be restricted to Region 1:

```fortran
CALL VEC2MAP(VEC, MAP, SCOPE='ROOT')

IF (REGIONTHIS==1) THEN
  ! Write the complete map.
ENDIF
```

Do not put the `VEC2MAP` call inside the rank/Region condition: `ROOT` is collective in standalone MPI. MPI ranks are numbered from zero, whereas CaMa-Flood Region IDs are numbered from one; standalone MPI rank 0 is Region 1.

In MPI builds, `ROOT` and `ALL` are collective operations: every rank must call the same scope in the same order with matching argument types. For standalone `ROOT`, non-root ranks do not receive an allocated map and must not inspect `MAP` after the call.

**LOCAL** does no MPI communication. It returns the same full-grid map shape, with values only at cells in that rank's local vector and the missing-value sentinel elsewhere. It is not a cropped map of the rank's geographic subregion.

**ALL** restores a complete map on every rank by locally placing vector values and then combining maps with the existing map reduction. It is the default when `SCOPE` is omitted. If no MPI build is active, `ROOT`, `LOCAL`, and `ALL` all produce the same complete map without MPI communication.

### T4. MPI communication patterns

| Operation | Communication | Purpose |
|---|---|---|
| Standalone `ROOT` map restoration | `MPI_Gatherv` | Gather rank-local values and restore a complete map on the root. |
| `ALL` map aggregation | AllReduce with `MIN` | Combine maps so every rank receives the complete map. |
| Path aggregation | AllReduce with `MIN` | Combine rank-local work in globally indexed Path arrays. |
| Adaptive time step | AllReduce with `MIN` | Select the smallest locally allowed time step so all ranks advance consistently. |

`MIN` has two distinct meanings here. For map and Path aggregation, ranks hold a missing-value sentinel where they have no contribution. `MIN` selects the valid contribution because the sentinel must be greater than valid values; this is a data-transport rule, not a physical minimum. In contrast, the adaptive-time-step reduction selects the strictest local timestep limit, which has a direct numerical-stability role.

Standalone `ROOT` restoration does not reduce a full map: ownership and validated cell coordinates allow the root to place gathered values directly. IFS/MPL uses its existing all-rank map restoration compatibility path instead.

### T5. Implementation notes and constraints

**Cached communication layout.** In standalone MPI, the first `ROOT` restoration gathers and validates the per-rank counts, displacements, and cell coordinates. The layout is cached because the computational map and ownership remain fixed during a run. Later restorations communicate field values using that layout. Coordinate uniqueness and valid map bounds are checked before direct restoration.

**Precision and missing values.** `VEC2MAP` provides real32/real64 vector-to-map combinations and converts to the destination map precision. The optional `MISSING_VALUE` argument overrides the fill value; when omitted, real32 maps use `RMIS` and real64 maps use `DMIS`. Their configured values must remain compatible with the `MIN` aggregation rule described above. See the current generic and specifics in [`cmf_utils_mod.F90`](../../src_main/cmf_utils_mod.F90).

**MPI domain consistency.** The number of MPI processes must equal the number of Regions in the MPI Map. Runtime validation also checks Region IDs, vector-to-map coordinates, ownership, and coverage of registered computational cells. Keep the MPI rank count and region-map count aligned when changing an experiment.

**Standalone MPI and IFS/MPL.** Standalone execution uses the standard MPI interface. IFS-coupled execution retains the external MPL communicator and collective interface. For `ROOT`, IFS/MPL currently restores a complete map on every rank through its compatibility reduction path; it does not have standalone MPI's root-only allocation behavior. This behavior is documented in the source, but IFS/MPL runtime validation remains unperformed in the current validation records. See [DT-0295](../../research/records/DT-0295.md), [DT-0296](../../research/records/DT-0296.md), [VR-0341](../../research/records/validation_runs/VR-0341.md), and [VR-0342](../../research/records/validation_runs/VR-0342.md).
