#!/bin/bash
# Rogue for macOS: create an unpublished GitHub Release draft from an already
# validated local one-click build. Never re-builds the app, publishes a release,
# or updates the Homebrew tap.
# Double-click to use the latest complete local build.
# Usage: bash Prepare_Rogue_for_macOS_Release.command [RUN_ID] [--dry-run]
set -euo pipefail

REPO='leopard-gecko/homebrew-game'
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BASE="${ROGUE_MACOS_BUILDS_DIR:-$HOME/Downloads/Rogue_for_macOS_Builds}"
RUN_ID=''
DRY_RUN=0
WORK=''

help_text() {
  cat <<'HELP'
Rogue for macOS — GitHub Release下書きの作成（ローカルMac方式）

ダブルクリック: 完成済みの最新Runフォルダを再検証し、Releaseの下書きを作成
ターミナル:
  bash Prepare_Rogue_for_macOS_Release.command [RUN_ID] [--dry-run]
  RUN_ID      対象のGitHub Actions実行番号（省略時は最新の完成済みローカルビルド）
  --dry-run   GitHubには書き込まず、Formula・チェックサム・ノートだけを生成
  --help      この説明を表示

必要: 第2段階のBuild_Rogue_for_macOS.commandで作成・検証済みの完成品、
      macOS、GitHub CLI (gh auth login済み)、git、Python 3、Xcode開発ツール、Ruby。
生成物: ~/Downloads/Rogue_for_macOS_Builds/Run_実行番号/release-ready/
重要: リリースは非公開の下書きのみ。公開とFormulaの反映は必ず手動です。
HELP
}

finish() {
  local code="${1:-$?}"
  trap - EXIT
  printf '\n'
  if [[ "$code" -eq 0 ]]; then
    printf 'Release準備処理を終了しました。\n'
  else
    printf 'エラー: Release準備を中断しました（終了コード %s）。\n' "$code" >&2
    [[ -z "$WORK" ]] || printf '作業フォルダ: %s\n' "$WORK" >&2
  fi
  if [[ -t 0 ]]; then
    printf '\nReturnキーで終了します: '
    read -r _answer || true
  fi
  exit "$code"
}
trap finish EXIT

for arg in "$@"; do
  case "$arg" in
    --help|-h) trap - EXIT; help_text; exit 0 ;;
    --dry-run) DRY_RUN=1 ;;
    *)
      if [[ -z "$RUN_ID" && "$arg" =~ ^[1-9][0-9]*$ ]]; then
        RUN_ID="$arg"
      else
        printf '不明な引数: %s\n' "$arg" >&2
        help_text >&2
        exit 2
      fi
      ;;
  esac
done

printf '=== Rogue for macOS / Release下書きの準備 ===\n'
[[ "$(uname -s)" == Darwin ]] || {
  echo 'このコマンドはGUIが完成したMacで実行してください。' >&2; exit 2
}
for tool in gh git python3 ruby shasum ditto codesign plutil lipo; do
  command -v "$tool" >/dev/null 2>&1 || {
    printf '必要なコマンドが見つかりません: %s\n' "$tool" >&2
    exit 2
  }
done
[[ -s "$SCRIPT_DIR/gui/build/verify-local-release.py" && -s "$SCRIPT_DIR/gui/build/create-release-draft.sh" ]] || {
  echo '配布ZIPのファイル構成が不完全です。gui/build内のRelease検証・作成スクリプトが必要です。' >&2
  exit 2
}
gh auth status -h github.com >/dev/null 2>&1 || {
  echo 'GitHub CLIにログインしてください: gh auth login' >&2; exit 2
}
[[ -d "$BASE" ]] || {
  printf 'ビルド結果がありません: %s\n' "$BASE" >&2; exit 1
}

WORK="$(python3 - "$BASE" "$RUN_ID" <<'PY_SELECT'
from pathlib import Path
import re,sys
base=Path(sys.argv[1]).expanduser().resolve()
run_id=sys.argv[2]
candidates=[]
for work in base.iterdir():
    if not work.is_dir():
        continue
    match=re.fullmatch(r'Run_([1-9][0-9]*)(?:_([2-9][0-9]*))?',work.name)
    if match is None or (run_id and match.group(1)!=run_id):
        continue
    dist=work/'dist'
    gui=dist/'Rogue_for_macOS_Universal.zip'
    if gui.is_file() and gui.stat().st_size and (dist/'Rogue.app').is_dir() and (dist/'SHA256SUMS').is_file():
        candidates.append((gui.stat().st_mtime,work))
if not candidates:
    raise SystemExit('完成済みのローカルビルドが見つかりません。先にBuild_Rogue_for_macOS.commandを実行してください。')
print(max(candidates,key=lambda p:p[0])[1])
PY_SELECT
)"
printf '完成済みビルド: %s\n' "$WORK"
exec > >(tee -a "$WORK/release.log") 2>&1

