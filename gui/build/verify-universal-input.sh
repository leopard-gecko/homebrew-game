#!/usr/bin/env bash
# Check the output from the preceding merge job before adding it to Rogue.app.
set -euo pipefail
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
input="${1:?Path to directory containing 10 Universal executables}"
[[ -d "$input" && -f "$input/source-commits.tsv" && -f "$input/SHA256SUMS" ]] || {
  echo 'Missing Universal input directory, checksums or source provenance.' >&2; exit 1;
}
input="$(cd "$input" && pwd)"
(cd "$input" && shasum -a 256 -c SHA256SUMS)
count=0
while IFS= read -r name; do
  [[ -z "$name" || "$name" == \#* ]] && continue
  [[ -f "$input/$name" ]] || { echo "Missing $name" >&2; exit 1; }
  archs="$(lipo -archs "$input/$name")"
  case " $archs " in
    ' arm64 x86_64 '|' x86_64 arm64 ') ;;
    *) echo "Wrong slices in $name: $archs" >&2; exit 1 ;;
  esac
  count=$((count+1))
done < "$script_dir/binaries.txt"
[[ "$count" -eq 10 ]] || exit 1
printf 'Verified input: %d Universal binaries and source checksums.\n' "$count"
