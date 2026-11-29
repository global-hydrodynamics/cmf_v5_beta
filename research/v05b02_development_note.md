# CaMa-Flood v5 β02 開発分析ノート

- 作成日：2026-11-29（日本時間）
- 対象期間：2026年11月20日～11月29日
- β01基準：`v5b01-r1`（`2c26374403f884833e11ae40d12afcb8aab14439`、2026-11-20）
- 位置付け：研究室内向けの開発分析ノート。β01で整備した基盤からβ02に向けて進んだ技術変更と設計意図を振り返る。リリース準備状況や個々のテスト結果を記録する文書ではない。

## 要旨

CaMa-Flood v5 β01では、モデル本体、変数定義、前処理、実行例、可視化、チュートリアル、配布方法を整理し、継続的な開発の基盤を整えた。β02では、その基盤を実際の利用経路に適用し、Mapのデータ契約と処理手順を一貫させること、利用者・開発者が同じ仕様を参照できること、AI支援開発の範囲と確認方法を適切に制御することに重点を置いた。

大きな進展は、NetCDF-first Mapの具体的なファイル・メタデータ仕様を定め、前処理から可視化、Tutorial、モデル実行までの参照先を揃えたことである。PythonによるMapツールを並行実装・比較した後、維持対象の前処理Shellから利用する実行経路をPythonへ移し、Fortran実装は参照用に保存した。チュートリアルやVisualizationも新しいMap契約へ更新し、古いBinary互換経路は必要な場所に残した。

同時に、Package BuilderによってGit管理ソース、大容量の追加データ、生成パッケージの役割を分け、AI開発では作業規模と科学的リスクに応じた調査・検証の境界を明確にした。これらは開発・保守・再利用の土台を前進させたが、作業効率の向上を定量的に示すものではなく、個々の科学機能の妥当性を包括的に保証するものでもない。

## 1. β02の開発方針

β01は、既存の水理計算を保ちながらv5のコード構造、入出力、変数レジストリ、前処理、サンプル実行、可視化、開発記録を独立して改善できる状態にする段階だった。一方、初期のNetCDF対応だけでは、メタデータやファイル配置が旧形式と併存し、個々の利用側で読み込み規則が揺れる余地が残っていた。

β02では、形式を導入するだけでなく、生成・利用する各コンポーネントが同じデータ契約に従うことを重視した。既存の科学計算を不必要に変更せず、名前付きのメタデータ、明示的な変数定義、局所的な互換境界によって、どの値がどの格子・用途を表すかを追いやすくする方針である。

また、継続的な小規模修正のたびにリポジトリ全体を調査・検証するのではなく、対象機能、関連コンポーネント、配布ユーザーワークフローを異なる保証段階として扱う方向へ進んだ。科学的なリスクは別軸として残し、検証の深さを調整しても、無関係な作業範囲まで広げない考え方を明文化した。

## 2. 主要な技術的変更と設計意図

### 2.1 Map仕様を生成側から利用側まで共通化

β01のNetCDF対応を、維持対象ワークフローの標準契約へ具体化した。主な形式は次のとおりである。

| 対象 | β02で標準化した形式 | 設計上の意図 |
| --- | --- | --- |
| Map geometry | `params.nml` | 格子寸法・解像度・領域を名前付きのNamelistで表し、FortranとPythonの双方から同じ設定を読めるようにする。 |
| Input Matrix geometry | `diminfo_<ROFFTAG>.nml` | モデル格子とRunoff入力格子の情報を分け、各領域の意味を明示する。 |
| High-resolution tile inventory | `location.csv` | タイル境界・配列寸法を列名付きで記録し、固定位置や暗黙の順序への依存を減らす。 |
| Bifurcation source and results | `bifori.csv`, `bifprm.csv`、対応NetCDF | 河道幅とOverland幅を区別し、列名から値の役割を読み取れるようにする。 |
| Allocation results | 名前付きCSV | GRDC、ダム、その他の割当結果を列名で参照できるようにする。 |
| Map rasters and Input Matrix | 個別NetCDFファイル | 配列・変数を明示した形式を維持対象の標準処理経路で使う。 |

重要なのは、ファイル拡張子を揃えることだけではない。DIMINFOではモデル格子と外部Runoff格子を別グループとして表現し、INPMATの生成・読み込み側がそれぞれの地理範囲を取り違えないようにした。Bifurcationでは`riv_width`と`ovl_width_N`を別の物理層として扱い、設定値をOverland層数として定義した。これらは入力契約の明確化であり、水理計算式や河道・分岐アルゴリズムを変更するものではない。

