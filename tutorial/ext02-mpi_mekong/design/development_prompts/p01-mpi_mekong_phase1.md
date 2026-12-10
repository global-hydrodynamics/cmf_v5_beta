# CaMa-Flood v5 MPI Refactoring
# ext02-mpi_mekong — Phase 1 Implementation

## 1. Objective and development scope

Phase 0のSurveyおよび設計資料を確認した。以下のMaintainer判断を反映し、Phase 1の実装を開始する。

今回の目標は、Fortran SetupからMPI Build、MPI Map preparation、Simulationまでの一連のWorkflowを整備し、Mekong 15min Mapを用いた40日間のシミュレーションを、MPI 2 processes × OpenMP 1 threadで完走することである。

Development Levelは **L1（Functional completion）** とする。

今回のリファクタリングは、既存MPI機能の利用方法、環境依存性、保守性の改善を目的とする。MPIアルゴリズムや科学計算手法の再設計は行わない。

以下の現行Development Skillsおよび関連する開発ルールに従うこと。

- `cama-development`
- `large-model-refactoring`
- Repository rootおよび対象コンポーネントの`AGENTS.md`
- 関連するFortran、Python、Shell、Tutorial development guidance

Phase 0のSurveyと既存Validation evidenceを活用し、既に確認済みの事項について不必要な再調査を行わない。

## 2. Update the design specifications

Phase 0で整備された以下の資料を確認する。

- `tutorial/ext02-mpi_mekong/tutorial_design.md`
- `tutorial/ext02-mpi_mekong/design/survey_report.md`
- `tutorial/ext02-mpi_mekong/design/implementation_plan.md`
- `tutorial/ext02-mpi_mekong/design/maintainer_decisions.md`
- `research/records/DT-0279.md`

Phase 0の設計提案に対して、以下をMaintainerの確定判断とする。

### Approved design decisions

- MPI対応Fortran Setupの整備をPhase 1に含める。
- MPI専用Build directoryを `src_main/mpi/` に設ける。
- 通常版とMPI版のFortran sourceは共有する。
- MPI版Executableは `MAIN_cmf_mpi` とする。
- 通常版とMPI版のMkinclude、Object、Module、Library、Executableを分離する。
- 共通MPI Map generation toolsの標準分割数は4/8/16のまま維持する。
- ext02ではTutorial専用の2分割・4分割Mapを生成する。
- 標準Mekong Mapに2分割Mapを追加しない。
- MPI Map generationとSimulationの両方で `nextxy.nc` を使用する。
- MPI専用bifprmの生成は不要とする。
- Dropped bifurcation analysisは維持する。
- 初期実装・動作検証は現在のmacOS環境で行う。
- Linux・WSLへの移植性を考慮するが、今回の実機検証は要求しない。
- 全球MPI実験、small_basins（旧MaxMPI）の評価は将来の `ext03_mpi_global` で対応する。

以上を現行の設計仕様とImplementation Planに反映する。

Phase 0のSurvey Reportは当時の調査結果として保持し、新しい設計判断で歴史的な調査内容を書き換えない。

## 3. Fortran environment setup

### 3.1 Extend the existing setup script

既存の `s01-setup_fortran.sh` を拡張する。

現行SetupにはMPI compiler wrapperを確認する機能が既にあるため、これを再利用する。

MPI環境が利用可能な場合には、通常版のMkincludeに加えて、MPI版のMkincludeを生成できるようにする。

以下の環境について、必要な整合性を確認する。

- Fortran compiler.
- MPI compiler wrapper.
- MPI launcher.
- OpenMP compilation flags.
- NetCDF-Fortran compile/link settings.

MPI wrapper単体の確認だけではなく、MPI、OpenMP、NetCDF-Fortranを組み合わせたコンパイルが可能であることを確認する。

利用可能なcompiler wrapperやlauncherは特定のOS・MPI implementationに過度に依存しない設計とする。ただし、複雑な環境自動判定frameworkは導入しない。

### 3.2 Configuration management

以下の構成を基本とする。

