# MPI/OpenMP Development Phase 1 — Tutorial01 and System Setup Improvements

MPI対応開発のPhase 1の追加作業として、以下の2項目を実装してください。

1. Tutorial01で使用する河川ネットワークを標準の`nextxy.nc`に変更する。
2. `s01-setup_fortran.sh`を拡張し、MPI/OpenMP Hybridを標準的な推奨環境とするとともに、Launcher設定の保存・共通化、実行環境の動作確認、計算機リソース情報の表示を行う。

## 0. Development policy and scope

最新のリポジトリの`AGENTS.md`、関連コンポーネントの開発ルール、および以下のSkillを参照してください。

- `.agents/skills/cama-development/SKILL.md`
- `.agents/skills/large-model-refactoring/SKILL.md`

現在のMPI開発プロジェクトの作業ブランチと承認済みの作業範囲を確認し、既存の開発作業を継続してください。

今回のDevelopment LevelはL1（Functional Completion）とします。

既存実装を調査し、再利用できる部分は再利用してください。新規フレームワークの導入や、関連性の低いコンポーネントの全面的なリファクタリングは不要です。

---

## 1. Tutorial01: Use the standard river network

### 1.1 Background and rationale

Tutorial01はCaMa-Floodの基本的な利用方法を学ぶためのチュートリアルです。

`nextxy_noedge`は特殊な条件に対応した河川ネットワークであり、最初のチュートリアルで標準的に使用する必要性は低いと判断しました。

通常のユーザーが使用する河川ネットワークと、Tutorial01で使用する河川ネットワークを統一します。また、MPI版の領域分割に使用する河川ネットワークとの整合性も確保します。

### 1.2 Specification

Tutorial01で使用する河川ネットワークを以下に変更してください。

- Before: `nextxy_noedge.bin`、または現在使用しているnoedge版
- After: `map/mekong_15min/nextxy.nc`

Tutorial01の実行スクリプト、開発用reference workflow、設計仕様、ユーザーマニュアルなど、直接関係するファイルを確認し、必要な修正を行ってください。

MPI Mapの生成や領域分割で使用する河川ネットワークについても、Tutorial01のシミュレーションで使用する`nextxy.nc`と整合するようにしてください。

既存の`nextxy_noedge`データや、その特殊な河川ネットワークを意図的に使用している他の実験を削除・変更する必要はありません。

### 1.3 Other experiment settings

河川ネットワーク以外の実験設定は、原則として変更しないでください。

特に、Tutorial01では以下の方針を維持します。

- Runoff forcingはBinary形式を使用する。
- Model outputおよびRestartは標準でNetCDF形式を使用する。
- シミュレーション期間や物理パラメータなどは既存の設定を維持する。

### 1.4 Functional checks

既存のTutorial01 reference workflowを利用して、標準の`nextxy.nc`でシミュレーションが正常に実行できることを確認してください。

河川ネットワークそのものの変更なので、旧実験との数値的完全一致は要求しません。ただし、領域境界や河川接続の変更によって生じる結果の違いについて、必要な範囲で確認してください。

MPI Map生成との整合性についても確認してください。

既存のreference output、expected output、sample figureなどに影響がある場合は、必要なものだけを更新してください。

---

## 2. Fortran setup: MPI/OpenMP Hybrid as the recommended environment

### 2.1 Basic design

`s01-setup_fortran.sh`を、単なるFortranコンパイラのセットアップではなく、CaMa-Floodのコンパイル環境と並列実行環境を確立するためのスクリプトとして整備します。

以下の4つの役割を持たせます。

- System Discovery
- Build Configuration
- Runtime Configuration
- Environment Verification

gfortranをバックエンドとするMPI Fortran wrapper（通常は`mpifort`）とOpenMPを組み合わせたHybrid構成を、MPIが利用可能な環境での標準推奨構成とします。

MPI版の実行ファイルで、以下の実行方式を利用できることを目指します。

| Execution mode | MPI ranks | OpenMP threads |
|---|---:|---:|
| Serial equivalent | 1 | 1 |
| OpenMP equivalent | 1 | N |
| MPI | N | 1 |
| MPI/OpenMP Hybrid | N | M |

ただし、MPIを必須の依存ライブラリとはしません。

MPIが利用できない環境では、従来のgfortran + OpenMPによる非MPIビルドを引き続き利用可能としてください。

既存の`config/Mkinclude`と`config/Mkinclude_mpi`は独立した設定として維持し、非MPI版やMap toolsのコンパイルに影響を与えないようにしてください。

### 2.2 Compiler and library detection

既存の`s01-setup_fortran.sh`には、GNU Fortran、OpenMP、NetCDF-Fortran、MPI wrapperおよびMPI Launcherの検出機能が実装されています。

