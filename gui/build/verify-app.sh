#!/usr/bin/env bash
# Structure + both CPU slices of the GUI applet and all bundled games.
set -euo pipefail
command -v codesign >/dev/null || { echo 'codesign is required to verify app signatures.' >&2; exit 2; }
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
app="${1:?Rogue.app path is required}"
[[ -d "$app/Contents" ]] || { echo 'Not an app bundle.' >&2; exit 1; }
app="$(cd "$app" && pwd)"
plist="$app/Contents/Info.plist"
macos="$app/Contents/MacOS"
res="$app/Contents/Resources"
[[ -s "$plist" ]] || exit 1
plutil -lint "$plist"
[[ -x "$macos/applet" ]] || { echo 'Missing executable AppleScript applet.' >&2; exit 1; }
[[ -s "$res/Scripts/main.scpt" ]] || { echo 'Missing compiled AppleScript main.scpt.' >&2; exit 1; }
for f in image_dark.png image_light.png Assets.car; do
  [[ -s "$res/$f" ]] || { echo "Missing resource $f" >&2; exit 1; }
done
[[ -s "$res/BuildInfo/SHA256SUMS" && -s "$res/BuildInfo/SHA256SUMS.before-signing" && -s "$res/BuildInfo/source-commits.tsv" ]] || {
  echo 'Missing game source provenance/checksums.' >&2; exit 1;
}
python3 - "$plist" <<'PY2'
import plistlib, sys
with open(sys.argv[1], 'rb') as f: info = plistlib.load(f)
assert info.get('CFBundleExecutable') == 'applet', 'Unexpected applet name'
assert info.get('CFBundleIconName') == 'AppIcon', 'Unexpected catalog icon name'
assert info.get('NSAppleEventsUsageDescription'), 'Missing Terminal automation explanation'
assert info.get('OSAAppletStayOpen') is True, 'Applet must stay open'
assert 'LSRequiresCarbon' not in info, 'Obsolete Carbon property'
print('GUI bundle metadata:', info['CFBundleIdentifier'], info['CFBundleShortVersionString'])
PY2

verify_archs() {
  local path="$1" name="$2" slices
  [[ -x "$path" ]] || { echo "Missing executable $name" >&2; return 1; }
  slices="$(lipo -archs "$path")"
  case " $slices " in
    ' arm64 x86_64 '|' x86_64 arm64 ') ;;
    *) echo "$name is not Universal: $slices" >&2; return 1 ;;
  esac
  echo "Universal: $name ($slices)"
}
verify_archs "$macos/applet" applet
count=0
while IFS= read -r name; do
  [[ -z "$name" || "$name" == \#* ]] && continue
  verify_archs "$macos/bin/$name" "$name"
  codesign --verify --strict --verbose=2 "$macos/bin/$name" || {
    echo "Invalid signature on embedded game $name" >&2; exit 1;
  }
  count=$((count+1))
done < "$script_dir/binaries.txt"
[[ "$count" -eq 11 ]] || { echo "Expected 11 executables, found $count" >&2; exit 1; }
(cd "$macos/bin" && shasum -a 256 -c "$res/BuildInfo/SHA256SUMS")
# Bin is only for the declared games: no extra executable or surprising input.
actual_count="$(find "$macos/bin" -maxdepth 1 -type f | wc -l | tr -d ' ')"
[[ "$actual_count" -eq "$count" ]] || { echo 'Unexpected additional game binaries.' >&2; exit 1; }

# This must run after ALL app resources have been added and after ZIP
# roundtrip extraction.  A stale signature from osacompile is not acceptable.
echo 'Verifying complete Rogue.app code signature (deep and strict)...'
codesign --verify --deep --strict --verbose=2 "$app" || {
  echo 'Invalid Rogue.app code signature.  Do not distribute this ZIP.' >&2; exit 1;
}
echo 'Rogue.app passes structure, checksums, Universal slices and code-signature verification.' 
