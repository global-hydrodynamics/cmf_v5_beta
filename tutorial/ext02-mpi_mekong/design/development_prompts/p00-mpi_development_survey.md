# CaMa-Flood v5 MPI Refactoring
# ext02-mpi_mekong: Overall Design and Phase 0 Survey

## 1. Background and development objectives

CaMa-Floodには、河川流域単位で計算領域を分割する簡易的なMPI parallelizationが実装されている。

将来的にはGEDATSU / MONOLISを利用した新しい並列計算方式への移行を検討している。

したがって、今回のv5リファクタリングでは、MPIアルゴリズム自体の高度化ではなく、以下を目的とする。

- 既存のMPI機能を現行v5の実行環境で利用可能にする。
- v4のMPI実行スクリプトをv5の仕様・設計方針に合わせて改善する。
- MPIのコンパイルおよび実行における計算機環境への依存性を低減する。
- 既存のMPI Map generation toolsを活用する。
- MPIの利用方法と現行アルゴリズムの特徴・制約を説明するTutorialを整備する。

今回の開発は、既存MPI機能のWorkflow migration and usability improvementと位置づける。

MPI通信アルゴリズム、領域分割アルゴリズム、科学計算手法の再設計は行わない。

## 2. Tutorial development strategy

MPIに関するExtension Tutorialsを、以下の2段階に分ける。

### ext02-mpi_mekong

今回の開発対象。

- Mekong 15min Mapを利用する。
- 一般的なPCで実行可能な小規模MPI実験とする。
- MPI対応のFortran環境の設定方法を説明する。
- MPI region mapの生成と可視化を行う。
- OpenMP、MPI、Hybrid MPI/OpenMPの実行方法を説明する。
- Tutorial01をベースとした代表実験でMPIの基本動作を確認する。

開発中に整備する代表実験を、そのままTutorialとして再利用する。

### ext03_mpi_global

将来の開発対象。

- Global Mapを用いた大規模MPI実験。
- 多数のMPI processesを使用する実験。
- 標準のBasin merge modeとsmall_basins（旧MaxMPI）の比較。
- 負荷分散、計算効率、Bifurcation pathwaysの除外に関する分析。
- マルチコアWorkstationやHPC環境での実験。

全球実験や大規模MPIの検証は今回の対象外とする。

ext03については今回の開発計画に将来構想として記載するのみとし、ディレクトリ作成や実装は行わない。

## 3. Reference documents and existing development assets

### 3.1 Legacy references

以下の旧版資料を確認する。

- `doc/Note_HighPerformanceComputing.docx`
- `etc/options_HPC/README.md`
- `etc/options_HPC/mpi_test.sh`
- `etc/options_HPC/mpi_netcdf_test.sh`
- `etc/options_HPC/1min_challenge.sh`
- `legacy/gosh/test5_mpi.sh`
- その他、直接関連するlegacy MPI configuration templates.

特に `Note_HighPerformanceComputing.docx` は、現行MPIの設計思想、科学仕様、利用方法を理解するための重要な参考資料とする。

旧Manualの本文および関連図を必要に応じて確認する。

ただし、旧版のディレクトリ構成、ファイル形式、コンパイル方法、実行スクリプトを再現する必要はない。

旧Manualと現行v5の実装に違いがある場合は、その差異を整理する。旧版を無条件に正本として扱わないこと。

### 3.2 Current v5 assets

以下の現行v5の実装・ドキュメントを確認する。

- `src_main/cmf_ctrl_mpi_mod.F90`
- MPIに直接関係するMap reader、time stepping、Output、Restart処理。
- `src_main/Makefile`
- `config/` のMake configuration templates.
- `s01-setup_fortran.sh`
- `map/tools/script_params/x01-mpi_map_setup.sh`
- `map/tools/code/param_mpi_set_basin.py`
- `map/tools/code/param_mpi_set_region.py`
- `map/tools/code/analysis_mpi_dropped_bifurcation.py`
- MPI region mapに関する既存のVisualization tools.
- 現行Tutorial01の実験スクリプト、Map、Runoff、Output、Restart設定。
- `gosh_test/` の現行実行スクリプトと設計方針。
- MPI Map関連の既存Research recordsおよびValidation evidence.

既存の開発資産を優先的に再利用する。

既に実装・検証されている機能について、不必要な再開発や再検証を行わない。

## 4. Scientific and technical contracts

現行MPIの科学的・技術的仕様について、以下を基本方針とする。

### 4.1 Basin-based parallelization

