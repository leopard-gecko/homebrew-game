#!/usr/bin/env bash
# Check the finished signed macOS GUI bundle and Homebrew-compatible CUI tar.gz
# identify themselves as the SAME Rogue for macOS version.
# Usage: bash gui/build/verify-version-pair.sh GUI_APP CUI_ARCHIVE
set -euo pipefail
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source_plist="$script_dir/../Info.plist"
app="${1:?GUI app path required}"
archive="${2:?CUI .tar.gz required}"
[[ -f "$app/Contents/Info.plist" && -s "$archive" ]] || {
  echo 'Missing GUI Info.plist or CUI archive.' >&2; exit 1;
}
version="$(python3 - "$source_plist" "$app/Contents/Info.plist" <<'PY_VERSION'
import plistlib,sys
from pathlib import Path
source=plistlib.loads(Path(sys.argv[1]).read_bytes())
app=plistlib.loads(Path(sys.argv[2]).read_bytes())
v=source['CFBundleShortVersionString']
if app.get('CFBundleShortVersionString') != v:
    raise SystemExit('GUI version does not match the authoritative source Info.plist')
if app.get('CFBundleName') != 'Rogue for macOS' or app.get('CFBundleDisplayName') != 'Rogue for macOS':
    raise SystemExit('GUI application name differs from Rogue for macOS')
print(v)
PY_VERSION
)"
[[ "$(basename "$archive")" == "rogue-mac-${version}.tar.gz" ]] || {
  echo "Incorrect CUI archive name: $(basename "$archive"), expected rogue-mac-${version}.tar.gz" >&2; exit 1;
}
stage="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/rogue-pair.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
tar -xzf "$archive" -C "$stage"
sh -n "$stage/rogue-mac"
actual="$(sh "$stage/rogue-mac" --version)"
[[ "$actual" == "rogue-mac $version" ]] || {
  echo "GUI/CUI version mismatch: GUI=$version CUI=$actual" >&2; exit 1;
}
echo "Verified matching GUI/CUI release versions: Rogue for macOS $version"
