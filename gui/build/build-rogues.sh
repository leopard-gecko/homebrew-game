#!/usr/bin/env bash
# Build the 10 Rogue editions (11 executables) for the requested macOS CPU.
# Execute Apple tools natively (arm64); the target is selected by clang -arch.
# Each source is checked out at a pinned SHA from sources.json.
# Usage: bash gui/build/build-rogues.sh arm64|x86_64 OUTPUT_DIRECTORY
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
manifest="$script_dir/sources.json"
cache_helper="$script_dir/source-cache.sh"
[[ -s "$cache_helper" ]] || { echo "Missing source cache helper: $cache_helper" >&2; exit 2; }
source "$cache_helper"
expected_list="$script_dir/binaries.txt"
arch="${1:?Specify arm64 or x86_64}"
output="${2:?Specify an output directory}"

case "$arch" in arm64|x86_64) ;; *) echo "Unsupported architecture: $arch" >&2; exit 2 ;; esac
[[ "$(uname -s)" == Darwin ]] || { echo 'This builder must run on macOS.' >&2; exit 2; }
[[ "$(uname -m)" == arm64 ]] || {
  echo "This builder must run under native arm64, not $(uname -m)." >&2; exit 2;
}
# TARGET_ARCH is a reserved GNU make implicit-rule variable. If exported as
# "arm64" or "x86_64", make can treat it as a filename instead of a flag.
unset TARGET_ARCH
for tool in git make cc file lipo nm otool python3; do
  command -v "$tool" >/dev/null || { echo "Missing command: $tool" >&2; exit 2; }
done
# Run the compiler AND linker as native arm64 host tools for both targets;
# pass -arch explicitly to clang. This avoids loading x86_64 libxcrun.dylib.
# Pass CC via make so nested wizard builds retain the target architecture.
# Do not replace CFLAGS: each original Makefile controls its own flags.
# Keep the produced executables compatible with Rogue.app's macOS 11 minimum.
target_cc="/usr/bin/cc -arch $arch -mmacosx-version-min=11.0"

mkdir -p "$output"
output="$(cd "$output" && pwd)"
# Disallow stale output from a previous run.
if [[ -n "$(find "$output" -mindepth 1 -maxdepth 1 -print -quit)" ]]; then
  echo "Output directory must be empty: $output" >&2; exit 2
fi

work_root="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/rogue-macos-${arch}.XXXXXXXX")"
trap 'rm -rf "$work_root"' EXIT

manifest_lookup() {
  python3 - "$manifest" "$1" <<'PY'
import json, re, sys
with open(sys.argv[1], encoding='utf-8') as f:
    manifest = json.load(f)
assert manifest['schema'] == 1
item = manifest['sources'][sys.argv[2]]
repo, sha = item['repository'], item['commit']
if not re.fullmatch(r'leopard-gecko/[A-Za-z0-9_.-]+', repo):
    raise SystemExit('Invalid repository: ' + repo)
if not re.fullmatch(r'[a-f0-9]{40}', sha):
    raise SystemExit('Invalid commit SHA: ' + sha)
print(repo, sha)
PY
}

# Source paths are emitted on stdout; diagnostics go to stderr.
source_dir() {
  local key="$1" metadata repo sha directory actual
  metadata="$(manifest_lookup "$key")"
  read -r repo sha <<< "$metadata"
  directory="$work_root/$key"
  printf '\n=== %s @ %s ===\n' "$repo" "$sha" >&2
  if [[ -n "${ROGUE_SOURCE_CACHE:-}" ]]; then
    # Local stage-1 builder populates this persistent cache once, then both
    # architecture builds reuse the exact same pinned Git objects. This also
    # allows later builds to run offline without relying on GitHub Actions.
    local cache_repo
    cache_repo="$(rogue_source_cache_path "$ROGUE_SOURCE_CACHE" "$key" "$repo")" || return 1
    [[ -d "$cache_repo" ]] || {
      echo "Pinned source cache is missing: $cache_repo" >&2; return 1;
    }
    git --git-dir="$cache_repo" cat-file -e "${sha}^{commit}" 2>/dev/null || {
      echo "Pinned source commit is not cached: $repo @ $sha" >&2; return 1;
    }
    git clone --quiet --no-checkout --shared "$cache_repo" "$directory" || {
      echo "Cannot clone cached source: $cache_repo" >&2; return 1;
    }
  else
    git clone --quiet "https://github.com/${repo}.git" "$directory" || {
      echo "Cannot download source: $repo" >&2; return 1;
    }
  fi
  git -C "$directory" checkout --quiet --detach "$sha" || {
    echo "Cannot check out pinned commit: $repo @ $sha" >&2; return 1;
  }
  actual="$(git -C "$directory" rev-parse HEAD)"
  [[ "$actual" == "$sha" ]] || { echo "SHA mismatch for $repo" >&2; exit 1; }
  printf '%s\t%s\t%s\n' "$key" "$repo" "$sha" >> "$output/source-commits.tsv"
  printf '%s\n' "$directory"
}

