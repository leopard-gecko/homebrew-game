# Rogue for macOS — GUIランチャー

このディレクトリはGUI版AppleScriptObjCランチャーのソース、画像、アイコン、設定情報、配布用文書を管理します。[GUI配布サイト](https://leopard-gecko.github.io/jrogue/)も参照してください。

## ファイル構成

| ファイル・ディレクトリ | 用途 |
| --- | --- |
| `Rogue_for_macOS.applescript` | GUIランチャー本体のソース |
| `Info.plist` | アプリ名・識別子・GUI/CUI共通の版数 |
| `Assets.car` | アプリアイコン素材 |
| `image_dark.png` / `image_light.png` | アプリ内表示画像 |
| `image_dark.webp` / `image_light.webp` | 元画像（配布アプリでは未使用） |
| `build/` | コンパイル、Universal化、検証、配布物作成の内部スクリプト |
| `homebrew/` | Homebrew GUI用のローカルコンパイル・Finder登録・検証 |
| `docs/` | HTML案内書とライセンス・原典文書 |

Universal配布用GUIアプリは10種類のRogueを11本のUniversal Binaryとして内蔵します（Rogue 5.4 JECの通常版・ウィザード版を含む）。CUI版は、ゲーム本体を別途Homebrewから起動します。両ランチャーはプレイヤー設定とセーブ・スコア保存先を共有します。

## 配布アプリの構成

```text
Rogue_for_macOS_Universal.zip
├── Rogue.app/
│   └── Contents/
│       ├── Info.plist
│       ├── MacOS/       （appletとゲーム実行ファイル11本）
│       └── Resources/   （画像・スクリプト・ビルド情報）
├── 始めにお読みください.html
├── 運命の洞窟への案内書.html
└── LICENSE/
```

更新履歴は `docs/始めにお読みください.html` に記載します。案内書とライセンスは署名済みのアプリバンドル外に同梱します。アプリは**アドホック署名**であり、Developer ID署名・Apple公証は行いません。

**ビルド・版数変更・Release公開・Formula更新の操作手順は [LOCAL_BUILD_README.md](../LOCAL_BUILD_README.md) に一本化しています。** 内部処理の一覧は [build/README.md](build/README.md) を参照してください。

Homebrew GUI版ではゲーム本体は内蔵せず、各Formulaの実行ファイルを呼び出します。作成方法は [homebrew/README.md](homebrew/README.md) を参照してください。