- 同一河川流域を原則として同じMPI processに割り当てる。
- Bifurcation pathwaysで接続する流域は、既存のMPI basin aggregationアルゴリズムに従って統合する。
- 統合流域を単位としてMPI regionsに割り当てる。
- MPI process間での河道流量交換を新たに実装しない。
- 全MPI processesが共通のadaptive timestepを使用する。
- 既存のOutput gathering方式を維持する。
- MapおよびRunoffをMPI processごとに分割する新しいI/O方式は導入しない。

旧Manualに記載された仕様と現行コードの対応を確認する。

### 4.2 MPI region map and bifurcation handling

現行のMPI Map generation toolsを利用する。

ext02では以下の2種類のMPI region mapsを利用する。

- `mpireg-2.nc`
- `mpireg-4.nc`

Basin merge modeは `standard` とする。

現行の `x01-mpi_map_setup.sh` には、以下の設定が存在する。

```sh
BASIN_MERGE_MODE="standard"
MPI_COUNTS="4 8 16"
```

`MPI_COUNTS="2 4"` とすることで対応可能と思われるが、Python実装、Map生成手順、Fortran readerとの整合性を確認すること。

2分割対応のための新しいアルゴリズムを開発することは想定していない。

標準のMPI_COUNTSに2を追加するか、Tutorial固有設定とするかについてはPhase 0で提案する。

また、以下を明確にする。

- MPI process数とMPI region mapの対応。
- MPI region IDの定義。
- Main-channel connectivityとMPI領域分割の整合性。
- MPI processをまたぐBifurcation pathwaysの扱い。
- MPI用の専用bifurcation parameter fileが必要か、現行Fortran readerが自動的に経路を除外するか。
- 除外されるBifurcation pathwaysの既存診断ツールによる確認方法。

v4のファイル構成を前提にせず、現行v5の実装に基づいて仕様を整理する。

### 4.3 Model I/O

ext02のMap、Runoff、Output、Restartの仕様は、基本的にTutorial01に合わせる。

- Map: NetCDF.
- Runoff: Tutorial01で使用する既存forcing.
- Output: NetCDF.
- Restart: NetCDF.

Tutorial01がBinary Runoffを使用している場合は、今回もそのまま利用する。

MPI対応のためにRunoff datasetを新たに生成する必要はない。

## 5. Fortran environment and portability

### 5.1 General policy

MPIをCaMa-Floodのオプション機能として利用できるようにする。

MPIを使用しない通常のCaMa-Floodユーザーに、MPI libraryのインストールを要求しない。

既存の `config/Mkinclude` と `s01-setup_fortran.sh` を基本として、必要最小限の拡張を検討する。

以下を整理する。

- MPI compiler wrapper（例：mpifort）。
- MPI build directive.
- OpenMP build flags.
- NetCDF-Fortranとのcompile/link compatibility.
- MPI launcher（例：mpiexec / mpirun）。
- MPI libraryとlauncherの整合性。
- MPI対応buildと通常buildの切り替え方法。
- Build設定変更時の再コンパイル方法。

既存のローカル `config/Mkinclude` を自動的に上書きしないというv5の方針は維持する。

### 5.2 Operating systems and execution environments

以下の環境で共通の実行スクリプトを利用できる設計を目指す。

- macOS.
- Linux.
- Windows WSL.

最初は現在の開発環境で動作することを優先する。

全OS・全MPI implementationsでの実行検証は今回の必須条件としない。

実際に確認できた環境と、設計上対応可能と考えられる未検証環境を区別する。

Windows Native、複雑なHPC scheduler対応、大規模クラスタの設定は対象外とする。

### 5.3 Execution script design

MPI実行に必要な環境依存設定を、ユーザーが理解・変更できる形で整理する。

MPI process数、OpenMP thread数、MPI launcherおよび必要に応じたlauncher optionsを明示する。

例えば、以下のような構成が考えられる。

```sh
MPI_NPROC=2
OMP_NUM_THREADS=1

MPI_LAUNCHER="mpiexec"
MPI_OPTIONS=""
```

変数名や設定場所は現行v5の設計・実装を確認した上で提案する。

MPI launcherの基本的な実行方法は、可能な限り複数環境で共通化する。

OSごとに実験スクリプトを複製したり、複雑な環境自動判定frameworkを新設したりしない。

必要に応じて小規模な汎用Setup / execution helperを整備することは可能だが、その必要性をPhase 0で検討する。

## 6. Representative simulation experiments

Tutorial01のMekongシミュレーションをベースとする。

Map、Runoff、計算期間、初期条件、物理設定、出力変数は、可能な限りTutorial01と同一とする。

