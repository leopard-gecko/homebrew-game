#!/bin/bash
# Rogue for macOS: one-click local finishing from a verified GitHub Actions run.
# Usage: double-click, or: bash Build_Rogue_for_macOS.command [RUN_ID] [--verify-only]
# This is NOT a GitHub Actions runner. It never publishes a GitHub Release.
set -euo pipefail

REPO='leopard-gecko/homebrew-game'
WORKFLOW='.github/workflows/build-for-local-mac.yml'
RUN_ID=''
VERIFY_ONLY=0
WORK=''

print_help() {
  cat <<'HELP'
Rogue for macOS — ローカルビルド

ダブルクリック: 成功済みの最新GitHub軽量ビルドからRogue.appを作成
ターミナル: bash Build_Rogue_for_macOS.command [RUN_ID] [--verify-only]
  RUN_ID          指定した実行回の成果物だけを使用
  --verify-only   ダウンロードと整合性検査のみ実行（GUIは生成しない）
  --help          この説明を表示

必要: GitHub CLI (gh)、gh auth login、git、Python 3、Xcode Command Line Tools
配布物は ~/Downloads/Rogue_for_macOS_Builds/ 以下へ保存します。
このスクリプトはGitHub Releaseを作成・更新・公開しません。
HELP
}

finish() {
  local result=$?
  trap - EXIT
  printf '\n'
  if [[ "$result" -eq 0 ]]; then
    printf '完了しました。\n'
  else
    printf 'エラー: 処理を停止しました（終了コード %s）。\n' "$result" >&2
    [[ -z "$WORK" ]] || printf '作業フォルダ: %s\n' "$WORK" >&2
    printf '上記のログを確認してください。既存の配布ファイルは変更していません。\n' >&2
  fi
  if [[ -t 0 ]]; then
    printf '\nReturnキーで終了します: '
    read -r _answer || true
  fi
  exit "$result"
}
trap finish EXIT

for arg in "$@"; do
  case "$arg" in
    --help|-h) trap - EXIT; print_help; exit 0 ;;
    --verify-only) VERIFY_ONLY=1 ;;
    *)
      if [[ -z "$RUN_ID" && "$arg" =~ ^[1-9][0-9]*$ ]]; then
        RUN_ID="$arg"
      else
        echo "指定できない引数です: $arg" >&2
        print_help >&2
        exit 2
      fi
      ;;
  esac
done

printf '=== Rogue for macOS / ローカルビルド ===\n'
if [[ "$VERIFY_ONLY" -eq 0 && "$(uname -s)" != 'Darwin' ]]; then
  echo 'GUIアプリの作成にはMacが必要です（検証のみなら --verify-only）。' >&2
  exit 2
fi
for tool in gh git python3 tar shasum cmp; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "必要なコマンドが見つかりません: $tool" >&2
    if [[ "$tool" == gh ]]; then
      echo 'Homebrewで brew install gh を実行し、gh auth login で認証してください。' >&2
    fi
    exit 2
  fi
done
if [[ "$VERIFY_ONLY" -eq 0 ]]; then
  for tool in xcrun xcode-select lipo otool osacompile codesign ditto plutil; do
    command -v "$tool" >/dev/null 2>&1 || {
      echo "Macのビルド用コマンドが見つかりません: $tool" >&2
      echo 'xcode-select --install でXcode Command Line Toolsを導入してください。' >&2
      exit 2
    }
  done
  xcode-select -p >/dev/null 2>&1 || {
    echo 'Xcode Command Line Toolsを設定してください（xcode-select --install）。' >&2
    exit 2
  }
  MACOS_VERSION="$(sw_vers -productVersion)"
  printf 'MacのOS: %s\n' "$MACOS_VERSION"
  case "$MACOS_VERSION" in 26.*) : ;;
    *) echo '注意: 現行GUIの外観はmacOS 26で検証しています。別OSでは表示が変わる可能性があります。' ;;
  esac
fi

if ! gh auth status -h github.com >/dev/null 2>&1; then
  echo 'GitHub CLIにログインしていません。ターミナルで gh auth login を実行してください。' >&2
  exit 2
