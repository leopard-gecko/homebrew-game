#!/usr/bin/env python3
"""Compare release-defining files with the GitHub default-branch tree.

Usage: python3 gui/build/verify-local-remote-source.py GITHUB_TREE_JSON
The caller retrieves the tree of a specific commit (GitHub CLI). No writes.
This includes Homebrew GUI source scripts and Release automation inputs.
Documentation and assets are checked byte-for-byte against the finished GUI ZIP.
"""
from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
# Require the files that define the GUI/CUI applications and Formula packaging.
ESSENTIAL = (
    'gui/Info.plist', 'gui/build/sources.json',
    'gui/Rogue_for_macOS.applescript', 'rogue-mac',
    'rogue-gui.rb',
    'gui/homebrew/build-gui.sh', 'gui/homebrew/verify-gui.sh',
    'gui/homebrew/rogue-gui',
    'gui/build/package-homebrew-gui.py',
    'gui/build/prepare-release.py',
    'gui/build/update-formulas-after-publish.py',
    '.github/workflows/update-rogue-for-macos-formulas.yml',
)


def git_blob_id(path: Path) -> str:
    content = path.read_bytes()
    return hashlib.sha1(f'blob {len(content)}\0'.encode('ascii') + content).hexdigest()


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit('Usage: verify-local-remote-source.py GITHUB_TREE_JSON')
    tree = json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
    if tree.get('truncated') is not False or not isinstance(tree.get('tree'), list):
        raise ValueError('GitHub returned an incomplete/non-recursive tree; refusing release')

    # These source paths are ASCII-only; no Unicode path normalization needed.
    wanted = set(ESSENTIAL)
    remote = {}
    for entry in tree['tree']:
        if entry.get('type') != 'blob' or entry.get('path') not in wanted:
            continue
        name = entry['path']
        if name in remote:
            raise ValueError(f'duplicate GitHub source tree entry: {name}')
        remote[name] = entry.get('sha')

    errors = []
    for name in ESSENTIAL:
        path = ROOT / name
        if not path.is_file():
            errors.append(f'missing local file: {name}')
        elif name not in remote:
            errors.append(f'not committed to GitHub: {name}')
        elif git_blob_id(path) != remote[name]:
            errors.append(f'local file differs from GitHub: {name}')
    if errors:
        print(f'Essential source comparison failed ({len(errors)} of {len(ESSENTIAL)} files):', file=sys.stderr)
        for error in errors:
            print(f'  - {error}', file=sys.stderr)
        raise SystemExit('Commit and push all essential source files before creating a draft.')
    print(f'GitHub essential source check OK: {len(ESSENTIAL)} files (GUI/CUI and Homebrew Release inputs).')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, KeyError, TypeError) as exc:
        raise SystemExit(f'GitHub essential source check failed: {exc}') from exc
