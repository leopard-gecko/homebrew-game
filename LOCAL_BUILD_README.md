# Rogue for macOS — ローカルビルドとリリース

GUI版・CUI版をMac上でビルドし、GitHub Releaseの非公開下書きを準備するための手順です。ビルドとRelease下書きの作成はMac上で行い、公開後のFormula更新のみGitHub Actionsを使用します。

## リリースまでの操作手順

1. **ビルド時に版数を入力する。** `Build_Rogue_for_macOS.command` の起動時に新しい版数（例：`0.69`）を入力します。Returnだけなら変更しません。`gui/Info.plist` の `CFBundleShortVersionString` がGUI・CUI共通の唯一の版数指定元です。必要に応じて `gui/docs/始めにお読みください.html` の更新履歴は手動で編集します。
2. **ローカルでビルドする。** 10種類の各Rogueの最新公開Releaseを必ず取得し、ソース指定と同梱LICENSEを自動更新します。両CPU向けのゲーム、Universal Binary、GUI版ZIP、CUI版tar.gzを生成します。成功時のみ、版数・固定コミット・LICENSEの変更を対象限定で自動コミットします（**pushはしません**）。失敗時は固定コミット・LICENSEを元に戻し、入力した新しい版数は `Info.plist` に残ります。
3. **完成品を確認し、その他の変更をコミットする。** GUI・CUIの動作をMacで確認し、GUI・CUIソース、案内書、ビルド補助スクリプトなど、上記以外の変更があれば必要に応じて手動でコミットします。
4. **GitHubへ同期して非公開Release下書きを作る。** `Prepare_Rogue_for_macOS_Release.command` をダブルクリックします。未送信コミットの一覧を確認し、`PUSH master`（実際の標準ブランチ名に応じた表示）と入力すると通常のpushを行います。その後、GitHubのRelease用主要ソースを照合し、表示されたタグ名（例：`v0.69`）を入力して非公開下書きを作ります。既存タグ・Releaseは上書きしません。
5. **GitHubのWeb画面でReleaseを公開する。** 下書きに添付されたGUI・CUI・Homebrew GUI用アーカイブを確認してから、手動で公開します。公開後はGitHub Actionsがランチャー用Formula 2本を自動更新します。

※ 版数を変えずにHTMLの更新履歴などを修正した場合も、配布ZIPに反映するには再ビルドが必要です。

## 準備とビルド

Apple Silicon MacにXcodeまたはXcode Command Line Toolsを用意してください。最新Releaseの確認にはGitHubへのネット接続が必要です（公開情報の参照はGitHub CLI認証不要）。ビルドはApple Siliconのネイティブ開発ツールで行い、`-arch` オプションでarm64版とIntel（x86_64）版をそれぞれ作成します。**ビルド自体にはRosettaは不要**ですが、Apple Silicon MacでIntel版を実行して動作確認する際にはRosettaが必要です。ゲームの取得先と固定コミットは `gui/build/sources.json` に記載しています。初回のソース取得にはネット接続が必要な場合がありますが、取得済みソースはキャッシュから再利用できます。

```bash
# ビルド環境の検査のみ
bash Build_Rogue_for_macOS.command --check-only

# GUI・CUIをすべてビルド（収録ゲームは最新Releaseへ自動更新）
bash Build_Rogue_for_macOS.command

# 版数を直接指定してビルド（対話プロンプトなし）
bash Build_Rogue_for_macOS.command --set-version 0.69

```

版数入力は空欄のReturnで変更なしとなります。通常ビルドでは10種類の最新公開Releaseを常に採用し、古い固定ソースを使う選択肢はありません。GitHubとの通信やLICENSE取得に失敗した場合は、古い版で代替せずに停止します。ゲームの更新状況についての確認入力もありません。`--check-only` は開発環境の検査専用で、版数変更・最新版取得・コミットは行わず、`--set-version` と併用できません。Git管理外のZIP展開版では自動コミットを省略します。`Info.plist` に版数以外の差分や既存のステージ済み変更がある場合、誤コミット防止のため停止します。Gitコミットには `git config user.name` / `git config user.email` の設定が必要です。

完成品は `~/Downloads/Rogue_for_macOS_Builds/Rogue_for_macOS_<版数>/` に保存されます。同じ版数で再ビルドした場合は、このフォルダ内の完成品3ファイルと `build.log` を更新し、同じような日時付きフォルダは増やしません。Release準備済みファイルなど、それ以外の項目は削除しません。

ビルド中の `stage1/`・`stage2/`・CPU別バイナリ・展開検証用ファイルはシステムの一時領域で生成し、**成功後に自動削除**します。失敗時には、原因調査のため一時作業を `~/Downloads/Rogue_for_macOS_Builds/Failed_Build_日時/` に保存します。ソースキャッシュは従来どおり保持します。

| 完成品 | 内容 |
| --- | --- |
| `Rogue_for_macOS_Universal.zip` | `Rogue.app`、HTML案内書2点、`LICENSE/` |
| `rogue-mac-<版数>.tar.gz` | CUIランチャーの配布ファイル |
| `SHA256SUMS` | 配布アーカイブのSHA-256 |

