# Rogue for macOS — GUI版ランチャーのソースコード

このディレクトリには、[Rogue for macOS](https://leopard-gecko.github.io/jrogue/) の **GUI版ランチャー**のAppleScriptソースコードを収録しています。

- [`Rogue_for_macOS.applescript`](Rogue_for_macOS.applescript) — GUI版ランチャーのAppleScriptObjCソース（全文）

## 対応するRogue

Rogue 5.4、Rogue Clone III、Rogue DOS Tribute、Rogue 5.2、Rogue 3.6、Rogue 3.4のほか、Rogue Clone II、ローグ・クローン２ 日本語版1.3、Rogue Hybrid Editionに対応しています。

日本語・英語の切り替え（対応版のみ）、ゲーム設定、セーブからの再開、案内書の表示などができます。[CUI版ランチャー](../README.md) とプレイヤー情報・バージョン別設定・セーブファイルを共有します。

## ソースコードについて

2026年12月5日時点のGUI版ソースです。バージョン選択の表示順をCUI版058とそろえ、**Rogue 5.2 → Rogue 3.6** の順にしています。

Rogue 5.4では、ゲーム本体の仕様変更に合わせて識別の巻物の種類をまとめる設定を廃止し、モード設定に「ジャンプ」を追加しています。

このファイルは**コンパイル前のソースコード**であり、単独で配布用GUIアプリケーション一式を構成するものではありません。GUIアプリには、ソース内で参照する `image_light.png`、`image_dark.png` などの画像、および対応するRogue実行ファイルが別途必要です。これらはこのディレクトリには含まれていません。

GUI版アプリケーションの入手と利用案内は、[Rogue for macOS 配布サイト](https://leopard-gecko.github.io/jrogue/) をご覧ください。

ソースコードの更新履歴はGitHubのコミット履歴から確認できます。
