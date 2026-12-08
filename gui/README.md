# Rogue for macOS — GUI版ランチャー

このディレクトリは**Rogue for macOS**のGUI版AppleScriptObjCソースと、アプリ作成用の画像・アイコン・メタデータを管理します。一般向けの配布サイトは [Rogue for macOS](https://leopard-gecko.github.io/jrogue/) です。

## 含まれるファイル

| ファイル | 内容 |
| --- | --- |
| `Rogue_for_macOS.applescript` | GUI版AppleScript全文。5.4の識別巻き物オプション廃止、ジャンプ設定、通常版／ウィザード版の切替に対応 |
| `image_dark.png` / `image_light.png` | 実行時の背景画像。`.app/Contents/Resources/` に配置 |
| `image_dark.webp` / `image_light.webp` | 元画像。実行時には使用しない |
| `Assets.car` | `AppIcon`・`jrogue` を含むコンパイル済みアイコン素材 |
| `Info.plist` | アプリの識別子・表示名・権限説明などの元データ |
| `build/` | Universal Binaryビルド・結合・アプリ生成・検査のスクリプト |
| `docs/` | GUI版の利用案内・9バージョン共通案内書・配布用ライセンス文書 |

## 対応するRogue

Rogue 5.4.5 JEC（通常 `rogue`／隠しモード `rogue54`）、Rogue Clone III (`rogue-c3`)、Rogue DOS Tribute (`rogue-dos`)、Rogue 5.2 (`rogue52`)、Rogue 3.6 (`rogue36`)、Rogue 3.4 (`rogue34`)、Rogue Clone II (`rogue-c2`)、ローグ・クローン２ 日本語版1.3 (`roguec2j`)、Rogue Hybrid Edition (`roguehe`) の9種類に対応します。

5.4は2種類のバイナリを収録するため、**ゲーム9種類・実行ファイル10本**です。2つの5.4実行ファイルは同じ `rogue.save` と `rogue.scr` を使用します。ゲーム内部のウィザード認証は変更しません。

GUIと[CUIランチャー `rogue-mac`](../README.md) は、設定およびセーブ・スコア保存先を共有します。ただし、CUI版が起動するHomebrewの `rogue54` とFormulaは、このGUI自動化の対象外です。

## 同梱する利用案内とライセンス

[gui/docs/](docs/) にGUI版のHTML文書2点とライセンス・通知文書を置き、ビルド時にアプリと一緒にGUI配布ZIPへ格納します。書類は `Rogue.app` の外に配置するため、完成アプリの署名には影響しません。変更した文書は次回ビルドから自動で反映されます。

ZIPの最上位には `Rogue.app/`、`始めにお読みください.html`、`運命の洞窟への案内書.html`、`LICENSE/` が並びます。案内書はオフラインで開けますが、GUIの案内書ボタンは引き続きオンラインの案内書を開きます。公開前のライセンス確認に関する注意は [docs/README.md](docs/README.md) を参照してください。

## Universal GUIアプリをGitHub Actionsから作成する

1. GitHubの **Actions** → **Build Rogue for macOS (GUI and CUI)** → **Run workflow** を選択します。
2. `build-native` がarm64とx86_64それぞれ10本をビルドします。`merge-universal` がCPU別バイナリを結合します。
3. `package-gui` がAppleScriptを `osacompile` でアプリ化し、アイコン・画像・Universal Binaryを組み込んで検証します。
4. `build-cui` は同じバージョンでCUIの配布用tar.gzを生成し、GUIとの版数一致を検査します。
5. 成功した実行のArtifactsから **`Rogue_for_macOS_Universal.zip`** と **`rogue-mac-0.67.tar.gz`** を直接ダウンロードします（後者の番号は自動更新）。ZIPの二重包装はありません。

現在のアプリ内部構造は次のとおりです。

```text
Rogue.app/
└── Contents/
    ├── Info.plist
    ├── MacOS/
    │   ├── applet
    │   └── bin/          ← 10本のUniversalゲーム
    └── Resources/
        ├── Scripts/main.scpt
        ├── image_dark.png
        ├── image_light.png
        ├── Assets.car
        └── BuildInfo/    ← 固定ソースコミットとチェックサム
```

実行ファイル名はランチャー内部で使う名前と一致させています。`path to me` を基準に `Contents/MacOS/bin` と `Contents/Resources` を参照するため、**旧方式のように `.app` の直下へゲーム・画像を手動で配置する必要はありません。** 「アプリに戻る」は `.app` のルートを開きます。

`Info.plist` は `osacompile` の生成物をベースに、提供された元データの必要な項目をマージします。古いCarbon必須指定や不適切なOSバージョン指定を引き継がず、`CFBundleIconName` は `AppIcon` に統一します。アプリの最低対応OSは暫定的に11.0と記載しますが、11.0以降の全OSで動作検証済みという意味ではありません。

## 検証と配布に関する注意

このアプリは**アドホック署名済み・未公証**です。Terminal操作の初回許可、Finderでの起動、日本語／英語、セーブ再開、ゲーム内ウィザード、スコア・墓標表示、アイコンの見え方などは、Apple SiliconとIntel Macそれぞれで実機確認が必要です。ソースの固定コミットやビルド方式の詳細は [`build/README.md`](build/README.md) をご覧ください。

## 自動生成版アプリの署名について

`gui/build/package-app.sh` は完成したアプリに**開発・動作確認用のアドホック署名**を施し、署名を検証してからZIPを生成します。`osacompile` 生成後に画像・Rogue実行ファイル・`Info.plist` を追加すると当初の署名が無効になるため、署名は全ファイルの配置が終わってから行います。

アドホック署名だけでは、インターネットからダウンロードしたアプリをmacOS Gatekeeperが一般配布物として承認するわけではありません。テスト時の手順とDeveloper ID署名・公証の注意点は [`build/README.md`](build/README.md) を参照してください。

## GUI・CUIの同時ビルド

共通バージョンは `gui/Info.plist` の `CFBundleShortVersionString` で1か所管理します。CUI版のバージョンはビルド時に自動生成され、同じGitHub Actions内でGUI版と照合されます。`build-cui` はHomebrew互換の `rogue-mac-<version>.tar.gz` を作成し、`package-gui` がこの配布物とGUIのバージョン一致を検査します。

本段階では、完成したGUIアプリとCUI tar.gzを **Artifacts** として同時に取得できます。GitHub Releaseへの添付および `rogue-mac.rb` の更新は、次の公開段階で実装します。CUIは従来どおりHomebrewのゲーム実行ファイルを利用し、GUIは10本を同梱します。

## GUI・CUIの共通Release

GUIとCUIは同じ `gui/Info.plist` のバージョンを利用します。
**Build Rogue for macOS (GUI and CUI)** の実行時に下書き作成を指定すると、GUI用ZIP、CUI用tar.gz、SHA-256、更新候補のHomebrew Formulaを同じGitHub Release下書きに添付します。公開操作は手動で行います。具体的な手順は [`build/README.md`](build/README.md) を参照してください。