DEFAULT_BRANCH="$(gh api "repos/$REPO" --jq '.default_branch')"
[[ -n "$DEFAULT_BRANCH" && "$DEFAULT_BRANCH" != null ]] || {
  echo 'GitHubの標準ブランチを確認できません。' >&2; exit 1
}
RUN_ID="$(python3 - "$WORK" <<'PY_ID'
import re,sys
from pathlib import Path
match=re.fullmatch(r'Run_([1-9][0-9]*)(?:_[2-9][0-9]*)?',Path(sys.argv[1]).name)
if not match: raise SystemExit('Unexpected build folder name')
print(match.group(1))
PY_ID
)"

printf '\n[1/4] GitHubの成功済み実行回とローカル成果物を照合します…\n'
gh api "repos/$REPO/actions/runs/$RUN_ID" > "$WORK/release-run-live.json"
result="$(python3 "$SCRIPT_DIR/gui/build/verify-local-release.py" \
  "$WORK" "$WORK/release-run-live.json" "$REPO" "$DEFAULT_BRANCH")"
IFS=$'\t' read -r VERSION SOURCE_SHA VERIFIED_RUN_ID <<< "$result"
[[ "$VERIFIED_RUN_ID" == "$RUN_ID" && -n "$VERSION" && "$SOURCE_SHA" =~ ^[0-9a-f]{40}$ ]] || {
  echo '実行番号、バージョン、ソースコミットの照合に失敗しました。' >&2; exit 1
}
printf '成功済み実行: #%s / Rogue for macOS %s\n' "$RUN_ID" "$VERSION"
printf '対象コミット: %s\n' "$SOURCE_SHA"
SOURCE="$WORK/source"
DIST="$WORK/dist"
CUI_NAME="rogue-mac-${VERSION}.tar.gz"

printf '\n[2/4] アプリの署名・ZIP・GUI/CUIの一致を検証します…\n'
bash "$SOURCE/gui/build/verify-app.sh" "$DIST/Rogue.app"
zipcheck="$(mktemp -d "$WORK/release-zip-check.XXXXXXXX")"
# Remove the temporary extraction on every exit; do not touch distribution files.
cleanup_zipcheck() { rm -rf "$zipcheck"; }
trap 'rc=$?; cleanup_zipcheck; finish "$rc"' EXIT
ditto -x -k "$DIST/Rogue_for_macOS_Universal.zip" "$zipcheck"
bash "$SOURCE/gui/build/verify-app.sh" "$zipcheck/Rogue.app"
bash "$SOURCE/gui/build/verify-version-pair.sh" "$zipcheck/Rogue.app" "$DIST/$CUI_NAME"

printf '\n[3/4] Release用チェックサム、Homebrew Formula、ノートを生成します…\n'
release_ready="$WORK/release-ready"
n=2
while [[ -e "$release_ready" ]]; do
  release_ready="$WORK/release-ready_$n"
  n=$((n+1))
done
GITHUB_REPOSITORY="$REPO" GITHUB_SHA="$SOURCE_SHA" \
  python3 "$SOURCE/gui/build/prepare-release.py" \
  "$DIST/Rogue_for_macOS_Universal.zip" "$DIST/$CUI_NAME" "$release_ready"
(cd "$release_ready" && shasum -a 256 -c SHA256SUMS)
ruby -c "$release_ready/rogue-mac.rb"

if [[ "$DRY_RUN" -eq 1 ]]; then
  printf '\n--dry-run: GitHubへの作成・更新は行いません。\n'
else
  printf '\n[4/4] GitHub Releaseの非公開下書きを作成します…\n'
  # The pinned script refuses to alter a public Release or a tag belonging
  # to another commit, and calls 'gh release create' with '--draft' only.
  # gh already has the user's credential; GH_TOKEN is set only for this command.
  (
    cd "$SOURCE"
    GITHUB_REPOSITORY="$REPO" GITHUB_SHA="$SOURCE_SHA" \
      GITHUB_REF="refs/heads/$DEFAULT_BRANCH" DEFAULT_BRANCH="$DEFAULT_BRANCH" \
      GH_TOKEN="${GH_TOKEN:-$(gh auth token -h github.com)}" \
      bash "$SCRIPT_DIR/gui/build/create-release-draft.sh" "$release_ready"
  )
fi

printf '\n===============================================\n'
printf 'Rogue for macOS %s — Release準備完了\n' "$VERSION"
printf '対象: GitHub Actions #%s (%s)\n' "$RUN_ID" "$SOURCE_SHA"
printf '準備フォルダ: %s\n' "$release_ready"
printf 'Formula更新候補: %s/rogue-mac.rb\n' "$release_ready"
if [[ "$DRY_RUN" -eq 0 ]]; then
  printf '下書きの確認: https://github.com/%s/releases\n' "$REPO"
  printf '下書きの内容を確認してから、GitHub上で手動公開してください。\n'
else
  printf 'ドライランのみ。GitHub Releaseは作成していません。\n'
fi
printf '公開後、rogue-mac.rb をリポジトリへ手動反映してください。\n'
printf '===============================================\n'
