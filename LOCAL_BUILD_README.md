# Rogue for macOS — ローカルビルドとRelease

Apple Silicon Mac 1台で、9種類のRogue（実行ファイル10本）をarm64・x86_64向けにビルドし、GUI版ZIPとCUI版tar.gzを作成します。GitHub Actionsは使用しません。

## 準備

- XcodeまたはXcode Command Line Tools、Rosettaを導入します。
- ソースの取得先と固定コミットは `gui/build/sources.json`、GUI/CUI共通の版数は `gui/Info.plist` で管理します。
- 初回はゲームソース取得にネット接続が必要な場合があります。取得後はローカルキャッシュを利用できます。

## ビルド

リポジトリのルートで `Build_Rogue_for_macOS.command` をダブルクリックします。Terminalからも実行できます。

```bash
bash Build_Rogue_for_macOS.command               # 全工程
bash Build_Rogue_for_macOS.command --check-only  # 環境検査だけ
bash Build_Rogue_for_macOS.command --offline     # 取得済みソースだけで実行
```

arm64・x86_64各10本のビルド、Universal Binaryへの結合、GUI/CUIの作成、署名・内容検証を順に実行します。完成品の保存先は次のとおりです。

```text
~/Downloads/Rogue_for_macOS_Builds/Local_Stage3_日時/stage2/dist/
  Rogue_for_macOS_Universal.zip  （Rogue.app、案内書、LICENSE）
  rogue-mac-0.67.tar.gz          （CUI版。実際の版数に連動）
  SHA256SUMS
```

工程を分ける場合は `gui/build/` の内部スクリプト `build-local-native.sh`（CPU別ビルド）と `package-local-release.sh`（結合・配布物作成）をTerminalから個別に実行できます。第2段階は第1段階の成果物を再利用し、再コンパイルしません。

## GitHub Releaseの非公開下書き

1. 完成したGUI/CUIの動作を確認し、ソースをGitHubの `leopard-gecko/homebrew-game` に反映します。
2. GitHub CLIを用意します（必要に応じて `brew install gh`、`gh auth login`）。
3. `Prepare_Rogue_for_macOS_Release.command` をダブルクリックします。内容を確認し、画面の指示に従ってタグ名を入力します。

```bash
bash Prepare_Rogue_for_macOS_Release.command --dry-run  # ローカル検証のみ
bash Prepare_Rogue_for_macOS_Release.command            # 下書き作成
```

最新の `Local_Stage3_*` が使われます。別のビルドを使う場合は `--build <ビルドフォルダ>` で指定できます。`--dry-run` ではGitHubへのソース照合・下書き作成を行いません。

Release用ファイルは該当ビルドの `release-ready/`（既存なら番号付き）に保存されます。GitHubとの照合は **`gui/Info.plist`、`gui/build/sources.json`、GUI AppleScript、`rogue-mac` の4ファイルだけ**です。その他のREADME・ライセンス・補助スクリプトのGitHub一致確認は行いません。完成した配布物のSHA-256・署名・版数確認、既存タグ・Releaseの上書き防止は維持します。**自動公開は行いません**。公開はGitHubのWeb画面で手動実施し、Homebrew Formulaの更新候補も必要に応じて手動反映します。

## 注意とトラブル対応

- ビルド失敗時は `Local_Stage3_日時/build.log`、Release準備失敗時は同じフォルダの `release_stage4_日時.log` を確認してください。
- `--check-only` と `--dry-run` の成功は、全ビルドやGitHub Release作成の成功を意味しません。
- GUIの署名は**アドホック署名**です。Developer ID署名・Apple公証は行いません。
