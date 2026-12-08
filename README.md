# Rogue for macOS

**Rogue for macOS** は、Rogue各版を選んで起動するmacOS向けランチャーです。このリポジトリではGUI版（AppleScriptObjC）とCUI版（`rogue-mac`）を一元管理します。

GUI版は9種類のゲームを10本のUniversal Binaryとしてアプリに同梱します（Rogue 5.4.5は通常版とウィザード版の2本）。CUI版はゲーム本体を従来どおりHomebrewから起動します。両ランチャーはプレイヤー設定、セーブ・スコアの保存先 `~/Library/Application Support/Rogue/` を共有します。

- [GUI配布サイト](https://leopard-gecko.github.io/jrogue/)
- [CUI使い方（日本語）](README_rogue-mac_ja.md) / [User guide (English)](README_rogue-mac.md)
- [GUIの構成](gui/README.md) / [ビルドの詳細](gui/build/README.md)

## バージョン

GUIとCUIの共通バージョンは **`gui/Info.plist` の `CFBundleShortVersionString` だけ**で指定します。現在は `0.67` です。配布版数を更新するときはここを変更してください。

各Rogueの取得元と固定コミットは `gui/build/sources.json` に記載しています。最新ブランチを無条件に取得する方式ではありません。

## Macだけでビルド

Apple Silicon Mac（Mac mini M4など）で、Xcode Command Line Tools／Xcode、Rosettaを利用します。**GitHub Actions・GitHub Artifactsは使用しません。** 初回に不足するゲームソースをGitHubから取得し、以後はローカルキャッシュを再利用できます。

Finderで **`Build_Rogue_for_macOS_Local.command`** をダブルクリックしてください。1回の操作でarm64・x86_64各10本のビルド、Universal化、GUI/CUIの配布物作成、署名・検証まで実行します。

Terminalから実行する場合：

```bash
# 環境検査（実際のゲームビルドはしない）
bash Build_Rogue_for_macOS_Local.command --check-only

# 全工程
bash Build_Rogue_for_macOS_Local.command

# ソース取得済みの場合はネット接続なしで再ビルド
bash Build_Rogue_for_macOS_Local.command --offline
```

完成品は `~/Downloads/Rogue_for_macOS_Builds/Local_Stage3_日時/stage2/dist/` に保存します。

- `Rogue_for_macOS_Universal.zip` — `Rogue.app`、HTML案内書2点、ライセンス文書（`LICENSE/`）
- `rogue-mac-0.67.tar.gz` — CUI配布ファイル（版数は自動反映）
- `SHA256SUMS` — 配布ファイルのチェックサム

CPU別ビルドのみ、または配布物生成のみを実行したい場合は `Build_Rogue_for_macOS_Local_Stage1.command`／`Build_Rogue_for_macOS_Local_Stage2.command` を使用できます。詳しくは [第1段階](LOCAL_BUILD_STAGE1_README.md)、[第2段階](LOCAL_BUILD_STAGE2_README.md)、[統合ビルド](LOCAL_BUILD_STAGE3_README.md) を参照してください。

## MacからGitHub Releaseの非公開下書きを作成

ビルドの完成と動作確認後、**`Prepare_Rogue_for_macOS_Local_Release.command`** を実行します。最新の第3段階の成果物を検査し、GUI ZIP・CUI tar.gz・SHA-256・Homebrew Formula案を用意します。GitHubの標準ブランチとローカルの配布関連ソースの一致を検証した後、新規の**非公開Release下書き**だけを作ります。

```bash
# GitHubに書き込まないローカル検証・準備
bash Prepare_Rogue_for_macOS_Local_Release.command --dry-run

# GitHubに接続し、確認後に非公開下書きを新規作成
bash Prepare_Rogue_for_macOS_Local_Release.command
```

下書き作成時にはGitHub CLIが必要です（`brew install gh`、`gh auth login`）。**GitHubの `master` に同じソースを先に反映してください。** GitHub上のファイル名とMac上のファイル名はUnicode正規化の違いを吸収して照合しますが、ファイル内容の不一致は許しません。

同名のタグやReleaseは上書きせず、**公開はGitHubのWeb画面で手動**で行います。Homebrew Formulaも自動コミットしません。公開後に準備された `rogue-mac.rb` の更新候補を手動で反映してください。詳しくは [Release準備手順](LOCAL_BUILD_STAGE4_README.md) を参照してください。

## インストールと対応ゲーム

CUIランチャーは従来のHomebrew Formulaからインストールできます。Formulaが現在の共通Releaseに追随しているかは別途確認してください。

```sh
brew tap leopard-gecko/game
brew trust leopard-gecko/game
brew install rogue-mac
rogue-mac
```

通常メニューはRogue 5.4.5 JEC、Clone III JEC、DOS Tribute、5.2 JEC、3.6 JEC、3.4 JECを収録します。隠しモードではClone II JEC、ローグ・クローン２日本語版1.3、Hybrid Editionも選べます。

## 配布時の注意

GUI版のアプリは**アドホック署名**です。Developer ID署名・Apple公証は行いません。配布・使用に際してはGatekeeperの制限と実機での動作確認が必要です。ライセンス文書は `gui/docs/LICENSE/` に保管し、GUI ZIPのアプリ外に収録します。ゲームごとの配布番号・Homebrew Formulaは各ゲームの開発リポジトリで管理します。
