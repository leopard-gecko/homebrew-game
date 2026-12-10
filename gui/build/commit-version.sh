#!/bin/bash
# Commit ONLY gui/Info.plist, and only when the file differs from HEAD
# exclusively in CFBundleShortVersionString. Other staged changes are retained.
# Usage: commit-version.sh --preflight | --commit
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
plist='gui/Info.plist'
mode="${1:-}"
[[ "$#" -eq 1 && ( "$mode" == '--preflight' || "$mode" == '--commit' ) ]] || {
  echo '使い方: commit-version.sh --preflight | --commit' >&2; exit 2;
}
if ! git -C "$root" rev-parse --show-toplevel >/dev/null 2>&1; then
  echo 'Git管理外のソースです。配布物は作成できますが、自動コミットは行いません。'
  exit 0
fi
actual="$(cd "$(git -C "$root" rev-parse --show-toplevel)" && pwd)"
[[ "$actual" == "$root" ]] || {
  echo 'GitリポジトリのルートがRogue for macOSと一致しません。' >&2; exit 1;
}
git -C "$root" symbolic-ref -q --short HEAD >/dev/null || {
  echo 'detached HEADのため自動コミットできません。ブランチを選択してください。' >&2; exit 1;
}
git -C "$root" cat-file -e "HEAD:$plist" || {
  echo 'gui/Info.plist がGitのHEADに登録されていません。' >&2; exit 1;
}
if ! git -C "$root" diff --cached --quiet -- "$plist"; then
  echo 'gui/Info.plistに既存のステージ済み変更があります。誤ったコミットを避けるため停止します。' >&2
  exit 1
fi
# Validate the *entire* file, not just the old/new version parsed by plistlib.
git -C "$root" show "HEAD:$plist" | python3 "$root/gui/build/version-plist.py" --verify-version-only-from-stdin
if [[ "$mode" == '--preflight' ]]; then
  exit 0
fi
if git -C "$root" diff --quiet HEAD -- "$plist"; then
  echo 'Info.plistのバージョンはGitに反映済みです（追加コミットなし）。'
  exit 0
fi
version="$(python3 "$root/gui/build/version-plist.py" --get)"
echo 'ビルドが成功したため、Info.plistの版数変更のみをコミットします。'
# --only explicitly ignores any other files staged by the user.
git -C "$root" commit --only -m "Set Rogue for macOS version $version" -- "$plist"
# Assert no unrelated file was included, even when local hooks were configured.
changed="$(git -C "$root" diff-tree --no-commit-id --name-only -r HEAD)"
[[ "$changed" == "$plist" ]] || {
  echo '自動コミットに想定外のファイルが含まれていないか確認してください。' >&2; exit 1;
}
git -C "$root" diff --quiet HEAD -- "$plist" || {
  echo 'コミット後にInfo.plistが再変更されています。' >&2; exit 1;
}
printf '版数をコミットしました: %s\n' "$(git -C "$root" rev-parse --short HEAD)"
echo 'GitHubへのpushはRelease準備時に確認してから行います。'
