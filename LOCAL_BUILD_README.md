# Rogue for macOS — ローカルビルドとリリース

GUI版・CUI版をMac上でビルドし、GitHub Releaseの非公開下書きを準備するための手順です。GitHub Actionsは使用しません。

## リリースまでの操作手順

1. **版数を変更する。** `gui/Info.plist` の `CFBundleShortVersionString` を変更します。GUI版・CUI版共通の版数は、この1か所で管理します。必要に応じて `gui/docs/始めにお読みください.html` の更新履歴も編集します。
2. **ローカルでビルドする。** ルートの `Build_Rogue_for_macOS.command` をダブルクリックします。両CPU向けのゲーム、Universal Binary、GUI版ZIP、CUI版tar.gzを生成します。
3. **完成品を確認し、ソースをGitHubに反映する。** GUI・CUIの動作をMacで確認し、変更したソースや文書を `leopard-gecko/homebrew-game` の標準ブランチへコミットします。
4. **Releaseの非公開下書きを作る。** `Prepare_Rogue_for_macOS_Release.command` をダブルクリックし、表示されるタグ名（例：`v0.68`）を入力して承認します。既存タグ・Releaseは上書きしません。
5. **GitHubのWeb画面でReleaseを公開する。** 下書きに添付されたGUI版ZIP・CUI版tar.gzを確認してから、手動で公開します。
6. **Homebrew Formulaを更新する。** Release準備フォルダの `rogue-mac.rb` をリポジトリ直下の `rogue-mac.rb` に反映してコミットします。**Formulaの更新はRelease公開後**に行います。

※ 版数を変えずにHTMLの更新履歴などを修正した場合も、配布ZIPに反映するには再ビルドが必要です。Release準備処理はFormulaの**更新候補を生成するだけ**で、自動コミットはしません。

## 準備とビルド

Apple Silicon MacにXcodeまたはXcode Command Line Toolsを用意してください。ビルドはApple Siliconのネイティブ開発ツールで行い、`-arch` オプションでarm64版とIntel（x86_64）版をそれぞれ作成します。**ビルド自体にはRosettaは不要**ですが、Apple Silicon MacでIntel版を実行して動作確認する際にはRosettaが必要です。ゲームの取得先と固定コミットは `gui/build/sources.json` に記載しています。初回のソース取得にはネット接続が必要な場合がありますが、取得済みソースはキャッシュから再利用できます。

```bash
# ビルド環境の検査のみ
bash Build_Rogue_for_macOS.command --check-only

# GUI・CUIをすべてビルド
bash Build_Rogue_for_macOS.command

# 取得済みソースを使ったオフラインビルド
bash Build_Rogue_for_macOS.command --offline
```

完成品は `~/Downloads/Rogue_for_macOS_Builds/Local_Stage3_日時/stage2/dist/` に保存されます。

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

# 主要ソースの照合後、非公開下書きを新規作成
bash Prepare_Rogue_for_macOS_Release.command
```

通常は最新の `Local_Stage3_*` を使用します。別のビルドを指定する場合は `--build <ビルドフォルダ>` を使います。Release用のZIP、tar.gz、`SHA256SUMS`、`RELEASE_NOTES.md`、Formula更新候補は、対象ビルド内の `release-ready/`（既存の場合は番号付き）に保存されます。

GitHubとの自動照合は **`gui/Info.plist`、`gui/build/sources.json`、`gui/Rogue_for_macOS.applescript`、`rogue-mac` の4ファイルのみ**です。ほかの変更もRelease公開前にGitHubへ反映してください。`--dry-run` ではGitHubとの照合も下書き作成も行いません。Releaseは自動公開されません。

## エラー時・配布時の注意

- **Intel版のコンパイルで `libxcrun.dylib` のアーキテクチャエラーが出る場合：** 旧スクリプトはRosetta経由で `/usr/bin/cc` を実行していたため、Intel版の開発ツールが含まれないXcode/Command Line Toolsでは失敗していました。修正後はarm64ネイティブの開発ツールで両CPU向けにコンパイルするため、Intel版の `xcrun` を起動しません。`--check-only` で両CPUのコンパイルが成功するか確認してください。
- Xcode/Command Line ToolsやmacOS SDKが対象CPUをサポートしない場合は、`--check-only` のコンパイル検査が失敗します。対応するXcode/Command Line Toolsを導入・選択してください。Universal Binaryの検証を省略して配布することはありません。

- ビルドのログは `Local_Stage3_日時/build.log`、Release準備のログは `release_stage4_日時.log` に保存されます。
- `--check-only`、`--dry-run` の成功は、実ビルドやGitHubへの下書き登録の成功を意味しません。
- GUIアプリは**アドホック署名**です。Developer ID署名・Apple公証は行っていません。配布前にMacで実際の起動を確認してください。
