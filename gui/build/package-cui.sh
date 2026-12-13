#!/usr/bin/env bash
# Build a standalone Homebrew-compatible CUI source archive from the same version
# as gui/Info.plist. No separate CUI version literal is maintained.
# Usage: bash gui/build/package-cui.sh OUTPUT_DIRECTORY
set -euo pipefail
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$script_dir/../.." && pwd)"
output="${1:?Output directory is required}"
for tool in python3 tar sh mktemp; do
  command -v "$tool" >/dev/null || { echo "Missing tool: $tool" >&2; exit 2; }
done
mkdir -p "$output"
output="$(cd "$output" && pwd)"
[[ -z "$(find "$output" -mindepth 1 -maxdepth 1 -print -quit)" ]] || {
  echo "Output directory must be empty: $output" >&2; exit 2;
}
stage="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/rogue-cui.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
for file in rogue-mac rogue-crt-tab.applescript README_rogue-mac.md README_rogue-mac_ja.md; do
  [[ -s "$root/$file" ]] || { echo "Missing CUI source: $file" >&2; exit 1; }
done

version="$(python3 - "$root/gui/Info.plist" "$root/rogue-mac" "$stage/rogue-mac" <<'PY_VERSION'
import plistlib, re, sys
from pathlib import Path
info=plistlib.loads(Path(sys.argv[1]).read_bytes())
version=info.get('CFBundleShortVersionString')
if not isinstance(version,str) or not re.fullmatch(r'(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*))?', version):
    raise SystemExit('Invalid gui/Info.plist CFBundleShortVersionString')
source=Path(sys.argv[2]).read_text(encoding='utf-8')
begin='# ROGUE_FOR_MACOS_VERSION_BEGIN'
end='# ROGUE_FOR_MACOS_VERSION_END'
pattern=r'(?ms)^'+re.escape(begin)+r'\n.*?^'+re.escape(end)+r'$'
replacement=f'{begin}\nVERSION={version}\n{end}'
result,n=re.subn(pattern,lambda match:replacement,source)
if n!=1:
    raise SystemExit('CUI source version marker must occur exactly once')
Path(sys.argv[3]).write_text(result,encoding='utf-8')
print(version)
PY_VERSION
)"
chmod 755 "$stage/rogue-mac"
for file in rogue-crt-tab.applescript README_rogue-mac.md README_rogue-mac_ja.md; do
  cp "$root/$file" "$stage/$file"
done

sh -n "$stage/rogue-mac"
actual="$(sh "$stage/rogue-mac" --version)"
expected="rogue-mac $version"
[[ "$actual" == "$expected" ]] || { echo "CUI version mismatch: $actual != $expected" >&2; exit 1; }
sh "$stage/rogue-mac" --help | grep -Fq 'Rogue for macOS' || {
  echo 'CUI --help smoke test failed' >&2; exit 1;
}
archive="$output/rogue-mac-${version}.tar.gz"
# Keep the historical four-file layout expected by the Homebrew Formula.
# macOS bsdtar otherwise may emit hidden AppleDouble (._*) metadata which
# its own `tar -tzf` output omits, but cross-platform tar readers can see.
tar_options=()
if [[ "$(uname -s)" == Darwin ]]; then
  tar_options+=(--no-mac-metadata --no-xattrs)
fi
COPYFILE_DISABLE=1 tar "${tar_options[@]}" -czf "$archive" -C "$stage" \
  rogue-mac rogue-crt-tab.applescript README_rogue-mac.md README_rogue-mac_ja.md
# Validate the built archive as well as its source tree.
test "$(tar -tzf "$archive" | wc -l | tr -d ' ')" = 4
tar -tzf "$archive"
echo "CUI archive: $archive ($expected)"