具体的な計算期間は現行Tutorial01のスクリプトを確認して確定する。

新たに長期間の実験やSpin-upを追加する必要はない。

### 6.1 First milestone

最初の開発目標は以下の実験を完走することとする。

| Experiment | MPI processes | OpenMP threads |
|---|---:|---:|
| MPI2-OMP1 | 2 | 1 |

`mpireg-2.nc` を利用してTutorial01相当のシミュレーションを実行する。

最初は現在の開発環境での動作を優先する。

この段階ではMPI Setupの完全な汎用化や、他の並列構成の実行までは要求しない。

### 6.2 Final Tutorial experiments

ext02の最終的なTutorialでは、以下の3種類の並列構成を比較する。

| Experiment | MPI processes | OpenMP threads | Total threads |
|---|---:|---:|---:|
| OMP4 | 1 | 4 | 4 |
| MPI2-OMP2 | 2 | 2 | 4 |
| MPI4-OMP1 | 4 | 1 | 4 |

これらの実験は、基本的に並列構成と対応するMPI region mapのみが異なるようにする。

各実験は独立したShell scriptで実行可能とする。

MPI2-OMP1の初期動作確認用スクリプトを最終Tutorialに残すかどうかは、開発後の整理段階で判断する。

OMP4について、MPI対応buildの1 process実行とMPI無効buildのどちらを利用するか、既存実装との整合性とTutorialの使いやすさを考慮して提案する。

### 6.3 Comparison of simulation results

以下を確認する方法を検討する。

- Simulation completion.
- Output and Restart compatibility.
- Representative hydrodynamic output differences.
- MPI region partitioning and workload balance.
- Bifurcation pathways excluded by MPI partitioning.
- Elapsed computation time.

MPIによる領域分割に伴う科学的な差異と、浮動小数点計算順序による数値差を区別する。

Bifurcation pathwaysが異なる実験間で、無条件にbit-identical resultsを要求しない。

計算時間はMPIの利用方法を理解するための参考情報とし、Mekongでの高速化やScaling性能を開発のAcceptance criteriaとしない。

## 7. Visualization and Tutorial contents

最終的なext02 Tutorialでは以下を説明する。

- OpenMPとMPIの基本的な違い。
- CaMa-Floodの流域単位MPI parallelization.
- MPI basin aggregationと領域分割。
- MPI対応のFortran環境設定。
- 2分割および4分割のMPI region map生成。
- OpenMP、MPI、Hybrid MPI/OpenMP experiments.
- 計算結果の比較と現行MPI方式の制約。

実データの可視化として、少なくとも以下を想定する。

- MPI region map for two processes.
- MPI region map for four processes.

可能であれば、各領域の計算セル数や負荷の偏り、除外されたBifurcation pathwaysも簡潔に説明する。

既存のMap visualization tools、Visualization Galleryおよび関連するSkillを利用する。

Phase 0では必要な可視化と再利用可能なツールを特定するのみとし、Figureの作成は行わない。

## 8. Proposed development phases

以下の段階的な開発を想定する。

| Phase | Development scope | Level |
|---|---|---|
| 0 | Survey, specification review and development planning | L0 |
| 1 | Initial MPI environment, mpireg-2 generation and MPI2-OMP1 simulation | L1 |
| 2 | Portable MPI build and execution setup | L1 |
| 3 | MPI map preparation and visualization for 2 and 4 processes | L1 |
| 4 | OMP4 / MPI2-OMP2 / MPI4-OMP1 experiments and comparison | L2 |
| 5 | Tutorial documentation and development consolidation | L1 |

Phase 1では最初のMPI実験の機能的な完走を目標とする。

Phase 2以降で、環境依存性の低減、ユーザビリティ、Tutorial整備を進める。

このPhase構成は暫定案である。

既存資産の再利用状況を踏まえ、合理的なPhase統合や順序変更があればPhase 0で提案してよい。

## 9. Current assignment: Phase 0 only

今回の作業はPhase 0のSurvey and specification reviewに限定する。

以下を実施する。

### 9.1 Existing asset survey

旧Manual、legacy MPI workflows、現行v5実装を比較する。

以下を明確にする。

- 既に実装・移行済みの機能。
- そのまま再利用可能なコード、データ、スクリプト、検証記録。
- 現行v5で不足している機能。
- Phase 1の最初のMPI実験に必要な変更。
- 後続Phaseで対応すべき事項。

大規模なコード監査や全MPI機能の詳細レビューは必要ない。

### 9.2 Local environment survey

現在の開発環境について、以下の利用可能性と設定状況を確認する。