```text
config/
├── Mkinclude
├── Mkinclude_mpi
├── Mkinclude_gfortran
├── Mkinclude_gfortran_mpi
└── ...
```

- `Mkinclude` は通常版のローカル設定。
- `Mkinclude_mpi` はMPI版のローカル設定。
- 両方ともGit管理対象外とする。
- MPI版テンプレートを整備する。通常版テンプレートとの共通設定の再利用方法は、保守性を考慮して決定する。

MPI版では既存のMPI build directiveである `DMPI=-DUseMPI_CMF` を使用し、OpenMPとNetCDFも有効にする。

通常版の既存設定やMPI版の既存設定を無断で上書きしない。

候補Mkincludeの生成、ユーザー確認、active configurationへの反映については、現行Setupの操作方針を維持する。

MPIがインストールされていない、またはMPI環境に問題がある場合でも、通常版のFortran Setupは従来どおり利用できるようにする。

MPI libraryの自動インストールは行わない。

## 4. Independent MPI build directory

### 4.1 Directory structure

MPI専用のBuild directoryを以下のように整備する。

```text
src_main/
├── Makefile
├── MAIN_cmf.F90
├── cmf_ctrl_mpi_mod.F90
├── Other Fortran sources
├── common/
├── MAIN_cmf
└── mpi/
    ├── Makefile
    ├── Object files
    ├── Module files
    ├── Library files
    └── MAIN_cmf_mpi
```

`src_main/mpi/` は親ディレクトリのFortran sourceを直接参照する。

Fortran sourceのコピー、シンボリックリンクによるソース複製、MPI専用Fortran sourceの二重管理は行わない。

### 4.2 Build workflow

通常版のBuild方法は変更しない。

```sh
cd src_main
make all
```

MPI版は独立してBuildできるようにする。

```sh
cd src_main/mpi
make all
```

MPI版は `config/Mkinclude_mpi` を参照し、`MAIN_cmf_mpi` を生成する。

通常版の `config/Mkinclude` をMPI用に書き換えたり、入れ替えたりする必要がない構成とする。

### 4.3 Build rules and isolation

既存MakefileのObject lists、依存関係、Build rulesを可能な範囲で共有する。

同じBuild rulesを複数のMakefileで全面的に二重管理することは避ける。ただし、今回の目的を超える大規模なBuild systemの再設計は行わない。

特に以下に注意する。

- MPI版が通常版の`.o`や`.mod`を参照しない。
- MPI版のObject、Module、LibraryはMPI専用Build directoryに生成する。
- `MAIN_cmf.F90` から `MAIN_cmf_mpi` を生成する。
- `common/` 以下の共通ソースやInclude pathsを適切に扱う。
- 通常版とMPI版のclean処理を独立させる。
- 同一Build directory内でコンパイル設定を変更する場合には、必要な再コンパイルを行う。
- MPI版Buildによって通常版Executableを失わない。
- 生成されるBuild artifactsをGit管理対象にしない。

通常版にMPI libraryの依存関係を追加しない。

外部オプションライブラリとMPIとの組み合わせについては、今回の実験に不要なものまで対応・検証する必要はない。

Phase 0で確認された過去のMPI link failure（VR-0044、`_conv_endi_`）については、現行コードで実際にBuildを行い、問題が再現する場合のみ原因を調査する。

## 5. MPI map preparation

### 5.1 Map generation policy

現行のMPI Map generation toolsを再利用する。

- `map/tools/script_params/x01-mpi_map_setup.sh`
- `map/tools/code/param_mpi_set_basin.py`
- `map/tools/code/param_mpi_set_region.py`
- `map/tools/code/analysis_mpi_dropped_bifurcation.py`

共通ツールの標準設定は変更しない。

```sh
BASIN_MERGE_MODE="standard"
MPI_COUNTS="4 8 16"
```

ext02ではTutorial固有の設定として2分割・4分割を扱う。

2分割は小規模MPI動作確認・学習用であり、標準配布Mapに追加する必要はない。

Phase 1では `mpireg-2.nc` の生成と利用を目標とする。4分割は次Phaseで対応する。

