#!/usr/bin/env bash
# Combine two independent, pinned macOS builds into 11 Universal Mach-O files.
# Usage: bash gui/build/merge-universal.sh ARM64_DIR X86_64_DIR OUTPUT_DIR
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
binaries_list="$script_dir/binaries.txt"
arm_dir="${1:?ARM64 directory required}"
intel_dir="${2:?x86_64 directory required}"
output="${3:?Output directory required}"

[[ "$(uname -s)" == Darwin ]] || { echo 'Merge requires macOS tools.' >&2; exit 2; }
for tool in lipo otool file shasum cmp; do command -v "$tool" >/dev/null || exit 2; done
[[ -f "$arm_dir/source-commits.tsv" && -f "$intel_dir/source-commits.tsv" ]] || {
  echo 'Missing source provenance.' >&2; exit 1
}
cmp "$arm_dir/source-commits.tsv" "$intel_dir/source-commits.tsv" || {
  echo 'arm64 and x86_64 jobs used different source revisions.' >&2; exit 1
}

mkdir -p "$output"
[[ -z "$(find "$output" -mindepth 1 -maxdepth 1 -print -quit)" ]] || {
  echo "Output directory must be empty: $output" >&2; exit 2
}
output="$(cd "$output" && pwd)"
cp "$arm_dir/source-commits.tsv" "$output/source-commits.tsv"

check_system_dependencies() {
  local path="$1" arch="$2" dependency
  # Fail closed: at this stage no third-party dynamic libraries are bundled.
  # If a future Rogue needs one, package it explicitly in the .app first.
  while IFS= read -r dependency; do
    [[ -z "$dependency" ]] && continue
    case "$dependency" in
      /usr/lib/*|/System/Library/*) ;;
      *) echo "Non-system dylib for $arch: $path -> $dependency" >&2; return 1 ;;
    esac
  done < <(otool -arch "$arch" -L "$path" | awk 'NR > 1 { print $1 }')
}

while IFS= read -r name; do
  [[ -z "$name" || "$name" == \#* ]] && continue
  arm="$arm_dir/$name"
  intel="$intel_dir/$name"
  [[ -f "$arm" && -f "$intel" ]] || { echo "Missing architecture slice: $name" >&2; exit 1; }
  [[ "$(lipo -archs "$arm")" == arm64 ]] || { echo "Invalid arm64 slice: $name" >&2; exit 1; }
  [[ "$(lipo -archs "$intel")" == x86_64 ]] || { echo "Invalid x86_64 slice: $name" >&2; exit 1; }

  lipo -create "$arm" "$intel" -output "$output/$name"
  chmod 755 "$output/$name"
  architectures="$(lipo -archs "$output/$name")"
  case "$architectures" in
    'arm64 x86_64'|'x86_64 arm64') ;;
    *) echo "Not an arm64+x86_64 universal binary: $name [$architectures]" >&2; exit 1 ;;
  esac
  file "$output/$name" | grep -q 'Mach-O universal binary' || {
    echo "Not a universal Mach-O binary: $name" >&2; exit 1;
  }
  check_system_dependencies "$output/$name" arm64
  check_system_dependencies "$output/$name" x86_64
  printf 'Verified Universal: %-16s (%s)\n' "$name" "$architectures"
done < "$binaries_list"

count="$(find "$output" -maxdepth 1 -type f ! -name 'source-commits.tsv' | wc -l | tr -d ' ')"
[[ "$count" == "$(grep -cE '^[^#[:space:]]' "$binaries_list")" ]] || {
  echo "Unexpected number of Universal binaries: $count" >&2; exit 1
}
(
  cd "$output"
  shasum -a 256 $(grep -vE '^[#[:space:]]' "$binaries_list") > SHA256SUMS
)
cat > "$output/README.txt" <<'TXT'
Rogue for macOS: Universal game binaries (build stages 1 and 2)
=================================================================
These are 11 arm64+x86_64 Mach-O executables for ten Rogue editions.
Rogue 5.4 JEC has two different executables:
  rogue    = normal build
  rogue54  = wizard-enabled build
Both 5.4 binaries compile with rogue.save / rogue.scr defaults.
The GUI wizard launcher overrides its save name to rogue-wizard.save;
score data (rogue.scr) is shared between normal and wizard.

This archive DOES NOT contain the AppleScript GUI, an app bundle, or a signature.
Use it as an input to the subsequent packaging stage. Do not treat these
binaries alone as a ready-to-distribute macOS application.

source-commits.tsv: exact input revisions, equal on both CPU build jobs
SHA256SUMS: checksum of each Universal executable
TXT
printf '\nUniversal build complete: %s executables.\n' "$count"
