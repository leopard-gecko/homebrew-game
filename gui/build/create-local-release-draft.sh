#!/bin/bash
# Create ONE unpublished GitHub Release draft from verified local deliverables.
# Does not use Actions, publish a Release, overwrite a tag, or commit a Formula.
# Usage: bash gui/build/create-local-release-draft.sh RELEASE_READY [--yes]
set -euo pipefail
umask 077

repo='leopard-gecko/homebrew-game'
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ready="${1:?Release-ready directory required}"
[[ -d "$ready" ]] || { echo "準備フォルダがありません: $ready" >&2; exit 2; }
ready="$(cd "$ready" && pwd)"
confirm=1
if [[ "${2:-}" == '--yes' && "$#" -eq 2 ]]; then
  confirm=0
elif [[ "$#" -ne 1 ]]; then
  echo '使い方: create-local-release-draft.sh RELEASE_READY [--yes]' >&2
  exit 2
fi
for cmd in gh python3 shasum; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "必要なコマンドがありません: $cmd" >&2; exit 2; }
done
[[ -s "$ready/rogue-mac.rb" && -s "$ready/RELEASE_NOTES.md" ]] || {
  echo 'Release準備ファイルが不足しています。' >&2; exit 2;
}
(cd "$ready" && shasum -a 256 -c SHA256SUMS)

version="$(python3 - "$ready/release_metadata.json" "$repo" <<'PY'
import json,re,sys
from pathlib import Path
meta=json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
v=meta.get('version')
if (meta.get('repository')!=sys.argv[2] or
    not isinstance(v,str) or not re.fullmatch(r'[0-9]+\.[0-9]+(?:\.[0-9]+)?',v) or
    meta.get('tag')!='v'+v or
    meta.get('gui')!='Rogue_for_macOS_Universal.zip' or
    meta.get('cui')!=f'rogue-mac-{v}.tar.gz' or
    meta.get('commit') not in ('',None)):
    raise SystemExit('Invalid or already-stamped local Release metadata')
print(v)
PY
)"
tag="v$version"
[[ -s "$ready/Rogue_for_macOS_Universal.zip" && -s "$ready/rogue-mac-$version.tar.gz" ]] || {
  echo 'GUIまたはCUIのファイルがありません。' >&2; exit 1;
}
if ! gh auth status -h github.com >/dev/null 2>&1; then
  echo 'GitHub CLIへログインしてください: gh auth login' >&2
  exit 2
fi

printf 'GitHubの主要4ファイル（版数・固定ソース・GUI/CUI）を照合しています…\n'
branch="$(gh api "repos/$repo" --jq '.default_branch')"
[[ "$branch" =~ ^[A-Za-z0-9._/-]+$ ]] || { echo 'GitHub標準ブランチが不正です。' >&2; exit 1; }
sha="$(gh api "repos/$repo/branches/$branch" --jq '.commit.sha')"
[[ "$sha" =~ ^[a-f0-9]{40}$ ]] || { echo 'GitHubコミットSHAを取得できません。' >&2; exit 1; }
# No local .git checkout is necessary. Match only four release-defining
# files against the selected GitHub commit tree (one API request).
tree="$ready/github-default-branch-tree.json"
gh api "repos/$repo/git/trees/$sha?recursive=1" > "$tree"
python3 "$root/gui/build/verify-local-remote-source.py" "$tree"

# Refuse any existing Release (including draft) or exact tag. Never clobber.
release_tags="$(gh api "repos/$repo/releases?per_page=100" --paginate --jq '.[].tag_name')"
if printf '%s\n' "$release_tags" | grep -Fqx -- "$tag"; then
  echo "このバージョンのReleaseが既に存在します: $tag" >&2
  echo '公開済み・下書きを問わず、既存Releaseは変更しません。' >&2
  exit 1
fi
refs="$(gh api "repos/$repo/git/matching-refs/tags/$tag" --jq '.[].ref')"
if printf '%s\n' "$refs" | grep -Fqx -- "refs/tags/$tag"; then
  printf 'このタグは既に存在します: %s。上書きしません。\n' "$tag" >&2
  echo '既存タグは自動で削除・変更しません。' >&2
  echo '新しいバージョンでビルドし直すか、未使用のタグであることを確認したうえで手動で削除してください。' >&2
  exit 1
fi

printf '\n対象: %s のコミット %s\n' "$repo" "$sha"
printf '新規の非公開Release下書き: %s\n' "$tag"
printf 'GUI: %s\n' "$ready/Rogue_for_macOS_Universal.zip"
printf 'CUI: %s\n' "$ready/rogue-mac-$version.tar.gz"
if [[ "$confirm" -eq 1 ]]; then
  [[ -t 0 ]] || {
    echo 'GitHubに書き込むには対話確認が必要です。無人実行は --yes を明示してください。' >&2
    exit 2
  }
  printf '下書きを作成する場合、タグ名 %s を入力してください: ' "$tag"
  IFS= read -r response || true
  [[ "$response" == "$tag" ]] || { echo 'ユーザー操作により作成を中止しました。' >&2; exit 2; }
fi

# Check again: a moving default branch cannot silently change the release tag.
now="$(gh api "repos/$repo/branches/$branch" --jq '.commit.sha')"
[[ "$now" == "$sha" ]] || { echo '確認中にGitHubのコミットが変わりました。再実行してください。' >&2; exit 1; }

# Record the commit once the four essential files have matched.
python3 - "$ready/release_metadata.json" "$ready/RELEASE_NOTES.md" "$sha" <<'PY'
import json,sys
from pathlib import Path
path=Path(sys.argv[1]); notes=Path(sys.argv[2]); sha=sys.argv[3]
data=json.loads(path.read_text(encoding='utf-8'))
data['commit']=sha
path.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
body=notes.read_text(encoding='utf-8')
body += f'\nGitHub commit (4 essential source files checked): `{sha}`.\n'
notes.write_text(body,encoding='utf-8')
PY

# The only remote write in this script. --draft is mandatory, never --latest
# or a publish/edit API. A collision will fail rather than update an asset.
gh release create "$tag" \
  "$ready/Rogue_for_macOS_Universal.zip" \
  "$ready/rogue-mac-$version.tar.gz" \
  "$ready/SHA256SUMS" \
  "$ready/rogue-mac.rb" \
  --repo "$repo" --target "$sha" \
  --title "Rogue for macOS $version" \
  --notes-file "$ready/RELEASE_NOTES.md" --draft

# Verify the unpublished status. Never modify a published release.
gh release view "$tag" --repo "$repo" --json tagName,isDraft,targetCommitish > "$ready/created-release.json"
python3 - "$ready/created-release.json" "$tag" "$sha" <<'PY'
import json,sys
from pathlib import Path
item=json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
if item.get('tagName')!=sys.argv[2] or item.get('isDraft') is not True or item.get('targetCommitish')!=sys.argv[3]:
    raise SystemExit('WARNING: GitHub Release metadata differs from the expected unpublished draft. Verify GitHub immediately.')
print('GitHub Releaseの非公開下書きを検証しました。自動公開はしていません。')
PY
printf '下書き: https://github.com/%s/releases\n' "$repo"