### 5.2 Tutorial-owned map products

`tutorial/ext02-mpi_mekong/` 内にMPI Map preparation用の作業ディレクトリを設ける。

標準Mekong Mapの必要最小限の入力ファイルを利用し、生成されたMPI region mapおよび関連ファイルはTutorial内で管理する。

Mekong Map全体を複製する必要はない。

標準の `map/mekong_15min/` にある既存ファイルを変更・上書きしない。

MPI Map generation用のShell scriptを整備し、後続Phaseで4分割にも利用できる構成とする。

既存Python toolsを直接利用することを優先し、Tutorial専用の領域分割アルゴリズムを作らない。

### 5.3 River network

MPI Map preparationとSimulationの両方において、通常の河川ネットワークである `nextxy.nc` を使用する。

**`nextxy_noedge.nc` は使用しない。**

Tutorial01では領域境界に接続する流域を除外しているが、ext02ではそれらの流域も計算対象とする。MPIによる複数流域への負荷分散を説明するために必要な仕様変更である。

Map generationおよびSimulationで使用する河川ネットワークを一致させる。

## 6. Bifurcation parameter handling

Phase 0の調査では、現行Fortranが標準のBifurcation parameter tableを読み込み、MPI processごとの有効な計算対象に応じてBifurcation pathwaysを選択していることが確認された。

したがって、以下を正式な仕様とする。

- 通常の `bifprm.csv` / `bifprm.nc` を共通入力として使用する。
- MPI専用の `bifprm_mpi.*` や `bifprm-N.*` は生成しない。
- 現行Fortranの実行時Bifurcation filteringを維持する。
- Dropped bifurcation analysisを維持する。

現行v5のコード、スクリプト、Map variable registry、ドキュメントにMPI専用bifprmの生成・利用処理が残っていないか、限定的に確認する。

不要な現行処理が存在する場合は、依存関係を確認した上で廃止する。

既に整理されている場合は追加のコード変更を行わない。

Legacyとして保存された旧版コードや歴史的なResearch recordsは変更しない。

`analysis_mpi_dropped_bifurcation.py` は、MPIによって除外される分岐経路を把握するための解析機能として残す。

Phase 1では2分割Mapについて既存の診断ツールを実行し、除外経路の概要を記録する。診断結果はSimulationへの入力として使用しない。

## 7. MPI2-OMP1 simulation experiment

### 7.1 Experiment settings

Tutorial01の実験をベースとする。

以下の設定を使用する。

| Item | Setting |
| --- | --- |
| Experiment | MPI2-OMP1 |
| Map | Mekong 15min |
| River network | nextxy.nc |
| MPI region map | Tutorial-owned mpireg-2.nc |
| MPI processes | 2 |
| OpenMP threads | 1 per process |
| Start | 2000-01-01 00:00 |
| End | 2000-02-10 00:00, exclusive |
| Simulation period | 40 days |
| Runoff | Same as Tutorial01 |
| Runoff format | Binary, daily records in monthly files |
| Input matrix | Same as Tutorial01 |
| Base timestep | 3600 seconds |
| Adaptive timestep | Enabled |
| Bifurcation routing | Enabled |
| Output | Daily NetCDF |
| Restart | NetCDF |

河川ネットワークとMPI関連設定以外については、Tutorial01の初期条件、物理設定、forcing、出力変数を維持する。

MPIを動作させるために科学設定を変更して問題を回避しない。

### 7.2 Experiment script

現行v5 GOSHおよびTutorial scriptsの設計方針に従い、独立して実行できるShell scriptを整備する。

実行方法は概ね以下を想定する。

```sh
export OMP_NUM_THREADS=1

mpiexec -n 2 \
    "${CMF_V50_ROOT}/src_main/mpi/MAIN_cmf_mpi"
```

MPI process数、OpenMP thread数、MPI launcher、および必要に応じたlauncher optionsをユーザーが理解・変更できるようにする。

設定変数名や配置は既存GOSHとの整合性を考慮して決定する。

