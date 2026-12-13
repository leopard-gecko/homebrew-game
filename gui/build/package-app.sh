#!/usr/bin/env bash
# Stage 4: Compile AppleScriptObjC GUI and bundle 10 validated Universal games.
# Usage: bash gui/build/package-app.sh INPUT_BINARIES_DIRECTORY OUTPUT_DIRECTORY
set -euo pipefail
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
gui_dir="$(cd "$script_dir/.." && pwd)"
input="${1:?Input Universal binaries directory required}"
output="${2:?Output directory required}"

[[ "$(uname -s)" == Darwin ]] || { echo 'Packaging requires macOS.' >&2; exit 2; }
for command in osacompile lipo ditto plutil shasum python3 codesign; do
  command -v "$command" >/dev/null || { echo "Missing command: $command" >&2; exit 2; }
done
for src in Rogue_for_macOS.applescript Info.plist Assets.car image_light.png image_dark.png; do
  [[ -s "$gui_dir/$src" ]] || { echo "GUI asset missing or empty: $src" >&2; exit 1; }
done
bash "$script_dir/verify-universal-input.sh" "$input"
input="$(cd "$input" && pwd)"
mkdir -p "$output"
output="$(cd "$output" && pwd)"
[[ -z "$(find "$output" -mindepth 1 -maxdepth 1 -print -quit)" ]] || {
  echo "Output directory must be empty: $output" >&2; exit 2;
}

app="$output/Rogue.app"
echo 'Compiling AppleScript as a macOS applet...'
osacompile -o "$app" "$gui_dir/Rogue_for_macOS.applescript"
[[ -f "$app/Contents/Info.plist" ]] || { echo 'osacompile did not create Info.plist' >&2; exit 1; }
[[ -x "$app/Contents/MacOS/applet" ]] || { echo 'osacompile did not create the applet executable' >&2; exit 1; }

