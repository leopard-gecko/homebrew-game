#!/bin/bash
# Commit only the explicitly approved, auto-refreshed source+LICENSE files.
# Takes the JSON changes report generated during this exact Stage 3 build.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
report="${1:-}"
[[ "$#" -eq 1 && -n "$report" ]] || {
  echo '使い方: commit-refreshed-sources.sh CHANGES_JSON' >&2; exit 2;
}
[[ -f "$report" ]] || exit 0  # Keeping existing pins / offline mode.
[[ "$(cd "$(dirname "$report")" && pwd)" != "$root" ]] || {
  echo '変更レポートは作業用出力フォルダに置いてください。' >&2; exit 1;
}
# Print only whitelisted, existing relative filenames. Never execute content
# of the report or accept paths outside the expected licensing set.
# Command substitution propagates Python validation failures; a process
# substitution would silently treat a rejected report as an empty list.
validated_paths="$(python3 - "$report" <<'PY'
import json, sys
from pathlib import Path
report=json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
allowed={
 'gui/build/sources.json',
 'gui/docs/LICENSE/README.md',
 'gui/docs/LICENSE/rogue5.4.5/LICENSE.TXT',
 'gui/docs/LICENSE/rogue-clone-iii/LICENSE.txt',
 'gui/docs/LICENSE/rogue-dos-tribute/LICENSE.TXT',
 'gui/docs/LICENSE/rogue5.2/LICENSE.TXT',
 'gui/docs/LICENSE/rogue3.6/LICENSE.txt',
 'gui/docs/LICENSE/rogue3.4/LICENSE',
 'gui/docs/LICENSE/rogue-clone-ii/LICENSE.txt',
 'gui/docs/LICENSE/ローグ・クローン２ 日本語版１.３/LICENSE.txt',
 'gui/docs/LICENSE/rogue-hybrid-edition/LICENSE.TXT',
}
paths=report.get('paths', [])
if not isinstance(paths, list) or len(paths)!=len(set(paths)) or not all(isinstance(p,str) and p in allowed for p in paths):
 raise SystemExit('変更レポートに想定外のファイルが含まれています')
print('\n'.join(paths))
PY
)"
paths=()
while IFS= read -r filepath; do
  [[ -n "$filepath" ]] || continue
  paths+=("$filepath")
done <<< "$validated_paths"
if [[ ${#paths[@]} -eq 0 ]]; then
  echo '固定ソースの変更はありません。'
  exit 0
fi
if ! git -C "$root" rev-parse --show-toplevel >/dev/null 2>&1; then
  echo 'Git作業コピーがないため、固定ソース・LICENSEの自動コミットを省略します。'
  exit 0
fi
actual="$(cd "$(git -C "$root" rev-parse --show-toplevel)" && pwd)"
[[ "$actual" == "$root" ]] || {
  echo 'GitルートがRogue for macOSのソースディレクトリと一致しません。' >&2; exit 1;
}
git -C "$root" symbolic-ref -q --short HEAD >/dev/null || {
  echo 'detached HEADでは自動コミットできません。' >&2; exit 1;
}
for path in "${paths[@]}"; do
  git -C "$root" ls-files --error-unmatch -- "$path" >/dev/null || {
    printf 'Git未登録の更新ファイル: %s\n' "$path" >&2; exit 1;
  }
done
if ! git -C "$root" diff --cached --quiet -- "${paths[@]}"; then
  echo '固定ソース関連のファイルに既存のステージ済み変更があります。コミットしません。' >&2
  exit 1
fi
# --only preserves any unrelated staged/unstaged changes in the user's repo.
if git -C "$root" diff --quiet HEAD -- "${paths[@]}"; then
  echo '固定ソース・LICENSEはコミット済みです。'
  exit 0
fi
printf 'ビルド成功: 更新した固定ソース・LICENSEのファイルだけを自動コミットします（%d件）。\n' "${#paths[@]}"
git -C "$root" commit --only -m 'Update pinned Rogue game releases and license documents' -- "${paths[@]}"
# Hooks may alter files; abort if an unexpected file entered the commit.
while IFS= read -r -d '' path; do
  match=0
  for expected in "${paths[@]}"; do
    [[ "$path" != "$expected" ]] || match=1
  done
  [[ "$match" == 1 ]] || {
    printf '想定外のファイルがコミットに含まれました: %s\n' "$path" >&2; exit 1;
  }
done < <(git -C "$root" diff-tree --no-commit-id --name-only -r -z HEAD)
git -C "$root" diff --quiet HEAD -- "${paths[@]}" || {
  echo 'コミット後、固定ソース関連のファイルが再変更されています。' >&2; exit 1;
}
printf '固定ソース更新コミット: %s\n' "$(git -C "$root" rev-parse --short HEAD)"
echo 'GitHubへのpushは、従来どおりRelease準備時に確認して行います。'
