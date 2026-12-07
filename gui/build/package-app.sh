#!/usr/bin/env bash
# Stage 4: Compile AppleScriptObjC GUI and bundle 10 validated Universal games.
# Usage: bash gui/build/package-app.sh INPUT_BINARIES_DIRECTORY OUTPUT_DIRECTORY
set -euo pipefail
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
gui_dir="$(cd "$script_dir/.." && pwd)"
input="${1:?Input Universal binaries directory required}"
output="${2:?Output directory required}"

[[ "$(uname -s)" == Darwin ]] || { echo 'Packaging requires macOS.' >&2; exit 2; }
for command in osacompile lipo ditto plutil shasum python3; do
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
cp "$input/source-commits.tsv" "$input/SHA256SUMS" "$app/Contents/Resources/BuildInfo/"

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
generated['CFBundleDisplayName'] = 'Rogue'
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
raw_version = str(source.get('CFBundleShortVersionString', '0.64'))
match = re.search(r'\d+(?:\.\d+){0,2}', raw_version)
generated['CFBundleShortVersionString'] = match.group(0) if match else '0.64'
generated['CFBundleVersion'] = '64'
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

bash "$script_dir/verify-app.sh" "$app"
# `ditto` preserves executable bits, bundle structure and macOS metadata.
ditto -c -k --keepParent "$app" "$output/Rogue_for_macOS_Universal.zip"
echo "Created $output/Rogue_for_macOS_Universal.zip"
