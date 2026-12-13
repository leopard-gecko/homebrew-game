# Rogue for macOS

**Rogue for macOS** は、Rogueの各バージョンを選んで起動するmacOS向けランチャーです。GUI版（AppleScriptObjC）とCUI版（`rogue-mac`）をこのリポジトリで管理しています。

従来のGUI配布版には9種類のRogueを10本のUniversal Binaryとして同梱します（Rogue 5.4.5は通常版・ウィザード版の2本）。新たなHomebrew GUI版は、各ゲームをHomebrewから起動する方式です。CUI版もゲーム本体をHomebrewから起動します。両ランチャーは設定とセーブ・スコア保存先 `~/Library/Application Support/Rogue/` を共有します。

- [GUI配布サイト](https://leopard-gecko.github.io/jrogue/)
- [CUI版の案内書（日本語）](README_rogue-mac_ja.md) / [CUI guide (English)](README_rogue-mac.md)
- [GUIの構成](gui/README.md) / [内部ビルド処理](gui/build/README.md)

## ビルドとリリース

**ビルド時の版数入力と、収録ゲーム9種類の最新公開Releaseへの自動更新に対応しています。ビルド成功時には変更対象だけを自動コミットし、Release準備時には未送信コミットを確認してからGitHubへpushします。**

**操作方法は [LOCAL_BUILD_README.md](LOCAL_BUILD_README.md) にまとめています。** ビルド成功後は中間ファイルを削除し、Downloadsには版数ごとのGUI・CUI配布物とログだけを保存します。版数変更からRelease公開、Homebrew Formula更新までの順序もこちらを参照してください。

通常操作する起動ファイルは次の2つです。

| ファイル | 用途 |
| --- | --- |
| `Build_Rogue_for_macOS.command` | Mac上でGUI版・CUI版をビルドし、配布物を作成する |
| `Prepare_Rogue_for_macOS_Release.command` | 配布物を検証し、GitHub Releaseの非公開下書きを作成する |

GUI・CUI共通の版数は **`gui/Info.plist` の `CFBundleShortVersionString`** で管理します。ゲームの取得元と固定コミットは `gui/build/sources.json` に記載しています。ビルド開始時に各ゲームの最新公開Releaseを自動取得して固定します。過去のReleaseを使う選択はありません。ビルドはMacで実行し、GitHub Actionsは使用しません。

Releaseの公開および、生成された `rogue-mac.rb` 更新候補のリポジトリへの反映は手動で行います。

## Homebrew GUI版（Mac上でアプリを作成）

既存の各Rogue用Formulaを利用し、ユーザーのMacでGUIランチャーをコンパイルする方式を追加しました。従来のUniversal版は変更していません。公開済みの対応する `rogue-gui.rb` とソースアーカイブがある場合は、次のコマンドでインストールできます。

```sh
brew tap leopard-gecko/game
brew trust --tap leopard-gecko/game
brew install rogue-gui
rogue-gui setup
```

`setup` は `/Applications/Rogue.app` を優先し、権限がない場合は `~/Applications/Rogue.app` にHomebrew管理下のアプリへのリンクを登録します。他のアプリを上書きしません。詳細は [Homebrew GUI版の説明](gui/homebrew/README.md) を参照してください。

## CUI版のインストール

```sh
brew tap leopard-gecko/game
brew trust leopard-gecko/game
brew install rogue-mac
rogue-mac
```

通常メニューではRogue 5.4.5 JEC、Clone III JEC、DOS Tribute、5.2 JEC、3.6 JEC、3.4 JECを選べます。隠しモードではClone II JEC、ローグ・クローン２日本語版1.3、Hybrid Editionも選べます。詳しい操作はCUI版の案内書を参照してください。

## 配布について

GUI版はアドホック署名であり、Developer ID署名・Apple公証は行っていません。ライセンス・原典文書は `gui/docs/LICENSE/` に保管し、GUI配布ZIP内では `Rogue.app` の外側に同梱します。
