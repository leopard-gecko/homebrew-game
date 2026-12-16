#!/usr/bin/env bash
# Build Rogue.app on the user's Mac, using games installed by Homebrew.
# Usage: build-gui.sh OUTPUT_DIRECTORY GAME_MAP.tsv
# GAME_MAP: one tab-delimited "bundle executable name <TAB> absolute game path" per line.
set -euo pipefail
umask 022

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
output="${1:?Specify an empty output directory}"
game_map="${2:?Specify a game mapping TSV file}"
[[ "$(uname -s)" == Darwin ]] || { echo 'Homebrew GUI compilation requires macOS.' >&2; exit 2; }
for tool in osacompile codesign plutil ditto shasum; do
  command -v "$tool" >/dev/null || { echo "Required macOS tool not found: $tool" >&2; exit 2; }
done
[[ -x /usr/libexec/PlistBuddy ]] || { echo 'PlistBuddy is required.' >&2; exit 2; }
for file in gui/Rogue_for_macOS.applescript gui/Info.plist gui/Assets.car \
            gui/image_light.png gui/image_dark.png gui/build/binaries.txt; do
  [[ -s "$root/$file" ]] || { echo "Missing GUI source: $file" >&2; exit 2; }
done
[[ -s "$game_map" ]] || { echo "Game mapping file is missing: $game_map" >&2; exit 2; }
[[ ! -e "$output" && ! -L "$output" ]] || { echo "Output directory must not exist: $output" >&2; exit 2; }
mkdir -p "$output"
output="$(cd "$output" && pwd)"
app="$output/Rogue.app"

# The standalone GUI stores signed Mach-O games in Contents/MacOS/bin.
# Homebrew instead embeds shell launchers.  Apple's bundle signing rules treat
# executable scripts in Contents/MacOS as unsigned nested code, so place them
# in Contents/Resources and adapt only the locally compiled Homebrew applet.
# The shared AppleScript source and the standalone Universal app are unchanged.
gui_source="$root/gui/Rogue_for_macOS.applescript"
brew_gui_source="$output/Rogue_for_macOS.homebrew.applescript"
[[ "$(LC_ALL=C grep -Fc 'Contents/MacOS/bin' "$gui_source")" -eq 1 ]] || {
  echo 'Expected exactly one standalone game-directory reference in AppleScript.' >&2; exit 1;
}
LC_ALL=C sed 's@Contents/MacOS/bin@Contents/Resources/GameLaunchers@' \
  "$gui_source" > "$brew_gui_source"
osacompile -o "$app" "$brew_gui_source"
rm -f "$brew_gui_source"
[[ -x "$app/Contents/MacOS/applet" && -s "$app/Contents/Info.plist" ]] || {
  echo 'osacompile did not produce a working applet bundle.' >&2; exit 1;
}
launchers="$app/Contents/Resources/GameLaunchers"
mkdir -p "$launchers" "$app/Contents/Resources/BuildInfo"
cp "$root/gui/Assets.car" "$root/gui/image_light.png" "$root/gui/image_dark.png" "$app/Contents/Resources/"
# Retain the same documentation and license notices as the standalone GUI ZIP.
ditto "$root/gui/docs" "$app/Contents/Resources/Documentation"

