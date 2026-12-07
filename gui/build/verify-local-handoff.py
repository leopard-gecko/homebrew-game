#!/usr/bin/env python3
"""Verify 2 native Rogue tar.gz archives and the matching CUI tar.gz.

Runs on Linux and macOS without building an app. All three artifacts must
come from the SAME GitHub workflow run; source-commits.tsv is checked against
both CPU builds and the pinned manifest in this exact repository commit.

Usage: python3 gui/build/verify-local-handoff.py ARM_TAR INTEL_TAR CUI_TAR OUTPUT_DIR
"""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import sys
import tarfile

ROOT = Path(__file__).resolve().parents[2]
GAME_BINS = tuple(x.strip() for x in (ROOT/'gui/build/binaries.txt').read_text(encoding='utf-8').splitlines()
                  if x.strip() and not x.lstrip().startswith('#'))
CUI_FILES = {'rogue-mac', 'rogue-crt-tab.applescript', 'README_rogue-mac.md', 'README_rogue-mac_ja.md'}


def die(message: str):
    raise SystemExit('Local handoff check failed: ' + message)


def digest(path: Path) -> str:
    hasher = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            hasher.update(chunk)
    return hasher.hexdigest()


def inspect_tar(path: Path) -> tuple[tarfile.TarFile, dict]:
    try:
        archive = tarfile.open(path, 'r:gz')
        entries = {}
        for member in archive.getmembers():
            name = member.name.removeprefix('./')
            if not name or (name == '.' and member.isdir()):
                continue
            if not member.isfile() or name in entries or '/' in name or name in ('.', '..'):
                die(f'{path.name}: unsafe or repeated tar entry {member.name!r}')
            entries[name] = member
        return archive, entries
    except (tarfile.TarError, OSError) as ex:
        die(f'{path.name}: unreadable archive ({ex})')


def read_member(tar: tarfile.TarFile, member: tarfile.TarInfo) -> bytes:
    fp = tar.extractfile(member)
    if fp is None:
        die(f'unable to read {member.name}')
    return fp.read()


def check_native(path: Path, expected_sources: dict, arch: str) -> None:
    archive, entries = inspect_tar(path)
    try:
        if set(entries) != set(GAME_BINS) | {'source-commits.tsv'}:
            die(f'{arch} archive does not contain exactly the ten game binaries and source-commits.tsv')
        if any(entries[game].mode & 0o111 == 0 for game in GAME_BINS):
            die(f'{arch} archive lacks executable file permissions')
        lines = read_member(archive, entries['source-commits.tsv']).decode('utf-8').splitlines()
        found = {}
        for line in lines:
            columns = line.split('\t')
            if len(columns) != 3 or columns[0] in found:
                die(f'{arch}: unexpected source-commits.tsv structure')
            key, repo, sha = columns
            found[key] = {'repository': repo, 'commit': sha}
        if found != expected_sources:
            die(f'{arch}: pinned source commits differ from gui/build/sources.json')
    finally:
        archive.close()


def check_cui(path: Path, version: str) -> None:
    archive, entries = inspect_tar(path)
    try:
        if set(entries) != CUI_FILES:
            die(f'CUI archive file list differs: {sorted(entries)}')
        if entries['rogue-mac'].mode & 0o111 == 0:
            die('CUI launcher is not executable')
        script = read_member(archive, entries['rogue-mac']).decode('utf-8')
        if re.search(r'^VERSION=' + re.escape(version) + r'$', script, re.MULTILINE) is None:
            die('CUI version differs from gui/Info.plist')
        if len(re.findall(r'^VERSION=', script, re.MULTILINE)) != 1 or 'Rogue for macOS' not in script:
            die('unexpected CUI launcher contents')
    finally:
        archive.close()


def main():
    if len(sys.argv) != 5:
        die('usage: verify-local-handoff.py ARM_TAR INTEL_TAR CUI_TAR OUTPUT_DIR')
    arm, intel, cui, out = (Path(x) for x in sys.argv[1:])
    for archive in (arm, intel, cui):
        if not archive.is_file() or not archive.stat().st_size:
            die(f'missing input file: {archive}')
    version = plistlib.loads((ROOT/'gui/Info.plist').read_bytes())['CFBundleShortVersionString']
    if not re.fullmatch(r'(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*))?', version):
        die('invalid project version')
    names = ('rogue-macos-arm64.tar.gz', 'rogue-macos-x86_64.tar.gz', f'rogue-mac-{version}.tar.gz')
    if [x.name for x in (arm, intel, cui)] != list(names):
        die('input archive names/version mismatch')
    data = json.loads((ROOT/'gui/build/sources.json').read_text(encoding='utf-8'))
    if data.get('schema') != 1 or not isinstance(data.get('sources'), dict):
        die('unsupported source manifest')
    expected_sources = data['sources']
    check_native(arm, expected_sources, 'arm64')
    check_native(intel, expected_sources, 'x86_64')
    check_cui(cui, version)
    if out.exists() and any(out.iterdir()):
        die(f'output directory is not empty: {out}')
    out.mkdir(parents=True, exist_ok=True)
    checksums = {p.name: digest(p) for p in (arm, intel, cui)}
    (out/'SHA256SUMS').write_text(''.join(f'{checksums[name]}  {name}\n' for name in names), encoding='utf-8')
    sha = os.environ.get('GITHUB_SHA', '')
    if sha and not re.fullmatch('[0-9a-f]{40}', sha):
        die('invalid GITHUB_SHA')
    metadata = {
        'project': 'Rogue for macOS',
        'version': version,
        'source_commit': sha,
        'source_repositories': expected_sources,
        'artifacts': [
            {'name': label, 'file': path.name, 'sha256': checksums[path.name]}
            for label, path in [('rogue-native-arm64', arm), ('rogue-native-x86_64', intel), ('rogue-cui-source', cui)]
        ],
        'note': 'Mac-side merging, app compilation, signing and GUI/CUI validation are NOT performed by this workflow.',
    }
    (out/'handoff.json').write_text(json.dumps(metadata, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'Local Mac handoff validated: Rogue for macOS {version}')
    for name in names:
        print(f'  {name} SHA256 {checksums[name]}')
    print('GitHub did NOT build or sign a Rogue.app.')


if __name__ == '__main__':
    main()
