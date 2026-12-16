# Rogue for macOS — Homebrew GUI

このディレクトリは、Rogue for macOSの**ユーザーのMac上でGUIだけを作るHomebrew版**用です。従来のUniversal Binary配布版には影響しません。

## インストール

公開済みの `rogue-gui.rb` がtapに登録されている場合：

```sh
brew tap leopard-gecko/game
brew trust --tap leopard-gecko/game
brew install rogue-gui
rogue-gui setup
```

`setup` は `/Applications/Rogue.app` に、Homebrew管理下にあるアプリへのシンボリックリンクを作成します。`/Applications` に書き込めなければ `~/Applications/Rogue.app` を選びます。既存の別の `Rogue.app` は絶対に上書きしません。`rogue-gui setup --user` で最初からユーザーフォルダを選択することもできます。

以後はFinderから `Rogue.app` を起動できます。ターミナルから `rogue-gui` でも起動できます。

## インストールするゲーム

GUIは`Rogue.app/Contents/Resources/GameLaunchers/`内の11個の小さな実行スクリプトを使い、既存の各RogueのHomebrew Formulaへ接続します。スクリプトはコード署名で保護されるリソースとして格納します。実際のゲーム本体は`.app`には複製しません。Homebrewの`opt`パスを使うため、各ゲームを`brew upgrade`で更新してもGUIの再ビルドは不要です。

| GUI内部の名前 | Homebrew Formula | Homebrew実行ファイル |
|---|---|---|
| `rogue` | `rogue54` | `rogue54`（通常版） |
| `rogue54` | `rogue54-wizard` | `rogue54-wizard` |
| `rogue-c3` | `rogue-c3` | `rogue-c3` |
| `rogue-dos` | `rogue-dos` | `rogue-dos` |
| `rogue52` | `rogue52-wizard` | `rogue52-wizard` |
| `rogue53` | `rogue53-wizard` | `rogue53-wizard` |
| `rogue36` | `rogue36` | `rogue36` |
| `rogue34` | `rogue34` | `rogue34` |
| `rogue-c2` | `rogue-c2` | `rogue-c2` |
| `roguec2j` | `roguec2j` | `roguec2j` |
| `roguehe` | `roguehe` | `roguehe` |

5.2と5.3はGUI・CUIともにウィザード対応ビルドを使用します。通常版の `rogue52`・`rogue53` は変更しません。セーブ・スコアのファイル名は通常版と同じです。

## バージョンと更新

- GUIは`gui/Info.plist`に指定された版数でコンパイルします。
- ゲームの最新版は、*各Formulaが指す公開済みRelease*です。GitHubの`main`先端をインストール時に探しません。
- ゲーム更新: `brew update && brew upgrade`。
- `rogue-gui setup`で作るリンクは`opt`パスを指すため、通常のアップグレードで作り直す必要はありません。
- `rogue-gui status` は登録状況表示、`rogue-gui remove` はこのツールが作ったリンクだけ削除します。

## 開発・検証

`build-gui.sh OUTPUT_DIRECTORY GAME_MAP.tsv` は11本のHomebrew実行ファイルへのパスを引数に、Mac上でAppleScriptをコンパイルします。ゲームパスはタブ区切りの11行で、`gui/build/binaries.txt`の順序と一致させます。HomebrewのFormulaがこのマップを生成します。

アプリはアドホック署名で、Developer ID署名・Appleの公証は行っていません。作成したMacでの動作確認が必要です。`/Applications` への登録はFormulaによるインストールとは分離しています。

Homebrew版はMac上で生成するため、従来のUniversal Binary用 `verify-app.sh`（Mach-O 11本を要求）とは別の `verify-gui.sh` を使用します。GUIのソースとアイコン・案内書は既存配布版と共通です。

## Rogue for macOSのReleaseとの連動

Homebrew GUI用ソースとFormulaは単独で公開しません。`Prepare_Rogue_for_macOS_Release.command` で、従来のUniversal GUI・CUIとともに `rogue-gui-<version>-src.tar.gz`、`rogue-gui.rb` を自動生成してRelease下書きに添付します。アーカイブのSHA-256は実際に作成したファイルから計算します。

公開後、GitHub Actionsが添付物を検証して `rogue-mac.rb` と `rogue-gui.rb` のURL・版数・SHA-256を更新します。ライセンスやゲームFormulaは変更しません。GitHub Actionsにリポジトリの書き込み権限が必要です。保護されたブランチへのpushが許可されない場合はActionsが失敗し、Formulaは変更されません。