これらを活用し、必要な部分のみを拡張してください。

MPI wrapperが利用可能であるだけではなく、実際に使用されるFortranコンパイラがgfortranであること、OpenMPとNetCDF-Fortranを組み合わせて使用できることを確認してください。

MPI wrapperとLauncherの実装が整合していることにも注意してください。

---

## 3. System resource discovery

### 3.1 Information to display

`s01-setup_fortran.sh`で、計算機の基本情報を取得し、ユーザーに分かりやすく表示してください。

表示項目は以下を基本とします。

| Item | Description |
|---|---|
| Operating system | OS名 |
| Architecture | x86_64、arm64など |
| Physical CPU cores | 物理CPUコア数 |
| Logical CPUs | 論理CPU数 |
| Available CPUs | 現在の実行環境から利用可能なCPU数 |
| Total memory | システムのメモリ容量 |
| Available disk space | CaMa-Flood配置先のファイルシステムの空き容量 |

取得可能であれば、OSやCPUの追加情報を簡潔に表示しても構いません。

### 3.2 Platform support

macOSとLinuxの両方を想定します。

OS標準のコマンドやシステム情報を利用してください。

例：

- Linux: `uname`, `lscpu`, `nproc`, `/proc/meminfo`, `df`
- macOS: `uname`, `sysctl`, `df`

以下の点に注意してください。

- 物理コア数と論理CPU数を区別する。
- HPCやコンテナ環境では、マシン全体のCPU数と実行環境に割り当てられたCPU数を可能な範囲で区別する。
- Slurmなどのジョブ割当て情報が取得可能な場合は、システム全体の情報と区別して表示する。
- 情報を正確に取得できない場合は、推測せずUnknownまたはUnavailableと表示する。
- リソース情報の取得失敗を理由として、Fortran setup全体を停止しない。
- 新たな外部ツールやPythonパッケージを必須としない。

### 3.3 Resource information is for reference

今回の段階では、リソース情報はユーザーへの表示のみとします。

CPU数やディスク空き容量などを永続的な設定ファイルとして保存する必要はありません。

また、最適なMPI rank数やOpenMP thread数の自動決定、性能予測、メモリ使用量の推定などは今回の作業範囲外とします。

---

## 4. MPI Launcher configuration and common launch mechanism

### 4.1 Design rationale

MPI Launcherの指定方法やオプションは、OS、MPI実装、計算機環境、ジョブスケジューラなどによって異なります。

これらの環境依存設定を個々のGOSHやTutorialに記述すると、ユーザーが計算機環境を変更するたびに、実験スクリプトの変更が必要になります。

したがって、マシン固有のLauncher設定を共通化し、実験スクリプトから分離します。

### 4.2 Configuration files

以下の構成を基本案とします。

```text
config/
    Mkinclude
    Mkinclude_mpi
    Launcher
    Launcher.example
```

- `Mkinclude`: ローカル非MPIコンパイル設定
- `Mkinclude_mpi`: ローカルMPI/OpenMP Hybridコンパイル設定
- `Launcher`: ローカル実行環境設定
- `Launcher.example`: Git管理されるLauncher設定例

既存のコンパイル設定ファイルの構成と管理方針は維持してください。

Launcherのファイル名や実装形式は、既存の構成を確認した上で、より自然な方法があれば調整して構いません。

ただし、マシン固有のLauncher設定をGit管理外とし、再利用可能なテンプレートをGitで管理する方針は維持してください。

### 4.3 Launcher settings

Launcher設定では、少なくとも以下を指定できるようにしてください。

- Launcher command
- MPI rank数を指定するオプション
- Launcher固有の追加オプション

例えば、Bash形式では以下のような設定が考えられます。

```bash
MPI_LAUNCHER="mpiexec"
MPI_NP_FLAG="-n"
MPI_LAUNCHER_OPTS=()
```

実際の実装では、既存スクリプトのShell互換性やmacOSでの動作を考慮してください。

複数の追加オプションや空白を含む引数を適切に扱えるようにし、不必要な`eval`などは使用しないでください。

### 4.4 Supported launcher configurations

以下のような環境に対応できる設計とします。

| Environment | Typical launcher |
|---|---|
| macOS + OpenMPI | `mpirun -np` |
| Linux + OpenMPI | `mpirun -np` |
| Linux + MPICH | `mpiexec -n` |
| HPC + Slurm | `srun -n` |
| Other HPC systems | User-defined settings |

一般的なワークステーション環境では、利用可能なLauncherを検出して候補を提示してください。

HPC固有のLauncherや追加オプションは、ユーザーが設定できるようにしてください。

すべてのHPC環境での自動判定や実機検証は今回要求しません。ジョブ割当て外で不適切なMPI実行を試みないようにしてください。

