# Rogue for macOS

GUI版（AppleScriptObjC）とCUI版（`rogue-mac`）のソース、共通バージョン、ビルドを管理するリポジトリです。名称は **Rogue for macOS** で統一します。

GUIとCUIのメニュー・保存設定は共通で、ゲーム本体はGUIに同梱、CUIでは従来どおりHomebrewからインストールします。GUIの配布サイトは [Rogue for macOS](https://leopard-gecko.github.io/jrogue/) です。

## バージョンとビルド

唯一のバージョン指定元は `gui/Info.plist` の `CFBundleShortVersionString` です。例えば `0.67` と指定すると、GUIのアプリバージョンとCUIの `rogue-mac --version` がともに `0.67` になります。CUIソースをリポジトリ内で直接起動した場合も、macOSでは同じ `Info.plist` を参照します。

GitHub Actions **Build Rogue for macOS (GUI and CUI)** を実行すると、以下が生成されます。

- GUI：10本のUniversal Binaryを内蔵した `Rogue_for_macOS_Universal.zip`（`Rogue.app` を収録）
- CUI：Homebrew互換の4ファイルを収録した `rogue-mac-0.67.tar.gz`（数字は自動反映）

同一ワークフロー内で両方のバージョン一致を検査します。**この段階ではGitHub Releaseの作成・公開、およびHomebrew FormulaのURL・SHA-256の更新は行いません。** 詳細は [`gui/build/README.md`](gui/build/README.md) を参照してください。

## インストールと起動

CUI版は、従来どおり以下のHomebrewコマンドでインストールできます。**現在のFormulaは旧リリースを参照しています**。統合版への切り替えは共通Releaseを公開する段階で行います。

```sh
brew tap leopard-gecko/game
brew trust leopard-gecko/game
brew install rogue-mac
rogue-mac
```

GUI版は [配布サイト](https://leopard-gecko.github.io/jrogue/) を参照してください。両者はプレイヤー情報、ゲーム設定、および `~/Library/Application Support/Rogue/` のセーブ・スコアを共有します。

- [CUI使い方（日本語）](README_rogue-mac_ja.md)
- [CUI User guide (English)](README_rogue-mac.md)
- [GUIソースとアプリ生成](gui/README.md)

## 対応するゲーム

通常版6種類：Rogue 5.4.5 JEC、Rogue Clone III JEC、Rogue DOS Tribute、Rogue 5.2 JEC、Rogue 3.6 JEC、Rogue 3.4 JEC。
隠しモードでは、さらにRogue Clone II JEC、ローグ・クローン２日本語版1.3、Rogue Hybrid Editionが選べます。

GUI版には9種類のゲームを10本のUniversal Binaryとして内蔵します。Rogue 5.4は通常版とウィザード版が別実行ファイルです。CUIは通常のHomebrew版 `rogue54` を使用します。両ランチャーのバージョン統一は、内蔵ゲームとHomebrew配布ゲームのバイナリ同一性を保証するものではありません。

ゲーム個別の配布番号と各Homebrew Formulaはそれぞれの開発リポジトリで管理します。今回の自動化対象はランチャーに限り、各ゲームのFormulaは変更しません。
