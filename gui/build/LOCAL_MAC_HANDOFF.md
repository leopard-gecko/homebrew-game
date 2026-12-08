# Rogue for macOS：ワンクリックでMac上のGUIを生成（第2段階）

**`Build_Rogue_for_macOS.command` をダブルクリック**すると、成功済みの最新の
`Build Rogue for macOS (finish on local Mac)` 実行回を検索し、GitHubから
CPU別ゲーム・CUI・引き渡し情報を自動で取得します。その後、同一コミットのソースを取得し、
Universal Binaryの結合、AppleScriptアプリの生成、アドホック署名、ZIP作成、検証を実行します。
GitHubへのセルフホストランナー登録は不要です。

## 初回のみ必要な準備

- macOS。GUIの外観を現在の成功済み版に合わせるには**macOS 26を推奨**します。
- Xcode Command Line Tools（初回に `xcode-select --install`）。
- HomebrewとGitHub CLI（`brew install gh`）。
- GitHub CLIで `gh auth login` を一度実行し、GitHubへの認証を済ませておきます。
- インターネット接続。`git`、Python 3、`osacompile`、`codesign`、`lipo` 等が利用可能であること。

## 使い方（毎回）

1. GitHubの軽量ワークフローが成功していることを確認します。**すでに成功済みの実行回を再利用できます。**
2. リポジトリ一式をダウンロードして展開し、ルートにある **`Build_Rogue_for_macOS.command` をダブルクリック**します。
3. Terminalに進行状況が表示されます。すべて成功したら、表示された完成先を確認します。

完成品の保存先は `~/Downloads/Rogue_for_macOS_Builds/Run_実行番号/dist/` です。
同じ実行回を再処理する場合は `_2`、`_3` など別フォルダに保存します。既存の結果は上書きしません。

| 完成品 | 内容 |
| --- | --- |
| `Rogue.app` | Macで作成・署名したGUIアプリ |
| `Rogue_for_macOS_Universal.zip` | そのGUIアプリの配布用ZIP（追加のZIP包装なし） |
| `rogue-mac-0.67.tar.gz` | 同じソースコミットのCUI配布物（バージョン番号は自動） |
| `SHA256SUMS` | GUI ZIPとCUI tar.gzのチェックサム |

すべての操作記録は各作業フォルダの `build.log` に保存します。エラー時は処理を停止し、
失敗した実行回の情報を残します。

### ターミナルからの指定（任意）

```bash
# 最新の成功済みビルドを取得し、Rogue.appまで作成
bash Build_Rogue_for_macOS.command

# GitHub Actionsの特定の成功済み実行番号を使用する
bash Build_Rogue_for_macOS.command 47936294548

# 取得・コミット・SHA-256の確認だけ実行（GUIは生成しない）
bash Build_Rogue_for_macOS.command 47936294548 --verify-only
```

`--verify-only` はリリース前のデータ照合にも利用できます。GUIのコンパイルと署名は行いません。

## 実施するチェックと安全性

- 実行番号を省略した場合は、標準ブランチの**成功済み軽量ワークフロー**の最新の1回だけを選択します。
- 選択した実行回が指定リポジトリ・軽量ワークフロー・標準ブランチ・成功済みであることを検査します。
- AppleScriptとビルドスクリプトは、その実行回の**正確なソースコミット**から取得します。
- 四つのArtifactsは、**すべて同一GitHub Actions実行番号**から取得します。
- ソースコミット、各ゲームの固定ソースSHA、CUI版数、引き渡しメタデータ、SHA-256を確認します。
- Universal結合後は両アーキテクチャとmacOS標準の動的ライブラリ依存を確認します。
- 署名後およびZIP再展開後に、`verify-app.sh` でアプリ構成・署名を確認します。
- GUI・CUIのバージョンが不一致なら停止します。
- **GitHub Releaseは作成も公開もしません。** Homebrew Formulaも自動で変更しません。

一般配布にはDeveloper ID署名とApple公証が別途必要です。今回の署名は開発・検証用の**アドホック署名**です。
Finderで`.command`の起動が制限された場合は、コードの入手元と内容を確認してから、
Terminalで `bash Build_Rogue_for_macOS.command` を実行してください。
未知のファイルに対して無条件に隔離属性を解除することはおすすめしません。

## 従来の手動手順

以下は第1段階で用意した手動手順です。ワンクリック版でも同じ検証・結合スクリプトを使います。


## この段階で実装した範囲

`.github/workflows/build-for-local-mac.yml` は、ゲーム9種類・実行ファイル10本を
**arm64**／**x86_64** 向けにそれぞれコンパイルし、CUIランチャーの配布用tar.gzも生成します。
さらにUbuntuでアーカイブ内容、2つのCPUのソースコミット、CUIとGUIの共通版数を確認し、
チェックサムと `handoff.json` を作ります。

**Universal Binaryへの結合・AppleScriptアプリ生成・署名はGitHubで行いません。**
そのためmacOS 26ランナーと結合専用macOS 15ランナーは起動しません。
GitHubへ登録するセルフホストランナーも使いません。

既存の `build-gui-universal.yml`（GitHub完結ビルド）は残します。

## GitHubのWeb画面での実行

