#!/bin/bash
# Rogue for macOS Stage 4: prepare a GitHub Release draft using a completed
# local Stage 3 build, never GitHub Actions artifacts or a remote build.
# Offline --dry-run prepares files. Normal mode may create an UNPUBLISHED draft
# only after source and archive verification and an explicit user confirmation.
set -euo pipefail
umask 077
# Finder-launched .command files do not necessarily inherit the user's shell
# startup PATH. Make GitHub CLI from either Homebrew prefix discoverable.
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
git_sync_script="$root/gui/build/sync-release-git.sh"
base="$HOME/Downloads/Rogue_for_macOS_Builds"
selected=''
dry_run=0
yes=0
ready=''
release_verified=0

usage() {
  cat <<'HELP'
Rogue for macOS — 完全ローカルRelease準備（第4段階）

ダブルクリック:
  最新の第3段階ビルドを検証してRelease用ファイルを作り、確認後に
  非公開のGitHub Release下書きを新規作成します（自動公開なし）。

ターミナル:
  bash Prepare_Rogue_for_macOS_Release.command --dry-run
  bash Prepare_Rogue_for_macOS_Release.command
  bash Prepare_Rogue_for_macOS_Release.command --build '/path/to/Local_Stage3_...' --dry-run
  bash Prepare_Rogue_for_macOS_Release.command --yes

オプション:
  --build DIR   使用する第3段階の完成ビルドを明示（指定しない場合は最新）
  --dry-run     ローカルの検証と準備だけ（ネット接続・gh認証不要）
  --yes         対話確認なしで非公開下書きを作る（未送信コミットがある場合は停止）
  --help        この説明を表示

対象: stage2/dist/ 内のGUI ZIP、CUI tar.gz、SHA256SUMS
      Homebrew GUIソースとCUI/GUI FormulaをRelease準備時に自動生成
出力: 使用したLocal_Stage3_... フォルダ内の release-ready[_N]/
必要: macOS、Python 3、Xcode Command Line Tools、Ruby、
      下書き作成時だけ GitHub CLI（gh auth login）とGitHub書込権限。

注意: 通常の対話実行では、未送信コミットを表示して確認後にpushします。
      版数変更のコミットだけでなく、案内書等も事前に手動コミットしてください。
      版数、ゲームソース、GUI/CUI・Homebrew用必須ファイルが不一致なら停止します。
      公開・タグ上書き・既存Release更新・Formulaコミットは行いません。
HELP
}

finish() {
  # The EXIT trap performs cleanup before calling us; $? would then be 0
  # even if release creation failed. Honor the captured original exit code.
  local status="${1:-$?}"
  trap - EXIT
  printf '\n'
  if [[ "$status" -eq 0 ]]; then
    if [[ "$dry_run" -eq 1 ]]; then
      echo '検証・Release用ファイル生成に成功しました（GitHubへの書き込みなし）。'
    elif [[ "$release_verified" -eq 1 ]]; then
      echo 'GitHub Releaseの非公開下書きを作成し、検証しました。'
      echo '確認先: https://github.com/leopard-gecko/homebrew-game/releases'
    else
      echo 'Release準備処理は完了しましたが、下書きの作成確認は行われていません。'
    fi
  else
    printf '第4段階でエラーが発生しました（終了コード %s）。\n' "$status" >&2
    echo 'GitHub Releaseの非公開下書きが作成されていない可能性があります。' >&2
    echo '原因は直前のエラー表示とログを確認してください。' >&2
    echo '配布物と公開済みReleaseは変更していません。' >&2
    echo 'pushが成功している場合、送信済みコミットはGitHub上に残ります。' >&2
  fi
  [[ -z "$ready" ]] || printf 'Release準備フォルダ: %s\n' "$ready"
  [[ -z "${log:-}" ]] || printf '処理ログ: %s\n' "$log"
  if [[ -t 0 ]]; then
    printf 'Returnキーで終了します: '
    IFS= read -r _answer || true
  fi
  exit "$status"
}
trap finish EXIT

