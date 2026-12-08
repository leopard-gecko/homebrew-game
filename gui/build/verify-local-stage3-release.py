#!/usr/bin/env python3
"""Offline release gate for one completed, locally built Stage 3 directory.

Usage: python3 gui/build/verify-local-stage3-release.py STAGE3_DIRECTORY
No GitHub API, network, app rebuild, or release modifications are performed.
The macOS script additionally verifies the extracted app's code signature.
"""
from __future__ import annotations

import hashlib
import plistlib
import re
import subprocess
import sys
import tarfile
from pathlib import Path
from unicodedata import normalize
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[2]
DOCS = ROOT / 'gui/docs'
BINS = tuple(line.strip() for line in (ROOT / 'gui/build/binaries.txt').read_text().splitlines()
             if line.strip() and not line.startswith('#'))
CUI_FILES = ('rogue-mac', 'rogue-crt-tab.applescript', 'README_rogue-mac.md', 'README_rogue-mac_ja.md')
NAME_PATTERN = re.compile(r'Local_Stage3_\d{8}_\d{6}(?:_\d+)?')
VERSION_PATTERN = re.compile(r'(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)(?:\.(?:0|[1-9]\d*))?')


def fail(message: str) -> None:
    raise ValueError(message)


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open('rb') as f:
        for part in iter(lambda: f.read(1024 * 1024), b''):
            h.update(part)
    return h.hexdigest()


def zip_name(member) -> str:
    # Some macOS-created ZIP archives store UTF-8 names without bit 11.
    name = member.filename
    if not (member.flag_bits & 0x800):
        try:
            name = name.encode('cp437').decode('utf-8')
        except UnicodeError:
            pass
    return normalize('NFC', name)


def checked_manifest(path: Path, expected: set[str]) -> dict[str, str]:
    if not path.is_file():
        fail(f'checksum file missing: {path}')
    result = {}
    for line in path.read_text(encoding='utf-8').splitlines():
        match = re.fullmatch(r'([a-f0-9]{64})  ([A-Za-z0-9_.-]+)', line)
        if not match or match.group(2) in result:
            fail(f'invalid/duplicate SHA256SUMS entry: {line!r}')
        result[match.group(2)] = match.group(1)
    if set(result) != expected:
        fail(f'expected checksum files {sorted(expected)}, got {sorted(result)}')
    for name, expected_hash in result.items():
        actual = path.parent / name
        if not actual.is_file() or not actual.stat().st_size or sha256(actual) != expected_hash:
            fail(f'file is missing, empty or has wrong SHA256: {actual}')
    return result


def validate_gui(zip_path: Path, version: str) -> int:
    with ZipFile(zip_path) as archive:
        corrupt = archive.testzip()
        if corrupt:
            fail(f'corrupt GUI ZIP entry: {corrupt}')
        names = {}
        for member in archive.infolist():
            name = zip_name(member)
            if name in names:
                fail(f'duplicate normalized GUI ZIP path: {name!r}')
            names[name] = member
        plist_key = 'Rogue.app/Contents/Info.plist'
        if plist_key not in names:
            fail('GUI ZIP does not contain Rogue.app/Contents/Info.plist')
        plist = plistlib.loads(archive.read(names[plist_key]))
        if plist.get('CFBundleShortVersionString') != version or plist.get('CFBundleName') != 'Rogue for macOS':
            fail('GUI application name or version does not match gui/Info.plist')
        for name in ('Rogue.app/Contents/MacOS/applet',) + tuple(
                f'Rogue.app/Contents/MacOS/bin/{name}' for name in BINS):
            if name not in names or not archive.read(names[name]):
                fail(f'GUI ZIP executable missing or empty: {name}')
        # Match what package-app.sh actually copies into the ZIP: the two
        # top-level HTML manuals and the entire LICENSE/ tree.  gui/docs/README.md
        # describes the repository layout and is NOT a distributed document.
        manuals = [DOCS / name for name in (
            '始めにお読みください.html', '運命の洞窟への案内書.html')]
        licenses = DOCS / 'LICENSE'
        if any(not manual.is_file() for manual in manuals) or not licenses.is_dir():
            fail('GUI source manuals or LICENSE directory are missing')
        files = manuals + sorted(p for p in licenses.rglob('*') if p.is_file())
        if len(files) < 15:
            fail('GUI source documentation directory looks incomplete')
        for source in files:
            name = normalize('NFC', str(source.relative_to(DOCS)))
            if name not in names:
                fail(f'GUI ZIP document missing: {name}')
            if archive.read(names[name]) != source.read_bytes():
                fail(f'GUI ZIP document differs from source: {name}')
        return len(files)