NetCDF-firstはBinaryを一律に廃止する方針ではない。既存のBinary MapやCTL、変換経路は、明示的に選択する互換ワークフローとして維持する。通常のv5処理は標準形式を直接読み書きし、レガシー形式との変換・復元は`script_format_conv/`などの境界に置く。これにより、通常経路に複雑な自動判定や個別の旧形式パーサーを増やさずに、既存資産も保持できる。

### 2.2 Map前処理をPython実装と共通Shell経路に整理

Map解析・パラメータ生成・領域処理・形式変換について、Fortranプログラムに対応するPython実装を用意し、既存のMekongデータ等で比較する開発段階を設けた。その後、維持対象の`script_params/`、`script_region/`、`script_format_conv/`のShellワークフローはPython実装を呼ぶ経路へ移行し、Fortranコードは`legacy_fortran/`に比較・参照用として保存した。

この設計は、Pythonを無条件に科学的に優れた実装とみなすためではない。既存アルゴリズムと数値・インデックス規約を保ちながら、配列処理、NetCDF、CLI、保守性を一つの実行経路で扱うためである。比較結果は試験したデータと処理範囲に対する根拠であり、全データ規模での普遍的な同等性や性能を意味しない。性能記録と未解決の適用範囲は、移行状況・ベンチマーク文書に分けて残す。

共通Shell関数、標準化した初期化・エラー報告・進捗表示、共通コードの参照方法を整え、Mapローカルの実行例と共有ツールの責任範囲を分けた。高解像度Mapの選択も共通化し、解像度ごとに異なる変数設定を各ラッパーへ重複記述しない構成にした。人が変更する実験・データ設定はShellの`User settings`に示し、科学処理はPythonに置く規約も加えた。

### 2.3 実行環境・共通ツールの接続を整備

モデルとMapの幾何情報を読む周辺ツールを新しいNamelist契約に合わせた。Binary出力・Restart向けCTL生成など、Binaryを使う後続処理も`params.nml`およびDIMINFOからモデル格子を解釈できるようにし、NetCDF-firstのMapを使った実行の途中に旧`params.txt`を必須とする依存が残らないようにした。

Python環境では、標準依存関係の導入後に起きるバイナリ互換性問題に対し、既存環境をその場で壊しながら降格するのではなく、検証済みの2024環境を別の仮想環境で組み立て、利用可能な状態になってから切り替える方針を採った。2022・2020のプロファイルは互換性調査資料として区別し、通常のβ02環境選択で自動採用する範囲とは分離した。これは依存環境の再現性・復旧性を高める設計であり、すべてのOS・Python世代で同じ環境が動くと主張するものではない。

河川深のダウンスケーリングは共有ツールとして独立させ、Guide01には共通実装のコピーを内包する方針を定めた。共通版を保守の正本としつつ、Tutorialのコピーは実行時にリポジトリのツールへ依存しない。その代わり、コピー元コミットと内容を記録し、将来の更新を自動反映とはみなさない。こうして、教材の単独実行性と共通実装の追跡可能性を両立させた。

### 2.4 TutorialとVisualizationを同じMap契約へ移行

β01で整えた教材・可視化基盤を、β02の現行Mapファイル配置とメタデータへ適合させた。Tutorial01では月別Binary Runoffを保持しつつ、NetCDF Map、Input Matrix、モデル出力、Restartを使う構成へ整理した。Tutorial02では複数実験の比較内容を維持してMap可視化の読み込み経路を更新した。Guide01ではControlとDeep Channelの実験や`rivhgt`変更の教育内容を保ちながら、現行MapとTutorialローカルのDownscalerへ接続した。

Visualizationでは、`params.nml`、`location.csv`、Mapルートおよび解像度ディレクトリのNetCDFを共通の読み込み契約として扱うようにした。Map Explorerの地図探索・高解像度タイル認識や、River Map・出力解析の読み込みをその契約に合わせ、旧形式が必要な処理は明示的な互換経路として区別した。既存の科学的な図の意味や表示方法を保ち、ファイル形式移行を理由とする可視化アルゴリズムの変更を避けた。