while [[ "$#" -gt 0 ]]; do
  case "$1" in
    --help|-h) trap - EXIT; usage; exit 0 ;;
    --dry-run) dry_run=1; shift ;;
    --yes) yes=1; shift ;;
    --build)
      [[ "$#" -ge 2 && -n "$2" && -z "$selected" ]] || {
        echo '--build には第3段階のフォルダを1つだけ指定してください。' >&2; exit 2;
      }
      selected="$2"; shift 2 ;;
    *) echo "不明な引数: $1" >&2; usage >&2; exit 2 ;;
  esac
done
if [[ "$dry_run" -eq 1 && "$yes" -eq 1 ]]; then
  echo '--dry-run と --yes は同時に使用できません。' >&2
  exit 2
fi
[[ "$(uname -s)" == Darwin ]] || { echo '第4段階はmacOSで実行してください。' >&2; exit 2; }
for command in python3 shasum ditto codesign ruby; do
  command -v "$command" >/dev/null 2>&1 || { echo "必要なコマンドがありません: $command" >&2; exit 2; }
done
# A local --dry-run does not need gh or access to GitHub. For normal
# execution, report missing CLI/authentication BEFORE lengthy local checks.
if [[ "$dry_run" -eq 0 ]]; then
  command -v git >/dev/null 2>&1 || { echo "Gitコマンドが見つかりません。" >&2; exit 2; }
  command -v gh >/dev/null 2>&1 || {
    echo 'GitHub CLI (gh) が見つかりません。Homebrewから brew install gh を実行してください。' >&2
    exit 2
  }
  gh auth status -h github.com >/dev/null 2>&1 || {
    echo 'GitHub CLIへの認証がありません。ターミナルで gh auth login を実行してください。' >&2
    exit 2
  }
fi
for file in \
  "$root/gui/build/verify-local-stage3-release.py" \
  "$root/gui/build/verify-local-remote-source.py" \
  "$root/gui/build/prepare-release.py" \
  "$root/gui/build/package-homebrew-gui.py" \
  "$root/gui/build/update-formulas-after-publish.py" \
  "$root/gui/build/create-local-release-draft.sh" \
  "$git_sync_script" \
  "$root/gui/build/version-plist.py" \
  "$root/rogue-gui.rb" \
  "$root/gui/build/verify-app.sh" \
  "$root/gui/build/verify-version-pair.sh" \
  "$root/gui/build/verify-package-docs.py"; do
  [[ -s "$file" ]] || { echo "第4段階に必要なファイルがありません: $file" >&2; exit 2; }
done

if [[ -z "$selected" ]]; then
  # Select the LATEST Stage 3 directory even if its last run failed.
  # Never silently fall back to an older build that may be stale.
  [[ -d "$base" ]] || { echo '第3段階のビルド結果がありません。' >&2; exit 1; }
  while IFS= read -r candidate; do
    [[ -d "$candidate" ]] || continue
    selected="$candidate"
    break
  done < <(find "$base" -mindepth 1 -maxdepth 1 -type d -name 'Local_Stage3_*' -print | LC_ALL=C sort -r)
  [[ -n "$selected" ]] || { echo '第3段階の成果物が見つかりません。' >&2; exit 1; }
fi
[[ -d "$selected" ]] || { echo "ビルドフォルダがありません: $selected" >&2; exit 1; }
selected="$(cd "$selected" && pwd)"
printf '=== Rogue for macOS / ローカルRelease準備・第4段階 ===\n'
printf '第3段階ビルド: %s\n' "$selected"

# First gate: confirm Stage 3 completed and the final archives have expected
# structure, version and checksums before creating Release outputs.
python3 "$root/gui/build/verify-local-stage3-release.py" "$selected"

# Never overwrite an earlier preparation run.
ready="$selected/release-ready"
n=2
while [[ -e "$ready" || -L "$ready" ]]; do
  ready="$selected/release-ready_$n"
  n=$((n + 1))
done
# prepare-release.py must create its output directory itself, and requires it to
# be empty. Keep the preparation log beside (not inside) release-ready/.
log="$selected/release_stage4_$(date +%Y%m%d_%H%M%S).log"
exec > >(tee -a "$log") 2>&1