def validate_cui(path: Path, version: str) -> None:
    with tarfile.open(path, mode='r:gz') as tar:
        # macOS bsdtar may add AppleDouble (._filename) entries for xattrs.
        # macOS `tar -tzf` hides these, while Python's tarfile exposes them.
        # Require precisely the four real CUI files; tolerate ONLY genuine
        # AppleDouble metadata belonging to one of those four files.
        names = {}
        metadata = set()
        for entry in tar.getmembers():
            name = entry.name.removeprefix('./')
            if name in CUI_FILES:
                if name in names or not entry.isfile():
                    fail(f'CUI tar.gz has a duplicate or nonregular file: {name}')
                names[name] = entry
            elif name.startswith('._') and name[2:] in CUI_FILES:
                if name in metadata or not entry.isfile() or entry.size > 8 * 1024 * 1024:
                    fail(f'CUI tar.gz has invalid AppleDouble metadata: {name}')
                stream = tar.extractfile(entry)
                if stream is None or stream.read(4) != b'\x00\x05\x16\x07':
                    fail(f'CUI tar.gz has malformed AppleDouble metadata: {name}')
                metadata.add(name)
            else:
                fail(f'CUI tar.gz contains an unexpected member: {entry.name!r}')
        if set(names) != set(CUI_FILES):
            fail(f'CUI tar.gz requires exactly four payload files; found: {sorted(names)}')
        if metadata:
            print(f'CUI: accepted {len(metadata)} macOS AppleDouble metadata entries '
                  '(the four payload files remain subject to exact-byte checks).')
        src = (ROOT / 'rogue-mac').read_text(encoding='utf-8')
        marker = r'(?ms)^# ROGUE_FOR_MACOS_VERSION_BEGIN\n.*?^# ROGUE_FOR_MACOS_VERSION_END$'
        expected, changed = re.subn(marker,
            f'# ROGUE_FOR_MACOS_VERSION_BEGIN\nVERSION={version}\n# ROGUE_FOR_MACOS_VERSION_END', src)
        if changed != 1:
            fail('CUI source version markers are missing or duplicated')
        for name in CUI_FILES:
            stream = tar.extractfile(names[name])
            if stream is None:
                fail(f'cannot open CUI archive member: {name}')
            actual = stream.read()
            reference = (expected.encode('utf-8') if name == 'rogue-mac'
                         else (ROOT / name).read_bytes())
            if actual != reference:
                fail(f'CUI file differs from the current source: {name}')
        if not (names['rogue-mac'].mode & 0o111):
            fail('rogue-mac has lost its executable permission')


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit('Usage: verify-local-stage3-release.py STAGE3_DIRECTORY')
    build = Path(sys.argv[1]).expanduser().resolve()
    if not build.is_dir() or not NAME_PATTERN.fullmatch(build.name):
        fail('Expected a Local_Stage3_YYYYMMDD_HHMMSS directory')
    info = plistlib.loads((ROOT / 'gui/Info.plist').read_bytes())
    version = info.get('CFBundleShortVersionString')
    if not isinstance(version, str) or not VERSION_PATTERN.fullmatch(version):
        fail('Invalid version in gui/Info.plist')
    for log in (build / 'build.log', build / 'stage1/build.log', build / 'stage2/build.log'):
        if not log.is_file() or not log.stat().st_size:
            fail(f'Missing build log: {log}')
    if '第3段階 完了' not in (build / 'build.log').read_text(encoding='utf-8', errors='replace'):
        fail('Stage 3 build.log does not contain the final success marker')
    if '第2段階 完了' not in (build / 'stage2/build.log').read_text(encoding='utf-8', errors='replace'):
        fail('Stage 2 build.log does not contain the final success marker')
    dist = build / 'stage2/dist'
    gui = dist / 'Rogue_for_macOS_Universal.zip'
    cui = dist / f'rogue-mac-{version}.tar.gz'
    checked_manifest(dist / 'SHA256SUMS', {gui.name, cui.name})
    n_docs = validate_gui(gui, version)
    validate_cui(cui, version)
    source_zip_check = ROOT / 'gui/build/verify-package-docs.py'
    subprocess.run([sys.executable, str(source_zip_check), str(gui)], check=True)
    print(f'Local Stage 3 release inputs OK: Rogue for macOS {version}')
    print('GUI ZIP and CUI tar.gz: SHA256, names, version and source contents match.')
    print(f'GUI ZIP: {n_docs} source documentation files match exactly.')
    print('Note: macOS code-signature verification is performed separately.')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, KeyError, TypeError, tarfile.TarError, subprocess.CalledProcessError) as exc:
        raise SystemExit(f'Local Stage 3 release check failed: {exc}') from exc
