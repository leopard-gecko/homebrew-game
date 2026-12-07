# Rogue for macOS

GUI版（AppleScriptObjC）とCUI版（`rogue-mac`）のソース、共通バージョン、ビルドを管理するリポジトリです。名称は **Rogue for macOS** で統一します。

GUIとCUIのメニュー・保存設定は共通で、ゲーム本体はGUIに同梱、CUIでは従来どおりHomebrewからインストールします。GUIの配布サイトは [Rogue for macOS](https://leopard-gecko.github.io/jrogue/) です。

## バージョンとビルド

唯一のバージョン指定元は `gui/Info.plist` の `CFBundleShortVersionString` です。例えば `0.67` と指定すると、GUIのアプリバージョンとCUIの `rogue-mac --version` がともに `0.67` になります。CUIソースをリポジトリ内で直接起動した場合も、macOSでは同じ `Info.plist` を参照します。

GitHub Actions **Build Rogue for macOS (GUI and CUI)** を実行すると、以下が生成されます。

- GUI：10本のUniversal Binaryを内蔵した `Rogue_for_macOS_Universal.zip`（`Rogue.app` を収録）
- CUI：Homebrew互換の4ファイルを収録した `rogue-mac-0.67.tar.gz`（数字は自動反映）

同一ワークフロー内で両方のバージョン一致を検査します。さらに、**Run workflow** で「Prepare a draft Release」を有効にすると、GUI・CUIの検査成功後に **GitHub Release `v0.67` の下書き**を作り、配布ZIP・tar.gz・SHA-256・更新候補のHomebrew Formulaを添付します。**公開は自動では行いません。** 詳細は [`gui/build/README.md`](gui/build/README.md) を参照してください。

## インストールと起動

CUI版は、従来どおり以下のHomebrewコマンドでインストールできます。**現行のFormulaは旧リリースを参照しています。** 共通Releaseを公開した後、下書きに添付した新しい `rogue-mac.rb` をリポジトリへ反映してHomebrewを更新します。Release作成時にFormulaを自動コミットすることはありません。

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

## GitHub Releaseの下書き（第3段階）

1. `gui/Info.plist` のバージョンを確認します。GUIとCUIで別々の版数は設定しません。
2. **Actions → Build Rogue for macOS (GUI and CUI) → Run workflow** を開きます。
3. **Prepare a draft Release** のチェックをオンにして実行します（初期値はオン）。オフにするとArtifactsのみを作ります。
4. すべて成功すると、同じ版数のGUI ZIP・CUI tar.gzを検査し、GitHub Releasesに**非公開の下書き**を作成します。対象タグは `v0.67` など自動決定します。
5. 下書きの2ファイルとSHA-256、Formulaを確認し、**Publish release** で手動公開します。
6. 公開後、添付された `rogue-mac.rb` をルートのFormulaに反映します。各ゲームのFormulaは対象外です。

同じタグの公開済みReleaseがあれば上書きしません。下書きの再実行は同じGitコミットに限って許可します。GUIのアドホック署名は従来どおりであり、Apple公証は行いません。

## GitHub軽量ビルド → 手元のMacで完成させる方式（追加）

GitHub Actionsには従来の **Build Rogue for macOS (GUI and CUI)** に加えて、
**Build Rogue for macOS (finish on local Mac)** を用意しています。
こちらはIntel／Apple Silicon向けのゲーム実行ファイルとCUI配布用tar.gz、
共通版数・ソースコミット・SHA-256の検査情報だけを生成し、
**Universal Binary結合・GUIアプリ生成・アドホック署名は行いません**。
GitHub上でmacOS 26ランナーの割り当てを待たずに成果物を取得できます。

使い方と手元のMacでの確認コマンドは
[`gui/build/LOCAL_MAC_HANDOFF.md`](gui/build/LOCAL_MAC_HANDOFF.md) を参照してください。
次段階でMac用ワンクリックビルドランチャーを追加します。