必要な場合は、`gui/build/build-local-native.sh`（CPU別ビルド）と `gui/build/package-local-release.sh`（Universal化・配布物作成）を個別に利用できます。普段はルートの起動ファイル1つで十分です。

## Release準備

GitHub CLIを使う場合は、事前に `brew install gh` と `gh auth login` で準備してください。下書き作成時にはGitHubへの書き込み権限が必要です。

```bash
# GitHubに書き込まず、完成品を検証してRelease用ファイルを準備
bash Prepare_Rogue_for_macOS_Release.command --dry-run

# 未送信コミットを確認してpush、主要ソース照合後に非公開下書きを作成
bash Prepare_Rogue_for_macOS_Release.command
```

通常は現在の版数の `Rogue_for_macOS_<版数>/` を使用します。別のビルドを指定する場合は `--build <ビルドフォルダ>` を使います。旧方式で作成した `Local_Stage3_日時/` も指定できます。新方式の完成品が存在しない場合は、旧方式の最新フォルダも参照できます。Release用のZIP、tar.gz、`SHA256SUMS`、`RELEASE_NOTES.md`、Formula更新候補は、対象ビルド内の `release-ready/`（既存の場合は番号付き）に保存されます。

各ゲームの最新Releaseタグが指すコミットからLICENSE原文を取得し、同梱文書を同期します。上書き対象に未コミット変更があれば停止します。案内書の本文は手動確認が必要であり、ライセンスの変更内容・再配布条件も公開前に確認してください。ビルド途中で失敗した場合は、今回更新した固定コミット・LICENSEを元に戻します。ビルド成功後のGitコミットに失敗した場合は成果物と変更済みファイルを保持し、Git操作の修正を促します。GitHubへのpushはRelease準備時の確認後です。

Release準備時は、標準ブランチ上で追跡対象の変更がすべてコミット済みであり、Git未登録の追加ファイルもないことを確認します（今回追加した内部スクリプト3本もGitへの登録が必要です）。GitHub側が先行している場合は自動マージせず停止します。push前には未送信コミット全体の一覧と変更ファイルを表示し、確認入力を求めます。**版数変更以外のコミットも含まれる可能性があるため、表示内容を必ず確認してください。** `--yes` は無人でのpushを許可せず、未送信コミットがあれば停止します。Git管理外のZIP展開版ではpushを省略し、従来どおりGitHub側の照合だけを行います。

GitHubとの自動照合はGUI・CUIとHomebrew配布に必要な主要ソースが対象です。ほかの変更もRelease公開前にGitHubへ反映してください。`--dry-run` ではGitHubとの照合・push・下書き作成を行いません。Releaseは自動公開されません。

## エラー時・配布時の注意

- **Intel版のコンパイルで `libxcrun.dylib` のアーキテクチャエラーが出る場合：** 旧スクリプトはRosetta経由で `/usr/bin/cc` を実行していたため、Intel版の開発ツールが含まれないXcode/Command Line Toolsでは失敗していました。修正後はarm64ネイティブの開発ツールで両CPU向けにコンパイルするため、Intel版の `xcrun` を起動しません。`--check-only` で両CPUのコンパイルが成功するか確認してください。
- Xcode/Command Line ToolsやmacOS SDKが対象CPUをサポートしない場合は、`--check-only` のコンパイル検査が失敗します。対応するXcode/Command Line Toolsを導入・選択してください。Universal Binaryの検証を省略して配布することはありません。

- ビルドのログは `Rogue_for_macOS_<版数>/build.log`、Release準備のログは同じフォルダの `release.log` に保存されます。失敗したビルドは `Failed_Build_日時/` に調査用ログ・中間データを保持します。
- `--check-only`、`--dry-run` の成功は、実ビルドやGitHubへの下書き登録の成功を意味しません。
- GUIアプリは**アドホック署名**です。Developer ID署名・Apple公証は行っていません。配布前にMacで実際の起動を確認してください。

## Homebrew GUI版の自動Release準備

`Prepare_Rogue_for_macOS_Release.command` は、GUI ZIPとCUI tar.gzに加えて `rogue-gui-<version>-src.tar.gz`、`rogue-gui.rb`、`rogue-mac.rb` を同時に生成します。`SHA256SUMS` には3つのアーカイブを記録します。`--dry-run` はGitHubに書き込みません。

Release下書きをWebで公開すると、`.github/workflows/update-rogue-for-macos-formulas.yml` が公開済み添付物のSHA-256を照合し、既定ブランチのFormulaのURL・版数・SHA-256・テスト版数だけを更新して、2本のランチャー用Formulaだけを更新します。GitHub Actionsの `contents: write` が必要です。ブランチ保護等でpushに失敗した場合はActionsのログを確認してください。手動のFormula変更や既存Releaseの上書きは不要です。ゲーム各版のFormulaは対象外です。

初回導入時は `rogue-gui.rb`、Homebrew GUI用スクリプト、Release生成スクリプト、GitHub Actionsのワークフローをリポジトリへコミットしてください。既存の `v0.69` は変更せず、新規の未使用バージョンを指定してReleaseを作成します。