### 4.5 Separate machine-specific and experiment-specific settings

以下の設定を明確に分離してください。

**Machine-specific settings:**

- MPI Launcher
- Rank count option
- Machine-specific launcher options

**Experiment-specific settings:**

- MPI rank数
- OpenMP thread数
- 使用する実行ファイル
- シミュレーションの入力・出力・物理設定

GOSH側では、例えば以下のように並列実行規模を指定します。

```bash
NMPI=4
NOMP=2
```

実際の起動部分では、共通のLauncher処理を利用します。

```bash
cmf_launch "${NMPI}" "${NOMP}" ./MAIN_cmf_mpi
```

上記の変数名や関数名は実装イメージです。既存のMPI実験スクリプトとの整合性を優先してください。

共通Launcher処理は、以下の両方から利用できるようにしてください。

- s01におけるMPI/OpenMP動作確認
- Phase 1のMPIサンプルシミュレーション

テストで確認したLauncher設定を、実際のCaMa-Floodの起動にも使用することが重要です。

MPI実行時には、指定されたrank数とOpenMP thread数を正しく反映し、実行ファイルの終了ステータスも適切に呼び出し元へ返してください。

---

## 5. MPI/OpenMP Hybrid smoke test

### 5.1 Current implementation

既存の`s01-setup_fortran.sh`には、MPI、OpenMP、NetCDF-Fortranの複合テストが実装されています。

現状では、おおむね以下の構成で確認しています。

```bash
OMP_NUM_THREADS=1 mpiexec -n 2 ./mpi_combined_check
```

ただし、OpenMPの実際の複数スレッドによる並列実行までは確認していません。

既存のテストを再利用し、MPI/OpenMP Hybridの実動作確認に拡張してください。

### 5.2 Test specification

標準のHybrid smoke testは以下とします。

```text
MPI ranks:       2
OpenMP threads:  2 per rank
```

小規模なFortranテストプログラムを使用して、以下を確認してください。

- MPI wrapperによるコンパイル・リンク
- Launcherによる複数MPI rankの起動
- 指定したMPI rank数の取得
- OpenMP parallel region内での実際のthread数の取得
- MPI rank間の簡単な通信またはcollective operation
- MPI/OpenMPの同時利用
- NetCDF-Fortranとの互換性

`omp_get_max_threads()`の値を確認するだけではなく、実際のOpenMP parallel regionが指定されたthread数で実行されていることを確認してください。

MPI通信の確認は、簡単な`MPI_Allreduce`などで十分です。

MPIのthread support levelについては、CaMa-Flood本体が要求するMPI呼び出し方式に合わせて確認してください。

NetCDFについては、既存のread/write checkおよび複合テストを活用し、並列NetCDF I/Oなど今回必要でない機能を新たな要件としないでください。

### 5.3 Test execution policy

これは計算環境の健全性を確認するためのSmoke Testであり、性能ベンチマークやCaMa-Floodの科学的検証ではありません。

テストは以下の方針とします。

- CaMa-FloodのMapやRunoffデータを必要としない。
- 一時ディレクトリで実行する。
- 短時間で完了する。
- テスト結果と失敗時の診断情報を表示する。
- 実際のシミュレーションで使用する共通Launcher処理を利用する。
- 利用可能なCPU数やジョブ割当てが不足する場合は、無理に2 × 2の実行を強制せず、縮小テストまたはSkipとする。
- 縮小テストで確認できなかった機能をPASSと表示しない。

MPI環境が利用できない場合やMPI Launcherの動作確認に失敗した場合でも、非MPI版のセットアップは継続できるようにしてください。

コンパイル可能であることと、並列実行可能であることは区別して報告してください。

---

## 6. Setup workflow and configuration management

`s01-setup_fortran.sh`の全体構成を、概念的には以下の流れとしてください。

1. System information discovery
2. Compiler and library detection
3. Build environment checks
4. MPI Launcher detection and configuration
5. MPI/OpenMP Hybrid smoke test
6. Configuration generation and activation
7. System and setup summary

既存の処理構成を活かし、不要な全面書き換えは避けてください。

生成・保存する設定は以下を基本とします。

```text
config/Mkinclude
config/Mkinclude_mpi
config/Launcher
```

既存の設定ファイルがある場合は、自動的に上書きせず、既存設定の利用または更新をユーザーが選択できるようにしてください。

既存の候補ファイル生成、確認、バックアップ、設定有効化の仕組みは可能な限り再利用してください。

非対話モードでは既存のdiagnostics-onlyの方針を維持し、ローカル設定を無断で変更しないでください。

---

## 7. User-facing summary

セットアップの結果をユーザーが容易に理解できるよう、最後に簡潔なサマリーを表示してください。