fi
DEFAULT_BRANCH="$(gh api "repos/$REPO" --jq '.default_branch')"
[[ -n "$DEFAULT_BRANCH" && "$DEFAULT_BRANCH" != null ]] || {
  echo 'GitHubリポジトリの標準ブランチを取得できませんでした。' >&2; exit 1
}
if [[ -z "$RUN_ID" ]]; then
  printf '成功済みの最新軽量ビルドを探しています…\n'
  RUN_ID="$(gh run list --repo "$REPO" --workflow build-for-local-mac.yml \
    --branch "$DEFAULT_BRANCH" --status success --limit 1 \
    --json databaseId --jq '.[0].databaseId')"
  [[ "$RUN_ID" =~ ^[1-9][0-9]*$ ]] || {
    echo '成功済みの軽量ビルドがありません。GitHub Actionsで軽量ビルドを実行してください。' >&2
    exit 1
  }
fi
printf '対象実行番号: %s\n' "$RUN_ID"

BASE="$HOME/Downloads/Rogue_for_macOS_Builds"
mkdir -p "$BASE"
chmod 700 "$BASE"
WORK="$BASE/Run_${RUN_ID}"
suffix=2
while [[ -e "$WORK" ]]; do
  WORK="${BASE}/Run_${RUN_ID}_${suffix}"
  suffix=$((suffix + 1))
done
mkdir -m 700 "$WORK"
# Preserve console output for troubleshooting; no existing build is overwritten.
exec > >(tee -a "$WORK/build.log") 2>&1
printf '作業フォルダ: %s\n' "$WORK"

gh api "repos/$REPO/actions/runs/$RUN_ID" > "$WORK/run.json"
SOURCE_SHA="$(python3 - "$WORK/run.json" "$REPO" "$WORKFLOW" "$DEFAULT_BRANCH" <<'PY_RUN'
import json,re,sys
run=json.load(open(sys.argv[1],encoding='utf-8'))
repo,workflow,branch=sys.argv[2:]
assert run.get('repository',{}).get('full_name')==repo, 'Repository mismatch'
assert run.get('path','').split('@')[0]==workflow, 'This is not the local-Mac build workflow'
assert run.get('head_branch')==branch, 'Workflow was not built from the default branch'
assert run.get('status')=='completed' and run.get('conclusion')=='success', 'Workflow is not successful'
sha=run.get('head_sha','')
assert re.fullmatch(r'[0-9a-f]{40}',sha), 'Invalid head SHA'
print(sha)
PY_RUN
)"
printf 'ソースコミット: %s\n' "$SOURCE_SHA"

printf '\n[1/5] 成果物4種類をGitHubから取得します…\n'
mkdir -p "$WORK/archives/arm64" "$WORK/archives/x86_64" \
         "$WORK/archives/cui" "$WORK/archives/manifest"
gh run download "$RUN_ID" --repo "$REPO" --name rogue-native-arm64 --dir "$WORK/archives/arm64"
gh run download "$RUN_ID" --repo "$REPO" --name rogue-native-x86_64 --dir "$WORK/archives/x86_64"
gh run download "$RUN_ID" --repo "$REPO" --name rogue-cui-source --dir "$WORK/archives/cui"
gh run download "$RUN_ID" --repo "$REPO" --name rogue-local-handoff --dir "$WORK/archives/manifest"

printf '\n[2/5] GitHubビルドと同じソースコミットを取得します…\n'
mkdir -p "$WORK/source"
git -C "$WORK/source" init -q
git -C "$WORK/source" remote add origin "https://github.com/$REPO.git"
git -C "$WORK/source" fetch --quiet --depth=1 origin "$SOURCE_SHA"
git -C "$WORK/source" checkout --quiet --detach FETCH_HEAD
ACTUAL_SHA="$(git -C "$WORK/source" rev-parse HEAD)"
[[ "$ACTUAL_SHA" == "$SOURCE_SHA" ]] || {
  echo 'ソースコミットが一致しません。処理を中断します。' >&2; exit 1
}
cd "$WORK/source"
VERSION="$(python3 - <<'PY_VERSION'
from pathlib import Path
import plistlib,re
v=plistlib.loads(Path('gui/Info.plist').read_bytes())['CFBundleShortVersionString']
if not isinstance(v,str) or not re.fullmatch(r'[0-9]+\.[0-9]+(?:\.[0-9]+)?',v):
    raise SystemExit('Invalid GUI/CUI project version')
