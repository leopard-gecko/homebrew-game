#!/usr/bin/env bash
# Validate an installed or staged Homebrew GUI, without assuming fat game binaries.
set -euo pipefail
app="${1:?Specify Rogue.app}"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
[[ -d "$app/Contents" && -x "$app/Contents/MacOS/applet" ]] || {
  echo 'Missing Homebrew Rogue.app applet.' >&2; exit 1;
}
[[ -s "$app/Contents/Resources/Scripts/main.scpt" ]] || {
  echo 'Compiled AppleScript is missing.' >&2; exit 1;
}
for resource in Assets.car image_light.png image_dark.png; do
  [[ -s "$app/Contents/Resources/$resource" ]] || { echo "Missing $resource" >&2; exit 1; }
done
[[ -s "$app/Contents/Resources/Documentation/LICENSE/NOTICE.txt" ]] || {
  echo 'Bundled license documents missing.' >&2; exit 1;
}
map="$app/Contents/Resources/BuildInfo/homebrew-game-paths.tsv"
[[ -s "$map" ]] || { echo 'Missing installed-game provenance.' >&2; exit 1; }
count=0
while IFS= read -r name || [[ -n "$name" ]]; do
  [[ -z "$name" || "$name" == \#* ]] && continue
  count=$((count + 1))
  wrapper="$app/Contents/Resources/GameLaunchers/$name"
  [[ -x "$wrapper" ]] || { echo "Missing game wrapper: $name" >&2; exit 1; }
  sh -n "$wrapper" || exit 1
  grep -q '^exec ' "$wrapper" || { echo "Invalid wrapper: $name" >&2; exit 1; }
done < "$root/gui/build/binaries.txt"
[[ "$count" -eq 10 ]] || { echo "Expected 10 game launchers, got $count" >&2; exit 1; }
[[ "$(find "$app/Contents/Resources/GameLaunchers" -type f -maxdepth 1 | wc -l | tr -d ' ')" -eq 10 ]] || {
  echo 'Unexpected executables in the Homebrew app.' >&2; exit 1;
}
[[ "$(wc -l < "$map" | tr -d ' ')" -eq 10 ]] || {
  echo 'Expected 10 game paths in the provenance record.' >&2; exit 1;
}
/usr/bin/plutil -lint "$app/Contents/Info.plist"
/usr/bin/codesign --verify --deep --strict --verbose=2 "$app"
echo 'Verified Homebrew Rogue.app: 10 wrappers, resources, metadata and code signature.'