# Generate small shell launchers in Resources, where codesign seals them
# as app resources rather than requiring separate executable signatures.
# Each points to a Homebrew opt path, which follows subsequent upgrades.
expected="$root/gui/build/binaries.txt"
sh_quote() {
  local string="$1"
  string=${string//\'/\'\\\'\'}
  printf "'%s'" "$string"
}
index=0
while IFS= read -r name || [[ -n "$name" ]]; do
  [[ -z "$name" || "$name" == \#* ]] && continue
  index=$((index + 1))
  entry="$(sed -n "${index}p" "$game_map")"
  [[ "$entry" == *$'\t'* ]] || { echo "Invalid game map line $index." >&2; exit 1; }
  actual_name="${entry%%$'\t'*}"
  target="${entry#*$'\t'}"
  [[ "$actual_name" == "$name" ]] || {
    echo "Game mapping order/name mismatch at $index: $actual_name != $name" >&2; exit 1;
  }
  [[ "$target" == /* && "$target" != *$'\n'* && "$target" != *$'\t'* && -x "$target" ]] || {
    echo "Homebrew game missing or not executable: $name => $target" >&2; exit 1;
  }
  printf '#!/bin/sh\nexec %s "$@"\n' "$(sh_quote "$target")" > "$launchers/$name"
  chmod 755 "$launchers/$name"
  sh -n "$launchers/$name"
  printf '%s\t%s\n' "$name" "$target" >> "$app/Contents/Resources/BuildInfo/homebrew-game-paths.tsv"
done < "$expected"
[[ "$index" -eq 11 && "$(wc -l < "$game_map" | tr -d ' ')" -eq 11 ]] || {
  echo "Expected exactly eleven game mappings; found $index." >&2; exit 1;
}

# osacompile signs its initial bundle. All resources/Info.plist modifications
# happen BEFORE the final ad-hoc signature, never after it.
info="$app/Contents/Info.plist"
source_info="$root/gui/Info.plist"
plist_value() { /usr/libexec/PlistBuddy -c "Print :$1" "$source_info"; }
version="$(plist_value CFBundleShortVersionString)"
[[ "$version" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(\.(0|[1-9][0-9]*))?$ ]] || {
  echo "Invalid GUI version in Info.plist: $version" >&2; exit 1;
}
if [[ "$version" =~ ^0\.([0-9]+)$ ]]; then
  build_number="${BASH_REMATCH[1]}"
else
  build_number="$version"
fi
plutil -replace CFBundleIdentifier -string "$(plist_value CFBundleIdentifier)" "$info"
plutil -replace CFBundleName -string "$(plist_value CFBundleName)" "$info"
plutil -replace CFBundleDisplayName -string "$(plist_value CFBundleName)" "$info"
plutil -replace CFBundleDevelopmentRegion -string "$(plist_value CFBundleDevelopmentRegion)" "$info"
plutil -replace NSAppleEventsUsageDescription -string "$(plist_value NSAppleEventsUsageDescription)" "$info"
plutil -replace CFBundleExecutable -string applet "$info"
plutil -replace CFBundleIconName -string AppIcon "$info"
plutil -replace CFBundleShortVersionString -string "$version" "$info"
plutil -replace CFBundleVersion -string "$build_number" "$info"
plutil -replace LSMinimumSystemVersion -string 11.0 "$info"
plutil -replace CFBundleAllowMixedLocalizations -bool YES "$info"
plutil -replace OSAAppletShowStartupScreen -bool NO "$info"
plutil -replace OSAAppletStayOpen -bool YES "$info"
plutil -remove CFBundleIconFile "$info" 2>/dev/null || :
plutil -remove LSRequiresCarbon "$info" 2>/dev/null || :
plutil -remove LSMinimumSystemVersionByArchitecture "$info" 2>/dev/null || :
# Match standalone package-app.sh: discard unused broad entitlement prompts.
for unnecessary in NSAppleMusicUsageDescription NSCalendarsUsageDescription \
                   NSCameraUsageDescription NSContactsUsageDescription \
                   NSHomeKitUsageDescription NSMicrophoneUsageDescription \
                   NSPhotoLibraryUsageDescription NSRemindersUsageDescription \
                   NSSiriUsageDescription NSSystemAdministrationUsageDescription; do
  plutil -remove "$unnecessary" "$info" 2>/dev/null || :
done
plutil -lint "$info"

codesign --force --sign - --timestamp=none "$app"
codesign --verify --deep --strict --verbose=2 "$app"
bash "$root/gui/homebrew/verify-gui.sh" "$app"
echo "Homebrew GUI built and verified: $app (Rogue for macOS $version)"
echo 'Ad-hoc signed; not notarized. Games are managed separately by Homebrew.'