scratch="$(mktemp -d "${TMPDIR:-/tmp}/rogue-local-release.XXXXXXXX")"
cleanup() { rm -rf "$scratch"; }
trap 'rc=$?; cleanup; finish "$rc"' EXIT

# Stage 2 already verified both Stage 1 CPU archives and pinned sources.
# Release preparation checks the finished deliverables, not those inputs again.
printf '\n[1/3] ZIP再展開後のアプリ署名とGUI/CUI版数を検証\n'
mkdir -p "$scratch/zip"
zip_path="$selected/stage2/dist/Rogue_for_macOS_Universal.zip"
ditto -x -k "$zip_path" "$scratch/zip"
bash "$root/gui/build/verify-app.sh" "$scratch/zip/Rogue.app"
version="$(python3 - "$root/gui/Info.plist" <<'PY'
import plistlib,sys
from pathlib import Path
print(plistlib.loads(Path(sys.argv[1]).read_bytes())['CFBundleShortVersionString'])
PY
)"
cui_path="$selected/stage2/dist/rogue-mac-$version.tar.gz"
bash "$root/gui/build/verify-version-pair.sh" "$scratch/zip/Rogue.app" "$cui_path"

printf '\n[2/3] Release用ファイル、Formula案、SHA256を生成\n'
GITHUB_REPOSITORY='leopard-gecko/homebrew-game' GITHUB_SHA='' \
  python3 "$root/gui/build/prepare-release.py" "$zip_path" "$cui_path" "$ready"
(
  cd "$ready"
  shasum -a 256 -c SHA256SUMS
)
ruby -c "$ready/rogue-mac.rb"
ruby -c "$ready/rogue-gui.rb"
python3 "$root/gui/build/package-homebrew-gui.py" --verify \
  "$ready/Rogue_for_macOS_Universal.zip" "$ready/rogue-gui-$version-src.tar.gz" "$version"
# A locally prepared draft has not yet been tied to any GitHub source commit.
# Do not claim it has until the remote verification in the next step succeeds.
python3 - "$ready/RELEASE_NOTES.md" <<'PY'
from pathlib import Path
import sys
p=Path(sys.argv[1])
s=p.read_text(encoding='utf-8')
a='GUI版とCUI版を同じソースコミットから作成した配布物です。'
b='GUI版とCUI版をMac上でローカルビルドした配布物です。登録前にGitHubのRelease必須ソースを照合します。'
c='GUI and CUI launchers built from the same project commit.'
d='GUI and CUI launchers built locally on macOS. Release-defining source files are checked before draft creation.'
if s.count(a)!=1 or s.count(c)!=1:
    raise SystemExit('Release notes template has changed; check the notes before continuing')
p.write_text(s.replace(a,b).replace(c,d),encoding='utf-8')
PY

if [[ "$dry_run" -eq 1 ]]; then
  echo 'GitHubへの接続・アップロードは行いません（--dry-run）。'
  printf '準備ファイル: %s\n' "$ready"
  exit 0
fi

printf '\n[3/3] GitHubとの同期・Release必須ソース照合・非公開Release下書き\n'
if [[ "$yes" -eq 1 ]]; then
  bash "$git_sync_script" "$version" --yes
else
  bash "$git_sync_script" "$version"
fi
if [[ "$yes" -eq 1 ]]; then
  bash "$root/gui/build/create-local-release-draft.sh" "$ready" --yes
else
  bash "$root/gui/build/create-local-release-draft.sh" "$ready"
fi
release_verified=1

printf '\n==============================================\n'
printf 'Rogue for macOS %s — 非公開Release下書きの処理完了\n' "$version"
printf 'Release用ファイル: %s\n' "$ready"
printf '公開後に自動更新するFormula候補: %s/rogue-mac.rb, rogue-gui.rb\n' "$ready"
echo 'GitHub ActionsがRelease公開後にFormulaを検証・更新します（contents: write権限が必要）。' 
echo '配布物はMacでローカル作成しています。GitHubのWeb画面で公開後、Formula更新のみGitHub Actionsが処理します。'
echo '=============================================='