- Fortran compiler.
- MPI compiler wrapper.
- MPI implementation and launcher.
- OpenMP.
- NetCDF-Fortran.
- Current build configuration.

環境調査は既存設定、利用可能なコマンド、バージョン情報などの確認にとどめる。

MPI libraryのインストール、実際のMPI build、MPI programの実行はPhase 1以降とする。

### 9.3 Specification adjustment

本プロンプトの全体構想と現行コードの整合性を確認する。

必要に応じて、以下について具体的な仕様調整案を提示する。

- MPI対応buildの整備方法。
- Fortran Setupへの追加機能。
- MPI execution settingsの配置と命名。
- 2分割・4分割のMPI map preparation.
- Bifurcation parametersの扱い。
- Tutorial01から再利用する実験設定。
- ext02のディレクトリ・実験スクリプト構成。
- 各Phaseの作業範囲とAcceptance criteria.

確定済みのMaintainer方針は維持する。

科学仕様の変更や実装上の選択肢についてMaintainerの判断が必要な場合は、理由と推奨案を提示する。

単なる実装上の細部まで判断事項として列挙する必要はない。

### 9.4 Phase 1 implementation plan

Phase 1でMPI2-OMP1のシミュレーションを完走するために必要な最小限の作業を整理する。

実装対象、依存関係、利用する既存資産、想定される問題、必要な機能確認を明記する。

Phase 1のAcceptance criteriaは、現行Tutorial01相当の計算が実際に2 MPI processes、各1 OpenMP threadで完走し、期待されるOutput / Restartが生成されることを基本とする。

MPIが実際に使用されていることを確認する方法も提案する。

## 10. Deliverables

以下の場所に開発資料を整備する。

`tutorial/ext02-mpi_mekong/`

Inflow Schemeの開発で確立した段階的な開発方針とドキュメント構成を参考にする。

今回の成果物は以下とする。

1. ext02全体のTutorial / MPI development design specification.
2. Phase 0 Survey Report.
3. Phase 1 implementation plan.
4. Maintainer review and decision items.
5. 今回のPhase 0 instructionの開発履歴としての保存。
6. 必要最小限のResearch records.

ファイル名や配置は現行のTutorial development guidanceを確認して決定する。

同じ内容を複数のドキュメントに重複記載しない。

例えば、以下の構成が考えられる。

```text
tutorial/ext02-mpi_mekong/
└── design/
    ├── tutorial_design.md
    ├── survey_report.md
    ├── implementation_plan.md
    └── development_prompts/
        └── p00-mpi_development_survey.md
```

設計仕様と調査結果、将来の作業計画、歴史的な指示を区別する。

この段階で一般ユーザー向けの完成版READMEを作成する必要はない。

Research recordsは現行frameworkに従い、Phase 0で得られた重要な知識、設計判断、未解決事項を記録する。

既存のResearch recordsと開発資産を再利用し、重複するKnowledge Gapsを新たに登録しない。

## 11. Scope and development rules

Phase 0は明示的なL0のSurvey and design taskとする。

現行の以下のルールを参照する。

- `AGENTS.md`
- `cama-development` Skill.
- `large-model-refactoring` Skill.
- Applicable component-specific guidance.
- Tutorial development guidance.
- `research/README.md`.

現行のproject registration、working branchおよびapproval scopeを確認する。

今回の指示はPhase 0の調査・設計資料整備に限定する。後続Phaseの実装承認を意味しない。

以下は実施しない。

- Fortran source codeの変更。
- MPI Map generation codeの変更。
- Setup / build / execution scriptsの実装変更。
- MPI libraryのインストール。
- MPI region mapの新規生成。
- Fortran compilation.
- MPI simulation.
- Functional / regression / end-to-end tests.
- 新規テストやfixtureの作成。
- Global Mapを使用した実験。
- MaxMPI / small_basinsの新規検証。
- GEDATSU / MONOLISへの移行。
- 大規模なMPI algorithm redesign.

既存の標準Map、実験データ、ローカルbuild configurationは変更しない。

Phase 0の調査・設計に必要な静的確認のみを行う。

## 12. Completion and maintainer review

Phase 0の完了時には、以下を簡潔に報告する。

- 既存資産の再利用可能性。
- 現行v5で不足しているMPI関連機能。
- 本プロンプトの想定仕様からの修正提案。
- Phase 1のMPI2-OMP1実験に必要な作業。
- Maintainerによる判断が必要な事項と推奨案。
- 作成・更新したドキュメントとResearch records.

Phase 0の完了後は、Maintainerによる仕様確認を待つ。

自動的にPhase 1以降の実装へ進まないこと。