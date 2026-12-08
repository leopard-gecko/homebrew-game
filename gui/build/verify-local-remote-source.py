#!/usr/bin/env python3
"""Check release-relevant local source bytes against a GitHub commit tree.

Usage: python3 gui/build/verify-local-remote-source.py GITHUB_TREE_JSON
The caller retrieves the tree for the HEAD of the repository's default branch.
Uses Git blob SHA-1 (object ID) to compare both binary and UTF-8 files without
requiring a local .git checkout. Never writes to GitHub.
"""
from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path
from unicodedata import normalize

ROOT = Path(__file__).resolve().parents[2]
BUILD_FILES = (
    'Prepare_Rogue_for_macOS_Local_Release.command',
    'LOCAL_BUILD_STAGE4_README.md',
    'gui/build/create-local-release-draft.sh',
    'gui/build/verify-local-stage3-release.py',
    'gui/build/verify-local-remote-source.py',
    'Build_Rogue_for_macOS_Local.command',
    'Build_Rogue_for_macOS_Local_Stage1.command',
    'Build_Rogue_for_macOS_Local_Stage2.command',
    'gui/build/build-rogues.sh',
    'gui/build/merge-universal.sh',
    'gui/build/package-app.sh',
    'gui/build/package-cui.sh',
    'gui/build/verify-app.sh',
    'gui/build/verify-package-docs.py',
    'gui/build/verify-universal-input.sh',
    'gui/build/verify-version-pair.sh',
    'gui/build/verify-local-stage1.py',
    'gui/build/sources.json',
    'gui/build/binaries.txt',
    'gui/Info.plist',
    'gui/Assets.car',
    'gui/image_light.png',
    'gui/image_dark.png',
    'gui/Rogue_for_macOS.applescript',
    'rogue-mac',
    'rogue-crt-tab.applescript',
    'README_rogue-mac.md',
    'README_rogue-mac_ja.md',
    'rogue-mac.rb',
)


def git_blob_id(path: Path) -> str:
    content = path.read_bytes()
    return hashlib.sha1(f'blob {len(content)}\0'.encode('ascii') + content).hexdigest()


def normalized_path(name: str) -> str:
    """Compare macOS NFD paths with GitHub NFC paths, without renaming files.

    macOS filesystems and ZIP extraction can expose decomposed Unicode paths.
    Normalizing names for lookup is safe only if ambiguities are rejected.
    File contents are always checked byte-for-byte using Git object IDs.
    """
    return normalize('NFC', name)


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit('Usage: verify-local-remote-source.py GITHUB_TREE_JSON')
    tree = json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
    if tree.get('truncated') is not False or not isinstance(tree.get('tree'), list):
        raise ValueError('GitHub returned an incomplete/non-recursive tree; refusing release')

    # GitHub tree paths typically use NFC; Finder/ditto may give local NFD.
    # Do not discard collisions, even when the two blob SHA values are equal.
    remote = {}
    for entry in tree['tree']:
        if entry.get('type') != 'blob' or not isinstance(entry.get('path'), str):
            continue
        original = entry['path']
        name = normalized_path(original)
        if name in remote:
            raise ValueError(
                f'GitHub tree has duplicate Unicode-normalized paths: '
                f'{remote[name][0]!r}, {original!r}'
            )
        remote[name] = (original, entry['sha'])

    docs = ROOT / 'gui/docs'
    files = list(BUILD_FILES) + sorted(
        str(p.relative_to(ROOT)) for p in docs.rglob('*') if p.is_file()
    )
    if len(files) < 39:
        raise ValueError('Local release source files are incomplete')

    failures = []
    seen_local = {}
    for name in files:
        key = normalized_path(name)
        if key in seen_local:
            failures.append(
                f'duplicate local Unicode-normalized paths: '
                f'{seen_local[key]!r}, {name!r}'
            )
            continue
        seen_local[key] = name
        local = ROOT / name
        if not local.is_file():
            failures.append(f'missing local file: {name}')
        elif key not in remote:
            failures.append(f'not committed to GitHub: {name}')
        elif git_blob_id(local) != remote[key][1]:
            failures.append(f'local file differs from GitHub: {name}')
    if failures:
        print(f'Source comparison failed ({len(failures)} of {len(files)} files):', file=sys.stderr)
        for message in failures[:18]:
            print(f'  - {message}', file=sys.stderr)
        if len(failures) > 18:
            print(f'  ... and {len(failures) - 18} more', file=sys.stderr)
        raise SystemExit('Commit the same source files to homebrew-game before creating a draft.')
    print(f'GitHub source snapshot matches all {len(files)} local release-relevant source files.')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, KeyError, TypeError) as exc:
        raise SystemExit(f'GitHub source verification failed: {exc}') from exc
