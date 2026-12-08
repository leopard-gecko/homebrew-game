# Rogue for macOS — GUIランチャー

このディレクトリはGUI版AppleScriptObjCランチャーのソース、アプリ用画像、アイコン、メタデータ、同梱文書を管理します。[配布サイト](https://leopard-gecko.github.io/jrogue/) もご覧ください。

## ファイルの構成

| ファイル・ディレクトリ | 用途 |
| --- | --- |
| `Rogue_for_macOS.applescript` | GUI版AppleScriptの全ソース |
| `Info.plist` | アプリ名・識別子・共通バージョンの元データ |
| `image_dark.png` / `image_light.png` | アプリ内で表示する画像 |
| `image_dark.webp` / `image_light.webp` | 元画像（配布アプリでは未使用） |
| `Assets.car` | コンパイル済みアイコン素材 |
| `build/` | CPU別ビルド、Universal化、アプリ作成、検証、Release準備用スクリプト |
| `docs/` | 配布用HTML・ライセンス文書 |

GUI版はRogue 5.4.5 JEC（通常版・ウィザード版）、Clone III JEC、DOS Tribute、5.2 JEC、3.6 JEC、3.4 JEC、Clone II JEC、ローグ・クローン２日本語版1.3、Hybrid Editionの**9種類・10本の実行ファイル**を内蔵します。

## Macでアプリを作成

リポジトリのルートにある **`Build_Rogue_for_macOS_Local.command`** をダブルクリックしてください。Mac上でarm64・x86_64両方のバイナリを作り、Universal Binaryに結合し、GUIアプリとCUI配布ファイルを生成します。GitHub Actionsは不要です。

```bash
bash Build_Rogue_for_macOS_Local.command --check-only
bash Build_Rogue_for_macOS_Local.command
```

完成品の例：

```text
~/Downloads/Rogue_for_macOS_Builds/Local_Stage3_日時/stage2/dist/
├── Rogue.app
├── Rogue_for_macOS_Universal.zip
├── rogue-mac-0.67.tar.gz
└── SHA256SUMS
```

アプリ構造：

```text
Rogue.app/
└── Contents/
    ├── Info.plist
    ├── MacOS/
    │   ├── applet
    │   └── bin/           （Universalゲーム10本）
    └── Resources/
        ├── Scripts/main.scpt
        ├── image_dark.png
        ├── image_light.png
        ├── Assets.car
        └── BuildInfo/     （ソースコミット・チェックサム）
```

GUI配布ZIPの最上位には、上記 `Rogue.app/` のほかに `始めにお読みください.html`、`運命の洞窟への案内書.html`、`LICENSE/` を入れます。書類はアプリバンドル外に配置し、署名を無効にしません。

## 配布と検証

`build/package-app.sh` は `osacompile` でアプリを作成し、内蔵バイナリとアプリ全体に**アドホック署名**してからZIPを生成します。`build/verify-app.sh` はCPU構成・アプリ構造・署名を検査します。ただしDeveloper ID署名・Apple公証ではありません。ダウンロードしたアプリの起動時にはGatekeeperの制限があります。

共通版数は `Info.plist` の `CFBundleShortVersionString` で1か所管理します。CUIランチャーはHomebrewから別途インストールしたゲーム実行ファイルを起動するため、GUIに内蔵したバイナリと必ずしも同一ではありません。両ランチャーは設定とセーブ・スコア保存先を共有します。

Releaseの非公開下書きはルートの **`Prepare_Rogue_for_macOS_Local_Release.command`** で作成します。実行前にGitHubの標準ブランチへ同じソースを反映してください。下書きは手動で公開します。詳細は [ビルド手順](build/README.md) と [リリース手順](../LOCAL_BUILD_STAGE4_README.md) を参照してください。
