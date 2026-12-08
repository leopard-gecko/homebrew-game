#!/usr/bin/env bash
# Check every required source, script, and GUI asset before two macOS builds.
# This prevents a partial gui/build/ upload from wasting native runners.
set -euo pipefail
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$repo_root"

files=(
  '.github/workflows/build-gui-universal.yml'
  'gui/Rogue_for_macOS.applescript'
  'gui/README.md'
  'gui/Info.plist'
  'gui/Assets.car'
  'gui/image_dark.png'
  'gui/image_light.png'
  'gui/build/build-rogues.sh'
  'gui/build/merge-universal.sh'
  'gui/build/package-app.sh'
  'gui/build/verify-package-docs.py'
  'gui/docs/始めにお読みください.html'
  'gui/docs/運命の洞窟への案内書.html'
  'gui/docs/LICENSE/NOTICE.txt'
  'gui/docs/LICENSE/rogue5.4.5/LICENSE.TXT'
  'gui/docs/LICENSE/ローグ・クローン２ 日本語版１.３/README.doc.txt'
  'gui/build/verify-app.sh'
  'gui/build/verify-universal-input.sh'
  'gui/build/sources.json'
  'gui/build/binaries.txt'
  'gui/build/README.md'
  'gui/build/package-cui.sh'
  'gui/build/verify-version-pair.sh'
  'gui/build/prepare-release.py'
  'gui/build/create-release-draft.sh'
  'gui/build/verify-local-release.py'
  'Build_Rogue_for_macOS.command'
  'Prepare_Rogue_for_macOS_Release.command'
  'rogue-mac.rb'
  'rogue-mac'
  'rogue-crt-tab.applescript'
  'README_rogue-mac.md'
  'README_rogue-mac_ja.md'
)
missing=0
for f in "${files[@]}"; do
  if [[ ! -s "$f" ]]; then
    printf '::error file=%s::Required build input is missing or empty. Restore the full GUI source package.\n' "$f" >&2
    missing=1
  fi
done
(( missing == 0 )) || exit 1

for f in gui/build/*.sh; do
  bash -n "$f"
done
sh -n rogue-mac
python3 - <<'PY_RELEASE_SYNTAX'
import ast
from pathlib import Path
ast.parse(Path('gui/build/prepare-release.py').read_text(encoding='utf-8'))
ast.parse(Path('gui/build/verify-local-release.py').read_text(encoding='utf-8'))
PY_RELEASE_SYNTAX
python3 - <<'PY_CHECK'
from pathlib import Path
import json, plistlib, re
root=Path('.')
expected=['rogue','rogue54','rogue-c3','rogue-dos','rogue52','rogue36','rogue34','rogue-c2','roguec2j','roguehe']
names=[x.strip() for x in (root/'gui/build/binaries.txt').read_text(encoding='utf-8').splitlines() if x.strip() and not x.startswith('#')]
assert names==expected, f'Unexpected binaries list: {names}'
sources=json.loads((root/'gui/build/sources.json').read_text(encoding='utf-8'))
assert sources['schema']==1
assert set(sources['sources'])=={'54','c3','dos','52','36','34','c2','c2j','he'}
for key,item in sources['sources'].items():
    assert re.fullmatch(r'leopard-gecko/[A-Za-z0-9_.-]+',item['repository']),key
    assert re.fullmatch(r'[0-9a-f]{40}',item['commit']),key
info=plistlib.loads((root/'gui/Info.plist').read_bytes())
assert info.get('CFBundleIdentifier'), 'Info.plist needs a bundle identifier'
assert re.fullmatch(r'(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*))?', info.get('CFBundleShortVersionString','')), 'Invalid project version'
assert info.get('CFBundleName') == 'Rogue for macOS', 'Expected shared project name'
# actions/upload-artifact@v7 with archive:false stores the source filename as
# the artifact name, even when the upload action specifies a different name.
# Keep the GUI upload and Release download names aligned to that filename.
workflow = (root/'.github/workflows/build-gui-universal.yml').read_text(encoding='utf-8')
expected_gui_artifact_name = 'Rogue_for_macOS_Universal.zip'
for step in ('Upload ready-to-test app ZIP (without double wrapping)',
             'Download GUI ZIP from this workflow run'):
    marker = '      - name: ' + step + '\n'
    assert workflow.count(marker) == 1, f'Expected one workflow step: {step}'
    step_body = workflow.split(marker, 1)[1].split('      - name:', 1)[0]
    found = re.findall(r'^ {10}name:[ \t]*([^\n]*)$', step_body, re.MULTILINE)
    if found != [expected_gui_artifact_name]:
        raise SystemExit(f'GUI Artifact name mismatch in {step}: {found}; expected {expected_gui_artifact_name}')
    if step == 'Download GUI ZIP from this workflow run':
        # download-artifact@v8 otherwise auto-extracts a ZIP uploaded with
        # archive:false, leaving no Rogue_for_macOS_Universal.zip for release.
        skip = re.findall(r'^ {10}skip-decompress:[ \t]*([^\n#]*)', step_body, re.MULTILINE)
        if [value.strip() for value in skip] != ['true']:
            raise SystemExit('Release GUI ZIP must be downloaded with skip-decompress: true')
assert '# ROGUE_FOR_MACOS_VERSION_BEGIN' in (root/'rogue-mac').read_text(encoding='utf-8'), 'CUI version marker absent'
script=(root/'gui/Rogue_for_macOS.applescript').read_text(encoding='utf-8')
for token in ['set execName to "rogue"','set execName to "rogue54"','Contents/MacOS/bin','Contents/Resources/']:
    assert token in script, f'GUI AppleScript expected token is missing: {token}'
print('Preflight OK: GUI + CUI, one version, 9 pinned games, 10 binaries, complete assets and scripts.')
PY_CHECK
