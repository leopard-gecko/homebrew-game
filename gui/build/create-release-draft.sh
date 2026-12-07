#!/usr/bin/env bash
# Create/update an UNPUBLISHED GitHub Release draft after all GUI+CUI tests pass.
# Must only run on the repository's default branch. Never publish a release.
# Usage: bash gui/build/create-release-draft.sh RELEASE_READY_DIRECTORY
set -euo pipefail
release_dir="${1:?Usage: create-release-draft.sh RELEASE_READY_DIRECTORY}"
release_dir="$(cd "$release_dir" && pwd)"
for command in gh git python3 sha256sum; do
  command -v "$command" >/dev/null || { echo "Missing command: $command" >&2; exit 2; }
done
: "${GH_TOKEN:?GH_TOKEN must be set by GitHub Actions}"
: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required}"
: "${GITHUB_SHA:?GITHUB_SHA is required}"
: "${GITHUB_REF:?GITHUB_REF is required}"
: "${DEFAULT_BRANCH:?DEFAULT_BRANCH is required}"
[[ "$GITHUB_REF" == "refs/heads/$DEFAULT_BRANCH" ]] || {
  echo "Refusing to prepare a Release from a non-default branch: $GITHUB_REF" >&2
  exit 1
}
[[ "$GITHUB_SHA" =~ ^[0-9a-f]{40}$ ]] || { echo 'Invalid source commit SHA' >&2; exit 1; }

# Check both packaged files against locally generated SHA256SUMS before
# making any external change.  The manifest itself comes from the same checkout.
(cd "$release_dir" && sha256sum --check SHA256SUMS)

IFS=$'\t' read -r tag gui_name cui_name <<< "$(python3 - "$release_dir/release_metadata.json" "$GITHUB_REPOSITORY" "$GITHUB_SHA" <<'PY'
import json, re, sys
from pathlib import Path
meta=json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
if meta.get('repository')!=sys.argv[2] or meta.get('commit')!=sys.argv[3]:
    raise SystemExit('Release metadata does not match this repository/commit')
version=meta.get('version','')
if re.fullmatch(r'\d+\.\d+(?:\.\d+)?',version) is None or meta.get('tag')!='v'+version:
    raise SystemExit('Invalid Release tag/version')
gui=meta.get('gui',''); cui=meta.get('cui','')
if gui!='Rogue_for_macOS_Universal.zip' or cui!=f'rogue-mac-{version}.tar.gz':
    raise SystemExit('Unexpected release asset names')
print(meta['tag']+'\t'+gui+'\t'+cui)
PY
)"
[[ -n "$tag" && -s "$release_dir/$gui_name" && -s "$release_dir/$cui_name" ]] || {
  echo 'Release inputs are incomplete' >&2
  exit 1
}
[[ -s "$release_dir/rogue-mac.rb" && -s "$release_dir/RELEASE_NOTES.md" ]] || {
  echo 'Missing Formula or release notes' >&2
  exit 1
}

# A different commit must NEVER be allowed to claim or overwrite this tag.
# Prefer a peeled commit for an annotated tag, otherwise use lightweight ref.
refs="$(git ls-remote --tags origin "refs/tags/$tag" "refs/tags/$tag^{}")"
if [[ -n "$refs" ]]; then
  tag_commit="$(printf '%s\n' "$refs" | python3 -c '
import sys
lines=[line.strip().split("\t",1) for line in sys.stdin if line.strip()]
peeled=[sha for sha,ref in lines if ref.endswith("^{}")]
print((peeled or [lines[0][0]])[0])
')"
  [[ "$tag_commit" == "$GITHUB_SHA" ]] || {
    echo "Tag $tag already points to another commit ($tag_commit). Refusing to overwrite." >&2
    exit 1
  }
fi

# --draft never publishes. A published Release is immutable to this workflow.
# If this job is re-run, only a draft created from exactly the same commit
# can receive replacement assets. NEVER clobber already published assets.
current="$(mktemp)"
trap 'rm -f "$current"' EXIT
if gh release view "$tag" --repo "$GITHUB_REPOSITORY" \
    --json isDraft,targetCommitish,tagName > "$current" 2>/dev/null; then
  python3 - "$current" "$tag" "$GITHUB_SHA" <<'PY'
import json,sys
info=json.load(open(sys.argv[1],encoding='utf-8'))
if info.get('tagName')!=sys.argv[2]:
    raise SystemExit('Release tag differs from expected tag')
if not info.get('isDraft',False):
    raise SystemExit('Existing Release is already public; refusing to modify it')
if info.get('targetCommitish')!=sys.argv[3]:
    raise SystemExit('Existing Release draft targets another commit; refusing to overwrite')
PY
  echo "Uploading assets to the existing draft $tag (same source commit)..."
  gh release upload "$tag" \
    "$release_dir/$gui_name" "$release_dir/$cui_name" \
    "$release_dir/SHA256SUMS" "$release_dir/rogue-mac.rb" \
    --repo "$GITHUB_REPOSITORY" --clobber
else
  echo "Creating a new UNPUBLISHED GitHub Release draft: $tag"
  gh release create "$tag" \
    "$release_dir/$gui_name" "$release_dir/$cui_name" \
    "$release_dir/SHA256SUMS" "$release_dir/rogue-mac.rb" \
    --repo "$GITHUB_REPOSITORY" \
    --target "$GITHUB_SHA" \
    --title "Rogue for macOS ${tag#v}" \
    --notes-file "$release_dir/RELEASE_NOTES.md" \
    --draft
fi

# This is a guardrail against accidental publication, including CLI changes.
if [[ "$(gh release view "$tag" --repo "$GITHUB_REPOSITORY" --json isDraft --jq '.isDraft')" != true ]]; then
  echo "ERROR: $tag is not a draft. Check GitHub immediately." >&2
  exit 1
fi
printf 'Draft prepared (NOT published): https://github.com/%s/releases\n' "$GITHUB_REPOSITORY"