copy_exe() {
  local path="$1" name="$2"
  [[ -f "$path" ]] || { echo "Binary not found: $path" >&2; exit 1; }
  cp "$path" "$output/$name"
  chmod 755 "$output/$name"
  file "$output/$name" | grep -q 'Mach-O' || {
    echo "Not a Mach-O executable: $name" >&2; exit 1
  }
  local slice
  slice="$(lipo -archs "$output/$name")"
  [[ "$slice" == "$arch" ]] || {
    echo "Wrong architecture ($slice, expected $arch): $name" >&2; exit 1
  }
  # The released .app must not depend on a Homebrew installation.
  if otool -L "$output/$name" | grep -E '/opt/homebrew/|/usr/local/(Cellar|opt|lib)/'; then
    echo "Homebrew runtime dependency in $name" >&2; exit 1
  fi
  echo "OK: $name ($arch)"
}

# Rogue 5.4 JEC v001: build the same 'rogue' data basename for both
# editions, preserving rogue.save and rogue.scr. The Makefile uses separate
# .obj/normal and .obj/wizard trees and compiles MASTER=1 for make wizard.
# The GUI needs 'rogue' and 'rogue54' as its internal executable names.
source="$(source_dir 54)"
(
  cd "$source"
  make -j2 PROGRAM=rogue FILEDIR=. CC="$target_cc"
)
copy_exe "$source/rogue" rogue
(
  cd "$source"
  make wizard PROGRAM=rogue FILEDIR=. CC="$target_cc"
)
copy_exe "$source/rogue" rogue54
# The two editions must have been compiled under distinct settings.
[[ -s "$source/.obj/normal/build.flags" && -s "$source/.obj/wizard/build.flags" ]] || {
  echo 'Missing distinct 5.4 build settings.' >&2; exit 1;
}
if grep -Fq -- '-DMASTER' "$source/.obj/normal/build.flags"; then
  echo 'Normal Rogue 5.4 unexpectedly enables MASTER.' >&2; exit 1
fi
if ! grep -Fq -- '-DMASTER' "$source/.obj/wizard/build.flags"; then
  echo 'Wizard Rogue 5.4 has not enabled MASTER.' >&2; exit 1
fi
if cmp -s "$output/rogue" "$output/rogue54"; then
  echo 'Normal and wizard 5.4 executables are identical.' >&2; exit 1
fi

source="$(source_dir c3)"
(cd "$source" && make -j2 PROGRAM=rogue-c3 CC="$target_cc")
copy_exe "$source/rogue-c3" rogue-c3

source="$(source_dir dos)"
(cd "$source" && make -j2 PROGRAM=rogue-dos CC="$target_cc")
copy_exe "$source/rogue-dos" rogue-dos

source="$(source_dir 52)"
(cd "$source" && make wizard PROG=rogue52 CC="$target_cc")
copy_exe "$source/rogue52" rogue52

# Rogue 5.3: compile the wizard-capable binary, but retain the bundled
# executable name and shared save/score names expected by the GUI.
source="$(source_dir 53)"
(cd "$source" && make wizard JEC_TARGET=macos CC="$target_cc" SCOREFILE=rogue53.scr)
copy_exe "$source/src/rogue53-wizard" rogue53

source="$(source_dir 36)"
(cd "$source" && make -j2 PROG=rogue36 CC="$target_cc")
copy_exe "$source/rogue36" rogue36

source="$(source_dir 34)"
(cd "$source" && make -j2 -C src PROGRAM=rogue34 CC="$target_cc")
copy_exe "$source/src/rogue34" rogue34

source="$(source_dir c2)"
(cd "$source" && make -j2 PROG=rogue-c2 CC="$target_cc")
copy_exe "$source/rogue-c2" rogue-c2

source="$(source_dir c2j)"
(cd "$source" && make -j2 PROGRAM=roguec2j CC="$target_cc")
copy_exe "$source/roguec2j" roguec2j

source="$(source_dir he)"
(cd "$source" && make -j2 PROG=roguehe CC="$target_cc")
copy_exe "$source/roguehe" roguehe

# Verify that every declared executable was produced exactly once.
while IFS= read -r name; do
  [[ -z "$name" || "$name" == \#* ]] && continue
  [[ -x "$output/$name" ]] || { echo "Missing executable: $name" >&2; exit 1; }
done < "$expected_list"
actual_count="$(find "$output" -maxdepth 1 -type f ! -name 'source-commits.tsv' | wc -l | tr -d ' ')"
expected_count="$(grep -cE '^[^#[:space:]]' "$expected_list")"
[[ "$actual_count" == "$expected_count" ]] || {
  echo "Binary count mismatch ($actual_count / $expected_count)" >&2; exit 1;
}
printf '\nAll %s native macOS binaries built successfully for %s.\n' "$expected_count" "$arch"
