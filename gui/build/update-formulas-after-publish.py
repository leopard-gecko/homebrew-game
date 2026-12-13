#!/usr/bin/env python3
"""Verify published release assets, then update ONLY the two launcher Formulae.

Used by release:published workflow. Never download, evaluate or execute Ruby code
from a release asset. Candidates must be identical to the corresponding Formula
in the checked-out default branch except for its URL, version, SHA and test.
"""
from __future__ import annotations

import hashlib
import os
import re
import sys
from pathlib import Path

ROOT = Path(os.environ.get('ROGUE_FORMULA_ROOT', Path(__file__).resolve().parents[2])).resolve()
VERSION = re.compile(r'0|[1-9][0-9]*')
TAG = re.compile(r'v((?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*))?)\Z')
HASH = re.compile(r'[0-9a-f]{64}\Z')
REPO = 'leopard-gecko/homebrew-game'


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def replace_one(value: str, expression: str, new: str, label: str) -> str:
    out, count = re.subn(expression, lambda match: match.group(1) + new,
                         value, flags=re.MULTILINE)
    if count != 1:
        raise ValueError(f'{label}: expected exactly one matching field; found {count}')
    return out


def formula_version(value: str) -> str:
    found = re.findall(r'^\s*version\s+"([0-9]+\.[0-9]+(?:\.[0-9]+)?)"\s*$',
                       value, flags=re.MULTILINE)
    if len(found) != 1 or not all(VERSION.fullmatch(x) for x in found[0].split('.')):
        raise ValueError('Invalid Formula version field')
    return found[0]


def version_key(v: str) -> tuple[int, ...]:
    return tuple(int(x) for x in (v.split('.') + ['0'])[:3])


def render(template: str, kind: str, version: str, asset_hash: str) -> str:
    if kind == 'rogue-mac':
        if 'class RogueMac < Formula' not in template:
            raise ValueError('Unexpected rogue-mac.rb template')
        asset = f'rogue-mac-{version}.tar.gz'
    elif kind == 'rogue-gui':
        if 'class RogueGui < Formula' not in template:
            raise ValueError('Unexpected rogue-gui.rb template')
        asset = f'rogue-gui-{version}-src.tar.gz'
    else:
        raise ValueError('Unknown Formula')
    url = f'https://github.com/{REPO}/releases/download/v{version}/{asset}'
    template = replace_one(template, r'^(\s*url\s+)"[^"\n]+"\s*$',
                           f'"{url}"', f'{kind} URL')
    template = replace_one(template, r'^(\s*version\s+)"[^"\n]+"\s*$',
                           f'"{version}"', f'{kind} version')
    template = replace_one(template, r'^(\s*sha256\s+)"[0-9a-f]{64}"\s*$',
                           f'"{asset_hash}"', f'{kind} sha256')
    template = replace_one(template,
                           rf'^(\s*assert_match\s+)"{kind} [^"\n]+"(?=\s*,)',
                           f'"{kind} {version}"', f'{kind} test')
    return template


def validate_manifest(folder: Path, version: str) -> dict[str, str]:
    archive_names = {
        'Rogue_for_macOS_Universal.zip',
        f'rogue-mac-{version}.tar.gz',
        f'rogue-gui-{version}-src.tar.gz',
    }
    manifest = folder / 'SHA256SUMS'
    if not manifest.is_file():
        raise ValueError('Published Release missing SHA256SUMS')
    values = {}
    for line in manifest.read_text(encoding='utf-8').splitlines():
        match = re.fullmatch(r'([0-9a-f]{64})  ([A-Za-z0-9_.-]+)', line)
        if not match or match.group(2) in values:
            raise ValueError(f'Invalid or duplicate SHA256SUMS line: {line!r}')
        values[match.group(2)] = match.group(1)
    if set(values) != archive_names:
        raise ValueError(f'Unexpected Release archives in checksum manifest: {sorted(values)}')
    for name, sha in values.items():
        file = folder / name
        if not file.is_file() or digest(file) != sha:
            raise ValueError(f'Release archive SHA256 mismatch or missing: {name}')
    return values


def update(tag: str, folder: Path) -> str:
    match = TAG.fullmatch(tag)
    if not match:
        raise ValueError('Expected numeric tag vMAJOR.MINOR[.PATCH]')
    version = match.group(1)
    manifest = validate_manifest(folder, version)
    planned = {}
    for kind in ('rogue-mac', 'rogue-gui'):
        path = ROOT / f'{kind}.rb'
        candidate_path = folder / f'{kind}.rb'
        if not path.is_file() or not candidate_path.is_file():
            raise ValueError(f'Missing source or published candidate for {kind}')
        current = path.read_text(encoding='utf-8')
        proposed = candidate_path.read_text(encoding='utf-8')
        current_version = formula_version(current)
        if version_key(current_version) > version_key(version):
            print(f'Skipping outdated publication {tag}: {kind} already at {current_version}')
            return 'skip'
        asset = f'rogue-mac-{version}.tar.gz' if kind == 'rogue-mac' else f'rogue-gui-{version}-src.tar.gz'
        expected = render(current, kind, version, manifest[asset])
        if proposed != expected:
            raise ValueError(f'{kind} candidate differs from the trusted Formula template beyond version/url/hash/test')
        # A Formula template may already carry this yet-to-be-published version
        # but an older locally prepared archive hash. Accept ONLY the four
        # controlled fields changed by render(), never arbitrary Ruby edits.
        # The Release tag itself is immutable and checked by the publishing job.
        planned[path] = expected
    changed = [str(p.relative_to(ROOT)) for p, value in planned.items()
               if p.read_text(encoding='utf-8') != value]
    for path, value in planned.items():
        if str(path.relative_to(ROOT)) in changed:
            path.write_text(value, encoding='utf-8')
    print('Formula update:', ', '.join(changed) if changed else 'no change needed')
    return 'changed' if changed else 'unchanged'


if __name__ == '__main__':
    if len(sys.argv) != 3:
        raise SystemExit('Usage: update-formulas-after-publish.py vVERSION ASSETS_DIRECTORY')
    try:
        update(sys.argv[1], Path(sys.argv[2]).resolve())
    except (OSError, ValueError, UnicodeError) as exc:
        raise SystemExit(f'Published release Formula update refused: {exc}') from exc
