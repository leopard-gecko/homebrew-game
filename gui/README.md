# Rogue for macOS — GUI版ランチャー

このディレクトリは **Rogue for macOS（GUI版）** のAppleScriptObjCソースコードと画像・アイコン素材を管理する場所です。GUI版の配布は [Rogue for macOS](https://leopard-gecko.github.io/jrogue/) で行っています。

## 内容

| ファイル | 役割 |
| --- | --- |
| `Rogue_for_macOS.applescript` | GUI版ランチャーの編集可能なAppleScript全文。5.4の識別巻き物オプション廃止・ジャンプ設定対応済み |
| `image_dark.png` | ダークモード用画面画像。AppleScriptが実際に読み込むファイル |
| `image_light.png` | ライトモード用画面画像。AppleScriptが実際に読み込むファイル |
| `image_dark.webp` / `image_light.webp` | 提供された元画像。アプリの直接実行には不要 |
| `Assets.car` | AppIcon／jrogueを含むコンパイル済みアセットカタログ。アプリアイコン用の参考・組込み素材 |
| `Info.plist` | 提供されたアプリのバンドル設定。表示名、識別子、アイコン、Apple Eventsの使用説明などを含む |

2枚のPNGは、元のWebP（1672×941ピクセル）を画像サイズを変えずに変換したものです。ソースコード上の画像名は **`.png`** のままです。

## 対応するRogue

- `rogue54` — Rogue 5.4.5 JEC
- `rogue-c3` — Rogue Clone III JEC
- `rogue-dos` — Rogue DOS Tribute
- `rogue52` — Rogue 5.2 JEC
- `rogue36` — Rogue 3.6 JEC
- `rogue34` — Rogue 3.4 JEC
- `rogue-c2` — Rogue Clone II JEC（追加モード）
- `roguec2j` — ローグ・クローン２ 日本語版1.3（追加モード）
- `roguehe` — Rogue Hybrid Edition（追加モード）

GUI版と[CUI版 `rogue-mac`](../README.md) は、プレイヤー情報、ゲーム設定、セーブ・スコアファイルを共有します。対応バージョンに応じて日本語／英語を切り替えられます。

## macOSアプリの作成について

このフォルダは**アプリ作成用の素材一式**であり、macOSの `.app` が完成した状態ではありません。

1. macOSの「スクリプトエディタ」で `Rogue_for_macOS.applescript` を開き、コンパイル・**アプリケーション形式で書き出し**ます。アプリ化にはmacOS上での操作が必要です。
2. 現在のスクリプトは `path to me` からアプリバンドルのルートを参照するため、書き出した `.app` の **直下**に `image_light.png`、`image_dark.png` を配置する構造を前提にしています。同じく各Rogue実行ファイルも `.app` 直下を参照します。スクリプトを修正して `Contents/Resources`・`Contents/MacOS` へ配置する場合は、それに合わせてパスの実装を変更してください。GitHubの `gui/` に配置するだけではアプリ内に自動で組み込まれません。
3. 各実行ファイルが対象Mac（Apple Silicon／Intel）のアーキテクチャに対応し、実行権限（`chmod +x`）があり、必要な動的ライブラリを利用できるか確認します。
4. 添付された `Info.plist` は元の内容を変えずに収録しています。アプリケーション形式で書き出すと `.app/Contents/Info.plist` が生成されるため、**自動生成された内容と比較してから**必要な設定を反映してください。`Assets.car` は通常 `.app/Contents/Resources/` に配置します。`Info.plist` の `CFBundleIconFile` は `AppIcon`、`CFBundleIconName` は `applet` なので、アイコン名の整合性は実機で確認が必要です。
5. 配布するアプリでは、コード署名・公証（必要な配布方法の場合）と、起動・言語切替・セーブ再開・Terminal操作の実機確認を行ってください。

**備考:** 現行AppleScriptはアプリバンドル内にゲーム実行ファイルとPNG画像を置くことを前提としています。完成した `.app` を配布する際は、標準的なバンドル構造（`Contents/Resources` など）に整理することも検討してください。

ソースの更新履歴はGitHubのコミット履歴を参照してください。
