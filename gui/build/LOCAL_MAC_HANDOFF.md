# Rogue for macOS：GitHub軽量ビルド → Macでアプリ生成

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
