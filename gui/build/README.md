# Rogue for macOS — ローカルビルドとRelease準備

このディレクトリのスクリプトは、**macOS上でのビルド、検証、配布ファイル作成**に使用します。GitHub Actionsの実行、Artifactsのダウンロード、GitHub提供ランナーへの依存はありません。

## 主要なファイル

| ファイル | 用途 |
| --- | --- |
| `sources.json` | 9種類のゲームの取得先と固定コミット |
| `binaries.txt` | 作成する10本の実行ファイル名 |
| `build-rogues.sh` | CPU別ゲームビルド（第1段階から利用） |
| `verify-local-stage1.py` | 固定ソース・CPU別アーカイブ・チェックサム検証 |
| `merge-universal.sh` | arm64/x86_64の10本をUniversal Binaryに結合 |
| `verify-universal-input.sh` | 結合後のCPU構成と入力を検証 |
| `package-app.sh` | AppleScript GUIの生成、アドホック署名、配布ZIP作成 |
| `verify-app.sh` | アプリ構造・署名・内蔵ゲームの検査 |
| `verify-package-docs.py` | 配布ZIPの日本語ファイル名と添付文書の内容検査 |
| `package-cui.sh` | CUI用のHomebrew互換tar.gz作成 |
| `verify-version-pair.sh` | GUI/CUI共通バージョン検証 |
| `verify-local-stage3-release.py` | 第3段階の完成品をRelease準備前に検査 |
| `prepare-release.py` | Release用ZIP・tar.gz・SHA256SUMS・Formula案・ノートを作成 |
| `verify-local-remote-source.py` | ローカルとGitHub標準ブランチのソース内容をGit blob SHAで比較 |
| `create-local-release-draft.sh` | 既存タグを保護し、新規Release下書きをGitHub CLIで作成 |

## 実行するコマンド

リポジトリのルートから実行します。

```bash
bash Build_Rogue_for_macOS_Local.command --check-only
bash Build_Rogue_for_macOS_Local.command
bash Prepare_Rogue_for_macOS_Local_Release.command --dry-run
bash Prepare_Rogue_for_macOS_Local_Release.command
```

最初の統合ビルドは `Build_Rogue_for_macOS_Local_Stage1.command` と `Build_Rogue_for_macOS_Local_Stage2.command` を連続実行します。両方を個別に実行することもできます。CPU別ビルドに `-arch arm64` と `-arch x86_64` を明示し、`lipo` で検証します。ソースは `~/Library/Caches/Rogue-for-macOS/Sources/` にキャッシュします。

GUIアプリ生成には `osacompile`、署名には `codesign`、ZIPの作成と展開には `ditto` を使用します。ZIP内の日本語名はUnicode正規化・ZIPヘッダの文字コード差を考慮して検査します。CUI tar.gzは4つの本体ファイルを照合し、macOS由来の正当なAppleDoubleメタデータを許容します。

## 版数と成果物

`gui/Info.plist` の `CFBundleShortVersionString` がGUI/CUIの唯一の版数指定元です。`0.67` の場合、完成品は次の2つです。

```text
~/Downloads/Rogue_for_macOS_Builds/Local_Stage3_日時/
  stage2/dist/Rogue_for_macOS_Universal.zip
  stage2/dist/rogue-mac-0.67.tar.gz
  stage2/dist/SHA256SUMS
```

GUI ZIPの直下は `Rogue.app/`、`始めにお読みください.html`、`運命の洞窟への案内書.html`、`LICENSE/` です。文書は署名済みアプリの外側に配置します。`package-app.sh` はアドホック署名を検証しますが、Developer ID署名・公証は行いません。

## Release下書きの安全条件

`Prepare_Rogue_for_macOS_Local_Release.command --dry-run` はローカルの検査・準備のみを行い、GitHubに書き込みません。通常実行は `gh` のログイン、GitHub標準ブランチとソースの内容一致、対象版数のタグ・Releaseが未作成であることを確認し、ユーザーの承認後に `gh release create --draft` を実行します。

既存タグ・Releaseは更新・削除しません。Releaseは自動公開しません。Homebrew Formulaは下書きに添付する**更新候補**だけを生成します。公開後に手動で反映してください。

詳しい操作方法はリポジトリルートの [第1段階](../../LOCAL_BUILD_STAGE1_README.md)、[第2段階](../../LOCAL_BUILD_STAGE2_README.md)、[統合ビルド](../../LOCAL_BUILD_STAGE3_README.md)、[Release準備](../../LOCAL_BUILD_STAGE4_README.md) にまとめています。
