#!/bin/bash
# Safely push already-created local commits to GitHub before draft creation.
# Never commits additional files, changes tags, force-pushes, or publishes.
# Usage: sync-release-git.sh VERSION [--yes]
# --yes means unattended release; it NEVER authorizes a push.
set -euo pipefail
repo='leopard-gecko/homebrew-game'
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
version="${1:-}"
[[ "$#" -eq 1 || ( "$#" -eq 2 && "$2" == '--yes' ) ]] || {
  echo '使い方: sync-release-git.sh VERSION [--yes]' >&2; exit 2;
}
unattended=0
[[ "${2:-}" == '--yes' ]] && unattended=1
[[ "$version" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(\.(0|[1-9][0-9]*))?$ ]] || {
  echo '不正なバージョン指定です。' >&2; exit 2;
}
for cmd in git gh python3; do
  command -v "$cmd" >/dev/null || { echo "必要なコマンドがありません: $cmd" >&2; exit 2; }
done
[[ "$(python3 "$root/gui/build/version-plist.py" --get)" == "$version" ]] || {
  echo '指定版数とInfo.plistの版数が一致しません。' >&2; exit 1;
}
# Exported source ZIPs are not Git checkouts. Keep the existing manual
# GitHub verification usable, but do not try to create Git state here.
if ! git -C "$root" rev-parse --show-toplevel >/dev/null 2>&1; then
  echo 'Git作業コピーがないため、自動pushを省略します。GitHubのRelease用主要ソース照合に進みます。'
  exit 0
fi
actual="$(cd "$(git -C "$root" rev-parse --show-toplevel)" && pwd)"
[[ "$actual" == "$root" ]] || {
  echo 'Gitリポジトリのルートがソースフォルダと一致しません。' >&2; exit 1;
}
url="$(git -C "$root" remote get-url origin)" || {
  echo 'Git remote origin が設定されていません。' >&2; exit 1;
}
case "$url" in
  https://github.com/leopard-gecko/homebrew-game|\
  https://github.com/leopard-gecko/homebrew-game.git|\
  git@github.com:leopard-gecko/homebrew-game|\
  git@github.com:leopard-gecko/homebrew-game.git|\
  ssh://git@github.com/leopard-gecko/homebrew-game|\
  ssh://git@github.com/leopard-gecko/homebrew-game.git) : ;;
  *) printf 'Git origin は想定するリポジトリではありません: %s\n' "$url" >&2; exit 1 ;;
esac
branch="$(gh api "repos/$repo" --jq '.default_branch')"
[[ "$branch" =~ ^[A-Za-z0-9._/-]+$ ]] || {
  echo 'GitHub標準ブランチを確認できません。' >&2; exit 1;
}
local_branch="$(git -C "$root" symbolic-ref -q --short HEAD)" || {
  echo 'detached HEADでは自動pushできません。' >&2; exit 1;
}
[[ "$local_branch" == "$branch" ]] || {
  printf '現在のブランチは %s、GitHub標準ブランチは %s です。自動pushしません。\n' "$local_branch" "$branch" >&2
  exit 1
}
# Refuse both modified tracked files and untracked new source/scripts. This
# matters after installing a changes-only ZIP: new helper scripts must also
# be added to the Git repository, not merely exist in the working directory.
status="$(git -C "$root" status --porcelain --untracked-files=all)"
if [[ -n "$status" ]]; then
  echo '未コミットまたはGit未登録のファイルがあります。必要な変更を先にコミットしてください。' >&2
  printf '%s\n' "$status" >&2
  echo '不要な作業ファイルはリポジトリの外へ移動するか .gitignore を検討してください。' >&2
  exit 1
fi
# Avoid sending irrelevant pending commits if the intended tag cannot be made.
tag="v$version"
if [[ -n "$(git -C "$root" ls-remote --tags origin "refs/tags/$tag")" ]]; then
  printf '既存のタグ %s が存在します。pushしません。\n' "$tag" >&2
  exit 1
fi
release_tags="$(gh api "repos/$repo/releases?per_page=100" --paginate --jq '.[].tag_name')"
if printf '%s\n' "$release_tags" | grep -Fqx -- "$tag"; then
  printf '既存Release %s が存在します。pushしません。\n' "$tag" >&2
  exit 1
fi
printf 'GitHub標準ブランチを同期します: %s\n' "$branch"
# Explicitly update only the matching remote-tracking branch, never merge.
git -C "$root" fetch --no-tags origin "refs/heads/$branch:refs/remotes/origin/$branch"
read -r behind ahead < <(git -C "$root" rev-list --left-right --count "refs/remotes/origin/$branch...HEAD")
[[ "$behind" =~ ^[0-9]+$ && "$ahead" =~ ^[0-9]+$ ]] || {
  echo 'Gitの送信待ち状態を判定できません。' >&2; exit 1;
}
if [[ "$behind" -ne 0 ]]; then
  printf 'GitHub側に新しいコミットが%d件あります。自動マージや強制pushはしません。\n' "$behind" >&2
  echo '手動でpull/rebaseなどを行い、内容を確認してから再実行してください。' >&2
  exit 1
fi
if [[ "$ahead" -eq 0 ]]; then
  echo 'GitHub標準ブランチに未送信コミットはありません。push不要です。'
  exit 0
fi
printf '\nGitHubに送信されるコミット: %d件\n' "$ahead"
git -C "$root" --no-pager log --format='%h %s' "refs/remotes/origin/$branch..HEAD"
printf '\n送信コミット全体の変更ファイル:\n'
git -C "$root" --no-pager diff --stat "refs/remotes/origin/$branch..HEAD"
if [[ "$unattended" -eq 1 ]]; then
  echo '--yes の無人実行では自動pushしません。先に手動でpushしてから実行してください。' >&2
  exit 2
fi
[[ -t 0 ]] || {
  echo 'GitHubにpushするための対話確認ができません。先に手動でpushしてください。' >&2
  exit 2
}
printf '\n上記の全コミットをpushする場合、PUSH %s と入力してください: ' "$branch"
IFS= read -r response || true
[[ "$response" == "PUSH $branch" ]] || {
  echo '確認入力が一致しません。GitHubへのpushを中止しました。' >&2
  exit 2
}
# Never use --force, push tags, or alter the destination branch other than
# by a regular fast-forward update. A new remote commit causes a safe failure.
git -C "$root" push origin "HEAD:refs/heads/$branch"
remote_sha="$(git -C "$root" ls-remote --heads origin "refs/heads/$branch" | awk '{print $1}')"
local_sha="$(git -C "$root" rev-parse HEAD)"
[[ "$remote_sha" == "$local_sha" ]] || {
  echo 'push後のGitHubコミットが想定と異なります。Release準備を停止します。' >&2; exit 1;
}
printf 'GitHubへのpush完了: %s (%s)\n' "$branch" "$remote_sha"
