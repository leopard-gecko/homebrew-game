# Rogue for macOS — 完全ローカルビルド 第1段階

この一式は、Mac mini M4などのApple Silicon Mac **1台** で、既存の固定コミットに基づく9種類のRogue、合計10本の実行ファイルを **arm64 / x86_64別々に** コンパイル・検査するためのものです。GitHub ActionsやGitHubのArtifactsを利用しません。

## 導入

1. ZIPの内容を `homebrew-game` の既存ソースフォルダに、**ディレクトリ構造を保って上書き**します。GUI / CUI本体のファイルは変更しません。
2. XcodeまたはXcode Command Line Tools、Rosettaをインストールします。Rosettaを未導入の場合はmacOSの案内に従ってください（ターミナルでは `softwareupdate --install-rosetta`）。
3. 先に `Build_Rogue_for_macOS_Local_Stage1.command` を `--check-only` 付きで実行し、arm64とx86_64の簡単なコンパイルを検査します。
4. 成功したら `Build_Rogue_for_macOS_Local_Stage1.command` をダブルクリックして実行します。

ターミナルからは以下のように実行できます（`homebrew-game` フォルダ内）。

```bash
bash Build_Rogue_for_macOS_Local_Stage1.command --check-only
bash Build_Rogue_for_macOS_Local_Stage1.command
# 2回目以降はネット接続なしでも再利用可能
bash Build_Rogue_for_macOS_Local_Stage1.command --offline
```

## 保存先

`~/Downloads/Rogue_for_macOS_Builds/Local_Stage1_日時/` の下に以下が出力されます。

- `native/arm64/`：Apple Silicon用10本
- `native/x86_64/`：Intel用10本
- `rogue-native-arm64.tar.gz` / `rogue-native-x86_64.tar.gz`：CPU別の実行ファイルのアーカイブ
- `SHA256SUMS`：アーカイブのチェックサム
- `build.log`：全工程のログ

元ソースは `~/Library/Caches/Rogue-for-macOS/Sources/` にGitのbareリポジトリとして保存されます。対象コミットがキャッシュ内にあれば再ダウンロードしません。`--offline` のときは不足分を取得せず、明確なエラーで止まります。ソースは `gui/build/sources.json` の固定コミットであり、実行のたびに最新ブランチへ変更されるわけではありません。

## 第1段階の範囲

既存の `gui/build/build-rogues.sh` に、任意の `ROGUE_SOURCE_CACHE` を使ってローカルのソースを読む機能だけを追加しています。引数を従来どおり指定してGitHub Actionsから実行する場合は、以前の取得方式のままです。

Intel向けビルドでは、Rosettaでx86_64シェルを起動するだけでなく、Appleのコンパイラに `-arch x86_64` を明示します。arm64版も `-arch arm64` を指定し、いずれも `lipo` で出力CPUを検証します。各RogueのMakefileの既定のコンパイル設定は維持し、`CC` だけを指定します。

第1段階では `lipo -archs` によってCPU別バイナリを検査し、`source-commits.tsv` が両方一致することを確認します。まだUniversal Binaryへの結合、`Rogue.app` とCUI tar.gzの配布物作成、GitHub Releaseへの添付は行いません。これは次の段階の作業です。

**注意：** Mac上での実ビルドはまだこの作業環境から実行できていません。macOSのツールチェーン／Rosettaの実機確認は `--check-only`、ゲーム本体の確認は本実行で行ってください。`--check-only` はソース取得を行いません。