以下は表示イメージです。実際の表示形式は既存スクリプトのスタイルに合わせてください。

```text
=== CaMa-Flood v5 System Summary ===

System Information
  OS:                     Linux
  Architecture:           x86_64
  Physical CPU cores:     16
  Logical CPUs:           32
  Available CPUs:         32
  Total memory:           128 GB
  Available disk space:   1.8 TB

Compiler and Library
  GNU Fortran:            PASS
  OpenMP:                 PASS
  NetCDF-Fortran:         PASS
  MPI Fortran:            PASS

Execution Environment
  MPI Launcher:           mpiexec -n
  MPI execution:          PASS
  MPI/OpenMP Hybrid:      PASS
  Hybrid smoke test:      2 ranks x 2 threads

Recommended Build
  GNU Fortran + MPI/OpenMP Hybrid

Configuration Files
  config/Mkinclude:       Ready
  config/Mkinclude_mpi:   Ready
  config/Launcher:        Ready
```

実際の確認結果に応じて、PASS、FAIL、SKIPPED、Unavailableなどを使い分けてください。

設定ファイルの状態についても、生成済み、既存設定を維持、未生成などを正確に表示してください。

---

## 8. Application to the existing MPI sample workflow

Phase 1で作成したMPI実験スクリプトについて、Launcher設定と起動処理を今回整備した共通方式に変更してください。

実験スクリプトにはMPI rank数、OpenMP thread数などの実験固有の設定を残し、マシン固有のLauncher設定は共通設定から取得するようにしてください。

Tutorial01の標準河川ネットワークへの変更と、MPI Map生成・MPI実験の整合性も確認してください。

今回の段階で、すべての既存GOSHやTutorialをMPI対応に変更する必要はありません。

---

## 9. Documentation and development records

以下のドキュメントについて、今回の仕様変更に直接関連する部分を更新してください。

- `config/README.md`
- Root READMEのsetup説明（必要な場合）
- Tutorial01の設計仕様およびユーザーマニュアル
- MPI開発プロジェクトの設計仕様・開発計画
- MPIサンプル実験の説明

特に、以下の設計判断とその理由を記録してください。

- Tutorial01で特殊なnoedge版ではなく標準河川ネットワークを使用する理由
- MPI/OpenMP Hybridを推奨構成としながら、非MPI版を維持する理由
- コンパイル設定、Launcher設定、実験設定を分離する理由
- s01でコンパイルだけでなく実行環境の動作も確認する理由
- システムリソース情報は表示するが、実験の並列実行規模を自動決定しない理由

既存の正本ドキュメントを更新し、同じ仕様の説明を複数箇所に重複して追加することは避けてください。

開発記録は既存のAI Development Workflowおよびresearch/の運用ルールに従って整備してください。

---

## 10. Acceptance checks and completion criteria

Development Level L1として、以下の機能確認を行ってください。

1. Tutorial01が`nextxy.nc`を使用して正常に実行できる。
2. Tutorial01とMPI Map生成で使用する河川ネットワークが整合している。
3. s01がシステムリソース情報を表示できる。
4. MPI/OpenMP/NetCDFのHybrid smoke testが利用可能な環境で正常に動作する。
5. Launcher設定が保存され、再利用できる。
6. Phase 1のMPIサンプル実験が共通Launcher処理を使用して起動できる。
7. MPIが利用できない場合でも非MPIセットアップを継続できる。
8. 既存ローカル設定が無断で上書きされない。
9. 関連する仕様書、README、開発記録が実装と整合している。

利用可能なローカル環境で、代表的な機能確認を行えば十分です。

macOS、Linux、HPCのすべてで実機テストする必要はありません。確認できなかった環境や機能については、その制約を明示してください。

### Out of scope

以下は今回の作業範囲外とします。

- 全GOSH・全TutorialのMPI対応
- MPI領域分割アルゴリズムの新規改良
- 科学計算アルゴリズムの変更
- 網羅的なMPI数値再現性検証
- 性能ベンチマークおよびスケーリング評価
- 最適なMPI rank数・OpenMP thread数の自動決定
- HPCジョブスクリプトの自動生成
- MPIライブラリの自動インストール
- Release-level validation

---

## 11. Work report

作業完了後、以下を簡潔に報告してください。

- Existing implementation and survey findings
- Implemented changes
- Launcher configuration and common launch interface
- Modified files
- Functional check results
- Unverified environments or remaining limitations
- Important design decisions and open questions

既存の開発プロジェクトの承認済み範囲内で実装と機能確認を進め、リポジトリのルールに従って開発記録を更新し、コミット・プッシュしてください。

今回のL1の完了条件を満たした時点で作業を終了し、追加の改善項目が見つかった場合は、必要に応じて後続Phaseへの申し送りとしてください。