実際のMPI process数と `CMPIREG` で指定するMPI region mapが一致するようにする。

Process数の不一致によって不完全な計算が正常終了したように見えることを避ける。既存Fortranに適切な確認処理がある場合は再利用する。

OSごとのShell scriptの複製や、新しい汎用launcher frameworkの導入は行わない。

### 7.3 Output management

実験のNamelist、Output、Restart、Log filesはext02の専用出力ディレクトリに保存する。

例えば以下の構成を想定する。

```text
tutorial/ext02-mpi_mekong/
├── tutorial_design.md
├── design/
├── s01-mpi_map_setup.sh
├── s02-run_MPI2_OMP1.sh
├── map_work/
│   └── mpireg-2.nc
└── out/
    └── mpi2-omp1/
```

ファイル名・ディレクトリ名は既存Tutorialの規約に合わせて調整してよい。

Phase 1の実験スクリプトは、可能な限り後続Phaseでも再利用できる形にする。

## 8. Functional validation and acceptance criteria

Phase 1ではL1に相当する機能確認を実施する。

今回の代表実験自体を機能検証として利用し、不必要なテストframeworkや重複する実験を追加しない。

### 8.1 Setup and build

- 拡張したFortran Setupから `Mkinclude_mpi` を生成できる。
- 生成した設定でMPI、OpenMP、NetCDFを有効にしたExecutableをBuildできる。
- `src_main/mpi/MAIN_cmf_mpi` が生成される。
- 通常版の設定、Object、Module、ExecutableがMPI版によって上書きされない。
- 通常版Makefileまたは共通Build rulesを変更した場合は、通常版Buildの維持も確認する。

### 8.2 MPI map preparation

- 既存のMap generation toolsで `mpireg-2.nc` を生成できる。
- MPI region IDs、Map dimensions、計算対象セルの割り当てが適切である。
- 2つのMPI processesに有効な計算セルが割り当てられている。
- Main-channel connectivityが既存MPI方式の前提と整合している。
- Dropped bifurcation analysisが実行できる。
- 標準Mekong Mapが変更されていない。

### 8.3 MPI simulation

- 実際にMPI対応Executableが使用されている。
- 2 MPI processes、各1 OpenMP threadで計算されている。
- 2つのMPI regionsの初期化および計算が確認できる。
- 40日間のシミュレーションが正常終了する。
- 設定に対応する40日分のNetCDF Outputが生成される。
- 計算終了時刻に対応するNetCDF Restartが生成される。
- 代表的な水文変数と既存の水収支・数値異常に関する診断を確認し、明らかな異常がないことを確認する。
- MPI関連のエラー、出力の競合、不完全な出力がない。

必要に応じて短時間の実験をデバッグに利用してよいが、最終的には40日間の代表実験を完走すること。

### 8.4 Validation limits

今回の目的はMPI workflowの機能完成であり、以下はAcceptance criteriaとしない。

- OpenMP版とのbit-identical results.
- Tutorial01の既存出力との数値一致。
- MPIによる高速化。
- 詳細な科学的精度評価。
- 多数のMPI processesによるScaling性能。

Tutorial01とは河川ネットワークが異なるため、既存Tutorial01の出力を直接的な数値比較の基準としない。

後続Phaseでは `nextxy.nc` を共通に使用したOMP4実験を比較基準とする。

MPI BuildやSimulationに問題がある場合は、今回の機能完成に直接必要な範囲で原因を調査し、修正する。

科学計算手法や確定済みのデータ仕様を変更する必要がある場合は、理由と影響を報告し、Maintainerの判断を求める。

## 9. Updated overall development plan

Fortran Setupの整備をPhase 1に含めるため、全体の開発Phaseを以下のように再構成する。

| Phase | Scope | Level |
| --- | --- | --- |
| 0 | Survey and design | L0 |
| 1 | MPI Setup, independent build, 2-region map, MPI2-OMP1 simulation | L1 |
| 2 | MPI map preparation, 2/4-region visualization and dropped-pathway analysis | L1 |
| 3 | Comparative OMP4, MPI2-OMP2 and MPI4-OMP1 experiments | L2 |
| 4 | Tutorial documentation and development consolidation | L1 |