print(v)
PY_VERSION
)"
ARM="$WORK/archives/arm64/rogue-macos-arm64.tar.gz"
INTEL="$WORK/archives/x86_64/rogue-macos-x86_64.tar.gz"
CUI="$WORK/archives/cui/rogue-mac-${VERSION}.tar.gz"

printf '\n[3/5] ゲーム・CUI・引き渡し情報の整合性を確認します…\n'
GITHUB_SHA="$SOURCE_SHA" python3 gui/build/verify-local-handoff.py \
  "$ARM" "$INTEL" "$CUI" "$WORK/handoff-check"
cmp "$WORK/handoff-check/SHA256SUMS" "$WORK/archives/manifest/SHA256SUMS" || {
  echo 'GitHubに保存されたSHA256SUMSとローカル検証結果が異なります。' >&2; exit 1
}
python3 - "$WORK/handoff-check/handoff.json" "$WORK/archives/manifest/handoff.json" "$SOURCE_SHA" "$VERSION" <<'PY_META'
import json,sys
with open(sys.argv[1],encoding='utf-8') as f: local=json.load(f)
with open(sys.argv[2],encoding='utf-8') as f: remote=json.load(f)
if local!=remote or remote.get('source_commit')!=sys.argv[3] or remote.get('version')!=sys.argv[4]:
    raise SystemExit('Handoff metadata differs from verified GitHub run or version')
print('GitHub handoff metadata and SHA256 checksums are consistent.')
PY_META

if [[ "$VERIFY_ONLY" -eq 1 ]]; then
  printf '\nダウンロード・整合性検査に成功しました（--verify-only）。\n'
  printf '保存場所: %s\n' "$WORK"
  exit 0
fi

# Prevent the local Mac sleeping while the app bundle is being assembled.
if command -v caffeinate >/dev/null 2>&1; then
  caffeinate -i -w "$$" >/dev/null 2>&1 &
fi

printf '\n[4/5] Universal結合とGUIアプリ生成・署名を行います…\n'
mkdir -p "$WORK/native/arm64" "$WORK/native/x86_64"
tar -xzf "$ARM" -C "$WORK/native/arm64"
tar -xzf "$INTEL" -C "$WORK/native/x86_64"
bash gui/build/merge-universal.sh \
  "$WORK/native/arm64" "$WORK/native/x86_64" "$WORK/universal"
bash gui/build/package-app.sh "$WORK/universal" "$WORK/dist"

printf '\n[5/5] ZIP再展開・署名・バージョン一致を再検証します…\n'
mkdir -p "$WORK/zip-check"
ditto -x -k "$WORK/dist/Rogue_for_macOS_Universal.zip" "$WORK/zip-check"
bash gui/build/verify-app.sh "$WORK/zip-check/Rogue.app"
bash gui/build/verify-version-pair.sh "$WORK/dist/Rogue.app" "$CUI"
bash gui/build/verify-version-pair.sh "$WORK/zip-check/Rogue.app" "$CUI"
cp "$CUI" "$WORK/dist/"
(
  cd "$WORK/dist"
  shasum -a 256 Rogue_for_macOS_Universal.zip "rogue-mac-${VERSION}.tar.gz" > SHA256SUMS
  shasum -a 256 -c SHA256SUMS
)

printf '\n===============================================\n'
printf 'Rogue for macOS %s の生成・検証が完了しました。\n' "$VERSION"
printf 'GUI: %s\n' "$WORK/dist/Rogue_for_macOS_Universal.zip"
printf 'CUI: %s\n' "$WORK/dist/rogue-mac-${VERSION}.tar.gz"
printf 'SHA256: %s\n' "$WORK/dist/SHA256SUMS"
printf 'アプリ: %s\n' "$WORK/dist/Rogue.app"
printf 'GitHub Releaseは作成・公開していません。\n'
printf 'Release下書きの準備は、別の Prepare_Rogue_for_macOS_Release.command を実行してください。\n'
printf '===============================================\n'