mkdir -p "$app/Contents/MacOS/bin" "$app/Contents/Resources/BuildInfo"
# Use cp, not mv: leave the input artifacts untouched for traceability.
while IFS= read -r name; do
  [[ -z "$name" || "$name" == \#* ]] && continue
  cp "$input/$name" "$app/Contents/MacOS/bin/$name"
  chmod 755 "$app/Contents/MacOS/bin/$name"
done < "$script_dir/binaries.txt"
cp "$gui_dir/image_dark.png" "$gui_dir/image_light.png" "$gui_dir/Assets.car" "$app/Contents/Resources/"
# Preserve both provenance and the hashes of the *input* Universal binaries.
# Mach-O signatures modify their bytes, so the installed binaries will get
# fresh checksums after signing.  Do not mix pre-sign and post-sign checksums.
cp "$input/source-commits.tsv" "$app/Contents/Resources/BuildInfo/"
cp "$input/SHA256SUMS" "$app/Contents/Resources/BuildInfo/SHA256SUMS.before-signing"

# Retain all applet-specific keys produced by osacompile. Overlay only
# the meaningful identity, icon and Apple Events settings from user Info.plist.
# Do not retain obsolete Carbon requirements, 10.6-only x86_64 minimum,
# irrelevant permission usage keys, or an invalid nonnumeric version string.
python3 - "$gui_dir/Info.plist" "$app/Contents/Info.plist" <<'PY2'
import plistlib, re, sys
from pathlib import Path
source = plistlib.loads(Path(sys.argv[1]).read_bytes())
path = Path(sys.argv[2])
generated = plistlib.loads(path.read_bytes())
for key in ('CFBundleIdentifier', 'CFBundleName', 'CFBundleDevelopmentRegion',
            'CFBundleAllowMixedLocalizations', 'NSAppleEventsUsageDescription'):
    if key in source:
        generated[key] = source[key]
generated['CFBundleDisplayName'] = source.get('CFBundleName', 'Rogue for macOS')
generated['CFBundleExecutable'] = 'applet'
generated['CFBundleIconName'] = 'AppIcon'
# `Assets.car` has an AppIcon asset but no AppIcon.icns; a stale IconFile
# key can point to a missing filename and override the compiled asset.
generated.pop('CFBundleIconFile', None)
generated.pop('LSRequiresCarbon', None)
generated.pop('LSMinimumSystemVersionByArchitecture', None)
# Apple Silicon macOS starts at 11; this is a stated MINIMUM, not a claim
# of testing on every OS from 11 onward.
generated['LSMinimumSystemVersion'] = '11.0'
# The only app version setting is CFBundleShortVersionString in gui/Info.plist.
# Reject missing/invalid values instead of silently using a fallback version.
version = source.get('CFBundleShortVersionString')
if not isinstance(version, str) or re.fullmatch(r'(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*))?', version) is None:
    raise SystemExit('Set gui/Info.plist CFBundleShortVersionString to a numeric version such as 0.66')
generated['CFBundleShortVersionString'] = version
# Keep the existing build-number convention: 0.66 -> 66, 0.67 -> 67.
# Other version structures use the numeric dotted version as their build string.
parts = version.split('.')
generated['CFBundleVersion'] = str(int(parts[1])) if len(parts) == 2 and parts[0] == '0' else version
generated['OSAAppletShowStartupScreen'] = False
generated['OSAAppletStayOpen'] = True
# These reflect permissions that this app is not known to require.
for key in ('NSAppleMusicUsageDescription', 'NSCalendarsUsageDescription',
            'NSCameraUsageDescription', 'NSContactsUsageDescription',
            'NSHomeKitUsageDescription', 'NSMicrophoneUsageDescription',
            'NSPhotoLibraryUsageDescription', 'NSRemindersUsageDescription',
            'NSSiriUsageDescription', 'NSSystemAdministrationUsageDescription'):
    generated.pop(key, None)
path.write_bytes(plistlib.dumps(generated, sort_keys=False))
PY2
plutil -lint "$app/Contents/Info.plist"

# IMPORTANT: osacompile creates a signed applet.  Editing Info.plist and
# adding games and images AFTER osacompile invalidates the original signature.
# Sign all embedded Mach-O files first, rehash them, and sign the complete
# bundle LAST.  No bundle content may change after the final codesign call.
#
# Ad hoc signature is ONLY for development/testing.  It is NOT Developer ID
# signing or Apple notarization.  Distribution signing must be a separate step.
echo 'Ad hoc signing the ten embedded Universal Rogue executables...'
: > "$app/Contents/Resources/BuildInfo/SHA256SUMS"
while IFS= read -r name; do
  [[ -z "$name" || "$name" == \#* ]] && continue
  codesign --force --sign - --timestamp=none "$app/Contents/MacOS/bin/$name"
  # Signing a Mach-O file can change its hash.  Store POST-SIGN checksums.
  (cd "$app/Contents/MacOS/bin" && shasum -a 256 "$name") \
    >> "$app/Contents/Resources/BuildInfo/SHA256SUMS"
done < "$script_dir/binaries.txt"

echo 'Ad hoc signing the completed Rogue.app (after all resource changes)...'
codesign --force --sign - --timestamp=none "$app"
echo 'Verifying the complete bundle code signature...'
codesign --verify --deep --strict --verbose=2 "$app"

bash "$script_dir/verify-app.sh" "$app"

# Package the signed Rogue.app with standalone manuals and license notices.
# Keep docs OUTSIDE the signed app bundle; changing its contents after signing
# would invalidate the code signature.  `ditto` preserves macOS metadata.
docs_dir="$gui_dir/docs"
for src in '始めにお読みください.html' '運命の洞窟への案内書.html' \
           'LICENSE/NOTICE.txt' 'LICENSE/rogue5.4.5/LICENSE.TXT' \
           'LICENSE/ローグ・クローン２ 日本語版１.３/README.doc.txt'; do
  [[ -s "$docs_dir/$src" ]] || { echo "GUI document missing or empty: $src" >&2; exit 1; }
done
package_dir="$(mktemp -d "$output/.package-root.XXXXXX")"
cleanup_package_dir() { rm -rf "$package_dir"; }
trap cleanup_package_dir EXIT
# Do not use symlinks here: the released archive must contain real app files.
ditto "$app" "$package_dir/Rogue.app"
cp "$docs_dir/始めにお読みください.html" "$package_dir/"
cp "$docs_dir/運命の洞窟への案内書.html" "$package_dir/"
ditto "$docs_dir/LICENSE" "$package_dir/LICENSE"
# Archive CONTENTS of staging root (not its autogenerated directory name).
ditto -c -k "$package_dir" "$output/Rogue_for_macOS_Universal.zip"
python3 "$script_dir/verify-package-docs.py" "$output/Rogue_for_macOS_Universal.zip"
cleanup_package_dir
trap - EXIT
echo "Created $output/Rogue_for_macOS_Universal.zip"
echo 'NOTE: This build is ad hoc signed, NOT Developer ID signed or notarized.'
echo 'Gatekeeper may prevent opening a downloaded development app until its'
echo 'quarantine is removed by the owner after verifying the build source.' 