Tutorial11では、ライン川洪水イベントを題材に、イベント情報の調査、観測流量・衛星浸水データの整備、モデル実験、ハイドログラフ・ピーク時刻・浸水域の比較をつなぐケーススタディをまとめた。Step24を浸水域ダウンスケーリングと科学的解釈までを含む最終解析段階とし、Step31で個別ステップの知見を統合した。これはイベント評価プロトタイプが一連の研究工程を扱えることを示す事例であり、完成した汎用ベンチマーク指標や正式な定量性能評価を意味しない。

さらに、各Tutorialの`README.md`を学習者向けマニュアルとする命名規則を整えた。開発仕様書と学習者向け説明の役割は分けたまま、GitHub上でTutorialを開いた際に実行手順が直接見つかる構造とした。

### 2.5 配布構成をデータ契約に合わせて分離

Package Builderでは、Gitリポジトリ、Package Additional Data、生成される配布パッケージを別の管理対象として扱う設計を具体化した。Git側からはコミット済みソースをクリーンな木へ抽出し、追加データはCSVカタログの選択規則に従って配置し、生成物には入力コミットやファイル構成を追えるManifestを付ける。開発環境のローカルMapコピーを、外部追加データストアや配布物と混同しないことが中心的な原則である。

追加データカタログは各Mapをディレクトリ単位で記載し、個別ラスタを大量に登録しない。そこに置かれた`script_*`のうち、そのMapデータの生成に用いたスクリプト群も、生成来歴としてMapデータとともに保持する。配布対象にあるBinaryも、NetCDFの同等品が存在することだけを理由に除外しない。これは配布時にどのファイルを選ぶかという方針であり、研究開発用ディレクトリからBinaryを削除する判断とは別である。

この分離はパッケージ作成の操作を開発中のデータ編集から切り離し、どのソースと追加データを組み合わせたかを追跡しやすくする。一方、データの出典・ライセンス・再配布条件の確認は、ファイルをカタログへ登録したことだけでは確定しない。

## 3. AI協働開発方法の改善

β01では、Human–ChatGPT–Codexの協働を広範なリファクタリングの中で試行し、必要な調査・検証が毎回過剰に広がり得ることも課題として捉えた。β02では、役割の境界と開発時の参照先を、実際の作業で再利用できる形に整えた。

- **研究者・Maintainer**は、科学的・設計上の判断、優先順位、互換性方針、作業範囲を決定する。
- **ChatGPT**は、既存資料のレビュー、設計論点の整理、Codexへの実装指示の構成を支援する。
- **Codex**は、承認された範囲でソース調査、実装、指定された確認、変更記録を行う。

この役割分担は作業の事実に基づく運用上の説明であり、AIによる自律的な科学判断や、作業時間の削減を定量的に実証したものではない。

`cama-development`はリポジトリ規則と担当コンポーネントのガイドへ案内し、`cama-visualization`などの専門Skillは固有の実装判断を補い、`large-model-refactoring`は開発段階と科学的リスクに応じて作業・保証範囲を定める構成になった。特にDevelopment Levelを、単なるテスト件数ではなく達成する保証として整理した。

| Level | 目指す保証 | 主な対象範囲 |
| --- | --- | --- |
| L0 | 局所修正・探索 | 指定された問題。静的確認を基本とし、機能確認は利用者に委ねる。 |
| L1 | 対象機能の動作 | 対象機能と直接必要な依存。周辺全体の回帰確認は自動で追加しない。 |
| L2 | 関連コンポーネントへの影響 | インターフェースやデータ契約から合理的に影響する範囲。 |
| L3 | 配布物と利用者ワークフロー | クリーン環境、対応環境、配布内容、再現性を含む実利用経路。 |

科学的リスクはDevelopment Levelとは独立に扱う。単位・座標・欠損値や数値演算に影響する変更なら、L1でも対象機能に必要な深い根拠を求めるが、それを理由に無関係な機能まで検証対象へ加えない。これにより、小さな修正、機能完成、統合安定化、配布確認を混同せず、まとまった変更群に適切な確認を割り当てやすくした。

PythonのDesign/Style、TutorialのShell設定規約、開発ルール索引も整え、AIだけが理解できるプロンプトではなく、研究者が直接設定を変更・実行し、AIなしでも定常操作できるワークフローを目指した。`research/`はTask、Decision、Validation、Eventsを通じて開発判断と証拠を蓄積し、後続作業が過去の根拠へ戻れるようにする。ただし、形式的な記録が科学的レビューの代替になるわけではない。

## 4. β02の到達点と今後の展開