最終的なTutorialの実験構成は以下とする。

| Experiment | MPI processes | OpenMP threads | Executable |
| --- | ---: | ---: | --- |
| OMP4 | MPI disabled | 4 | MAIN_cmf |
| MPI2-OMP2 | 2 | 2 | MAIN_cmf_mpi |
| MPI4-OMP1 | 4 | 1 | MAIN_cmf_mpi |

すべての実験で `nextxy.nc` を使用する。

Phase 1のMPI2-OMP1実験は初期動作確認用とし、最終Tutorialに残すかは後続Phaseで判断する。

今回はPhase 1のみを実施する。

## 10. Documentation and development records

以下を現行のDevelopment workflowに従って整備する。

- Agent Workflow Prompt.
- Required Metadata.
- Updated Tutorial Design.
- Updated Implementation Plan.
- Maintainer Decisions.
- 必要な追加Survey findings.
- Work Report.
- Development TaskおよびValidation records.
- 関連するSetup、Build、Map preparationのドキュメント。

既存のPhase 0 Surveyを繰り返した独立したSurvey Reportは不要であり、新たに確認した重要事項のみを記録する。

今回の開発で確定した科学仕様、Build仕様、利用方法、既存機能からの変更点とその理由を、適切なドキュメントに反映する。

特に以下のWHYを残す。

- MPI用Build directoryを分離する理由。
- 通常版とMPI版のFortran sourceを共有する理由。
- MPI専用Mkincludeを使用する理由。
- 2分割MapをTutorial内で管理する理由。
- nextxy_noedge.ncではなくnextxy.ncを利用する理由。
- MPI専用bifprmを生成しない理由。
- Dropped bifurcation analysisを維持する理由。

ユーザー向けの完成版Tutorial Manualはまだ作成しなくてよい。

Research recordsについては現行frameworkに従い、既存記録との重複を避け、必要な整合性確認を行う。

## 11. Out of scope

今回の作業には以下を含めない。

- 4分割MPI Mapの生成・可視化。
- 最終的な3種類の並列比較実験。
- 詳細な性能Benchmark.
- 全球Mapを使用したMPI実験。
- small_basins / MaxMPIの新規検証。
- GEDATSU / MONOLISへの移行。
- MPI通信・領域分割アルゴリズムの再設計。
- 分散Map・Runoff I/Oの新規実装。
- Linux・WSLでの実機検証。
- HPC scheduler対応。
- MPI libraryの自動インストール。
- 他のTutorialやオプション機能の網羅的なRegression tests.
- Package distribution validation.

直接関係しない問題が見つかった場合は、必要に応じて記録し、今回の実装範囲を拡大しない。

## 12. Execution and completion report

現在のRepository、working branch、worktree、project registration、approval scopeを確認する。

対象のworking branchはPhase 0と同じ `feature/package-builder` を想定する。本指示はPhase 1の実装範囲に対するMaintainer承認である。必要な承認・登録記録を現行ルールに従って整備し、登録上の不整合がある場合は解消するまで依存する変更を行わない。

承認範囲内の通常の実装判断について、逐次Maintainerに確認する必要はない。

Phase 1完了時には以下を報告する。

1. Fortran Setupの変更内容と利用方法。
2. 通常版・MPI版のBuild方法。
3. MPI Build directoryの構成と独立性。
4. MPI Map generationの実行方法と2領域の計算セル数。
5. MPI専用bifprm関連の調査・整理結果。
6. Dropped bifurcation analysisの結果。
7. MPI2-OMP1シミュレーションの実行結果。
8. NetCDF Output / Restartの確認結果。
9. 実装中に発見した問題と修正内容。
10. 更新したドキュメントとResearch records.
11. 未検証事項および後続Phaseへの引き継ぎ事項。

実行できなかった確認をPASSとして扱わない。

Phase 1のAcceptance criteriaを満たした時点で作業を終了する。

自動的にPhase 2以降の実装へ進まないこと。