# Rogue for macOS — 完全ローカルビルド 第2段階

第1段階で **arm64 / x86_64 各10本のRogue** が正常にビルドされたことを前提に、**GitHub Actionsを使わずMacだけでUniversal Binary・GUI版・CUI版を作成**します。

## 実行方法

1. このセットを、前回使用した `homebrew-game` のソースフォルダに、ディレクトリ構造を維持して上書きします。
2. Macで第1段階のビルドが完了し、`~/Downloads/Rogue_for_macOS_Builds/Local_Stage1_日時/` に `rogue-native-arm64.tar.gz`、`rogue-native-x86_64.tar.gz`、`SHA256SUMS`、`build.log` が存在することを確認します。
3. `Build_Rogue_for_macOS_Local_Stage2.command` をダブルクリックします。

Terminalからの実行例:

```bash
# 最新の第1段階の成果物を使う
bash Build_Rogue_for_macOS_Local_Stage2.command

# 先に第1段階のアーカイブと固定コミットだけを検証
bash Build_Rogue_for_macOS_Local_Stage2.command --check-only

# 古いビルドや特定のビルドを明示する
bash Build_Rogue_for_macOS_Local_Stage2.command \
  --stage1 "$HOME/Downloads/Rogue_for_macOS_Builds/Local_Stage1_20261208_203656"
```

引数なしでは、名前の日時が最も新しい `Local_Stage1_*` フォルダを使用します。**最新フォルダが失敗・未完了であれば停止します**。古い成果物への無断の切り替えは行いません。

第2段階は第1段階のアーカイブを再利用し、ソース取得やRogueの再コンパイルは行いません。ネット接続もGitHub Actionsも不要です。

## 保存先

成功時は `~/Downloads/Rogue_for_macOS_Builds/Local_Stage2_日時/` に保存されます。

```text
Local_Stage2_日時/
├── dist/
│   ├── Rogue.app                              （検査済みのmacOSアプリ）
│   ├── Rogue_for_macOS_Universal.zip          （GUI配布ZIP、文書付き）
│   ├── rogue-mac-0.67.tar.gz                  （CUI配布用、版数は連動）
│   └── SHA256SUMS                             （上記2つの配布アーカイブ）
├── archives/
│   └── Rogue_for_macOS_Universal_Binaries.tar.gz
├── native/                                    （第1段階を安全に展開した入力）
├── universal/                                 （結合した10本）
├── zip-check/                                 （GUI ZIPの再展開と署名検査用）
└── build.log
```

GUI ZIPの中では `Rogue.app`、`始めにお読みください.html`、`運命の洞窟への案内書.html`、`LICENSE/` が並びます。文書はアプリバンドルの**外**に配置するため、署名後に文書を追加して署名を無効にすることはありません。CUI tar.gzはHomebrew向けの従来の4ファイル構成を維持します。

## 実施する検査

- 第1段階の両アーカイブについてSHA-256を検証し、欠落・改変・余分なファイル・危険なアーカイブパスを拒否します。
- 元の `gui/build/sources.json` の固定コミットと両CPU用の `source-commits.tsv` を比較します。`gui/Info.plist` と第1段階のログに記録された版数も照合します。
- `lipo` で10本のarm64/x86_64バイナリを結合し、CPU構成と依存ライブラリを検査します。
- `osacompile` でGUIを生成し、ゲーム本体とアプリ全体をアドホック署名して検証します。
- ZIPを再展開して `Rogue.app` の構成・署名を再検査し、添付HTML・LICENSEの主要文書が元ソースと一致することを検査します。
- GUIとCUIが同じバージョンであること、および配布アーカイブのチェックサムを検査します。

## 注意事項

- 第2段階を実装した環境はLinuxです。**macOSの `osacompile`、`codesign`、`ditto` を用いた実機ビルドは未確認**です。問題があれば `Local_Stage2_日時/build.log` の末尾をご確認ください。
- macOS標準の `osacompile` が生成するアプレット自体もUniversalであることを、既存の `verify-app.sh` が要求します。OS/Xcodeの環境によりこの条件を満たさない場合は、そこで停止します。
- 完成アプリの署名は**アドホック署名**です。Developer ID署名・Appleの公証は行っていません。一般配布前には別途対応が必要です。
- **GitHubへのコミット・Releaseの準備・公開は行いません。** それらは後の段階で扱います。
- GUI版・CUI版ランチャー本体、各Rogueのゲームソース、ライセンス・案内書は今回変更していません。