β02では、β01で別々に整えたコード・データ・文書を、実際に接続する利用経路へ広げた。具体的には、Mapの名前付きデータ契約、Pythonベースの維持対象前処理、現行形式に沿ったモデル周辺処理、Tutorial・Visualizationの更新、追加データを分離するPackage Builder、作業保証を明示するAI開発Skillが形成された。共通の設計意図は、科学的意味を保ったまま、データ・処理・判断の境界を明示することである。

今後も重要なのは、新しいMapや外部データを標準契約へ接続する際、単に変換できるかだけでなく、単位、時間意味、格子、欠損値、分岐層などの解釈を維持できることを示すことである。Python移行では、代表データで確認した結果と未評価の規模・環境を区別し、必要に応じて最適化や対応範囲の判断を続ける。イベント評価では、今回の探索的ケーススタディを、観測とモデルの時間・空間対応や有効観測範囲を明確にした再利用可能な評価へ発展させる余地がある。

これらは次段階で取り組む技術・科学上の課題であり、β02配布準備の残作業や一時的な実行状況ではない。β02の意義は、すべての機能を最終完成させたことではなく、標準契約のもとで拡張・検討を続けられる開発経路を増やした点にある。

## 5. まとめ

β01はCaMa-Flood v5を独立して開発する基盤を作り、β02はその基盤をMap生成からモデル実行、チュートリアル、可視化、配布までの接続へ進めた。メタデータと表形式を名前付き契約へ揃え、NetCDF-firstの通常経路とBinary互換境界を分けたことは、実装とデータの意味を共通に追うための設計変更である。

また、AI協働では、研究者の判断を中心に置きながら、作業範囲、開発段階、科学的リスク、記録責任を明示する方向へ進んだ。こうした整備は将来の保守と研究の再現に寄与する可能性があるが、その効果や科学的妥当性は、今後の個別利用と評価によって確かめる必要がある。

## 参考資料

### β01からの継続とMap契約

- [CaMa-Flood v5 β01 開発分析ノート](v05b01_development_note.md)
- [Mapメタデータ仕様](../variable_table/map_metadata_spec.md)・[Map変数レジストリ](../variable_table/map_variables.csv)
- [Map前処理の共通規約](../docs/preprocessing_code_conventions.md)・[Map tools README](../map/tools/README.md)
- [Map Python移行状況と比較記録](../map/tools/python_migration_status.md)
- [DT-0208: Map geometryメタデータ移行](records/DT-0208.md)、[DT-0209: `params.nml`](records/DT-0209.md)、[DT-0210: DIMINFO Namelist](records/DT-0210.md)、[DT-0211: `location.csv`](records/DT-0211.md)
- [DT-0212: Bifurcation幅層の分離](records/DT-0212.md)、[DT-0213: `bifori.csv`](records/DT-0213.md)、[DT-0214: Allocation CSV](records/DT-0214.md)

### 実行・チュートリアル・配布

- [Python Design](../docs/python_design.md)・[Python Style](../docs/python_style.md)
- [Python依存関係互換性監査](../docs/python_legacy_compatibility_handoff.md)
- [Package Builder README](../package/README.md)・[Package Additional Data Catalog](../package/package_data.csv)
- [Development and Distribution Design](../docs/development_and_distribution_design.md)
- [Tutorial01 Design](../tutorial/tutorial01-get_started/tutorial_design.md)、[Tutorial02 Design](../tutorial/tutorial02-mekong_netcdf_4exp/tutorial_design.md)、[Guide01 Design](../tutorial/guide01_workflow_example/tutorial_design.md)
- [Tutorial11 scientific results case study](../tutorial/tutorial11-event_evaluation/AI_survey_report/00_scientific_results.md)
- [Visualization development guide](../visualization/repository_development_guide.md)・[Map Explorer README](../visualization/map_explorer/README.md)

### AI協働開発と研究記録

- [Human–AI development workflow](../docs/ai_development_workflow.md)
- [`cama-development` Skill](../.agents/skills/cama-development/SKILL.md)、[`large-model-refactoring` Skill](../.agents/skills/large-model-refactoring/SKILL.md)、[`cama-visualization` Skill](../.agents/skills/cama-visualization/SKILL.md)
- [DT-0237: Development Levelの保証範囲](records/DT-0237.md)、[DT-0249: β02旧Map参照監査](records/DT-0249.md)
- [Research記録の運用規約](README.md)