1. この一式をGitHubの `leopard-gecko/homebrew-game` にフォルダごと登録します。
2. **Actions → Build Rogue for macOS (finish on local Mac) → Run workflow** を実行します。
3. 最終ジョブ **Validate and publish local Mac handoff manifest** が成功したら、
   その実行番号を記録します。全ジョブが成功して初めて有効なビルドです。
4. **Artifacts** から4つを取得します。

| Artifact名 | ZIPを展開して得られるもの |
| --- | --- |
| `rogue-native-arm64` | `rogue-macos-arm64.tar.gz` |
| `rogue-native-x86_64` | `rogue-macos-x86_64.tar.gz` |
| `rogue-cui-source` | `rogue-mac-0.67.tar.gz`（版数は自動設定） |
| `rogue-local-handoff` | `handoff.json`、`SHA256SUMS` |

上記ZIPは**ビルド途中の受渡し用**で、最終配布用アプリではありません。
GitHub CLIによるダウンロードを優先し、`actions/upload-artifact@v6` の
標準ZIP形式を使用しています（tar.gzそのものを勝手に二重圧縮する公開仕様ではありません）。

## Macでの手動動作確認（次段階でワンクリック化する処理）

必要条件：macOSとXcode Command Line Tools（`xcode-select --install`）、
GitHub CLI（`brew install gh`、`gh auth login`）、git、Python 3。
現在のGUIと同じデザインを生成するためにはmacOS 26を推奨します。

`RUN_ID` は**軽量ワークフローの成功済みの実行番号**を設定してください。
次のコマンドはターミナルのbashで、変更せずコピーできる形にしています。

```bash
set -euo pipefail
REPO="leopard-gecko/homebrew-game"
RUN_ID="ここに成功した実行番号を入力"
WORK="$HOME/Downloads/RogueLocalBuild-$RUN_ID"
mkdir -p "$WORK/archives/arm64" "$WORK/archives/x86_64" "$WORK/archives/cui" "$WORK/archives/manifest"

gh auth status
test "$(gh run view "$RUN_ID" --repo "$REPO" --json conclusion --jq '.conclusion')" = success
SOURCE_SHA="$(gh run view "$RUN_ID" --repo "$REPO" --json headSha --jq '.headSha')"

gh run download "$RUN_ID" --repo "$REPO" --name rogue-native-arm64 --dir "$WORK/archives/arm64"
gh run download "$RUN_ID" --repo "$REPO" --name rogue-native-x86_64 --dir "$WORK/archives/x86_64"
gh run download "$RUN_ID" --repo "$REPO" --name rogue-cui-source --dir "$WORK/archives/cui"
gh run download "$RUN_ID" --repo "$REPO" --name rogue-local-handoff --dir "$WORK/archives/manifest"

git clone "https://github.com/$REPO.git" "$WORK/source"
git -C "$WORK/source" checkout --detach "$SOURCE_SHA"
cd "$WORK/source"

# 同じソースコミットの検証スクリプトで成果物を再検査
python3 gui/build/verify-local-handoff.py \
  "$WORK/archives/arm64/rogue-macos-arm64.tar.gz" \
  "$WORK/archives/x86_64/rogue-macos-x86_64.tar.gz" \
  "$WORK/archives/cui/rogue-mac-0.67.tar.gz" \
  "$WORK/handoff-check"
cmp "$WORK/handoff-check/SHA256SUMS" "$WORK/archives/manifest/SHA256SUMS"

mkdir -p "$WORK/native/arm64" "$WORK/native/x86_64"
tar -xzf "$WORK/archives/arm64/rogue-macos-arm64.tar.gz" -C "$WORK/native/arm64"
tar -xzf "$WORK/archives/x86_64/rogue-macos-x86_64.tar.gz" -C "$WORK/native/x86_64"
bash gui/build/merge-universal.sh "$WORK/native/arm64" "$WORK/native/x86_64" "$WORK/universal"
bash gui/build/package-app.sh "$WORK/universal" "$WORK/dist"
bash gui/build/verify-app.sh "$WORK/dist/Rogue.app"
bash gui/build/verify-version-pair.sh "$WORK/dist/Rogue.app" \
  "$WORK/archives/cui/rogue-mac-0.67.tar.gz"

printf '完成: %s\n' "$WORK/dist/Rogue_for_macOS_Universal.zip"
```

`rogue-mac-0.67.tar.gz` の番号は新バージョンでは適宜読み替えてください。
次段階では手入力や上記コマンドの実行を不要にする
**`Build_Rogue_for_macOS.command`（Macのワンクリック実行）** を追加します。

## 安全性・配布上の注意

- ソースはGitHub実行番号から取得したコミットをcheckoutし、手元の最新masterを勝手に混ぜません。
- `source-commits.tsv` を2アーキテクチャ間・固定マニフェスト間で照合します。
- ファイル名とSHA-256が一致しない場合は中断します。
- GUIはアドホック署名であり、Developer ID署名・Apple公証済みの一般配布物ではありません。
- この軽量ワークフローではGitHub Releaseを作成・更新しません。
- 手元でのmacOS 26環境の実行・GUI描画テストは、実機での確認が必要です。

## ローカルMacからGitHub Release下書きを作成する場合

第2段階のワンクリックビルドが成功した後は、再ビルドせずに
`Prepare_Rogue_for_macOS_Release.command` をダブルクリックしてください。
詳細は [LOCAL_MAC_RELEASE.md](LOCAL_MAC_RELEASE.md) を参照してください。
