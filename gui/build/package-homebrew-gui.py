#!/usr/bin/env python3
"""Package the locally compiled Homebrew GUI *sources* for a matching Release.

The target Mac executes build-gui.sh when Homebrew installs rogue-gui; this
archive intentionally does NOT contain an already built Rogue.app or game bins.
Archive entries are an explicit allowlist, never a tar of the repository root.
"""
from __future__ import annotations

import gzip
import hashlib
import io
import plistlib
import re
import sys
import tarfile
from pathlib import Path
from zipfile import ZipFile
from unicodedata import normalize

ROOT = Path(__file__).resolve().parents[2]
ALLOWED = (
    'gui/Rogue_for_macOS.applescript', 'gui/Info.plist', 'gui/Assets.car',
    'gui/image_light.png', 'gui/image_dark.png',
    'gui/build/binaries.txt',
    'gui/homebrew/README.md', 'gui/homebrew/build-gui.sh',
    'gui/homebrew/rogue-gui', 'gui/homebrew/verify-gui.sh',
)
VERSION = re.compile(r'(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*))?\Z')


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def files() -> list[str]:
    docs = []
    for path in sorted((ROOT / 'gui/docs').rglob('*')):
        if path.is_symlink():
            raise ValueError(f'Symlink forbidden inside GUI documentation: {path}')
        if path.is_file():
            relative = path.relative_to(ROOT).as_posix()
            if path.name.startswith('.') or path.name.startswith('._'):
                raise ValueError(f'Unexpected hidden documentation file: {relative}')
            docs.append(relative)
    if not docs or not any(x.endswith('gui/docs/LICENSE/NOTICE.txt') for x in docs):
        raise ValueError('Homebrew GUI licenses are missing')
    paths = sorted(set(ALLOWED + tuple(docs)))
    for relative in paths:
        path = ROOT / relative
        if not path.is_file() or path.is_symlink() or path.stat().st_size <= 0:
            raise ValueError(f'Missing, empty or symlinked GUI source: {relative}')
    return paths


def zip_name(item) -> str:
    name = item.filename
    if not (item.flag_bits & 0x800):
        try:
            name = name.encode('cp437').decode('utf-8')
        except UnicodeError:
            pass
    return normalize('NFC', name)


def validate_gui_zip(gui_zip: Path, version: str, paths: list[str]) -> None:
    if not gui_zip.is_file():
        raise ValueError(f'GUI ZIP missing: {gui_zip}')
    with ZipFile(gui_zip) as archive:
        failed = archive.testzip()
        if failed:
            raise ValueError(f'Corrupt GUI ZIP: {failed}')
        names = {}
        for member in archive.infolist():
            name = zip_name(member)
            if name in names:
                raise ValueError(f'Duplicate normalized GUI ZIP path: {name}')
            names[name] = member
        info = plistlib.loads(archive.read(names['Rogue.app/Contents/Info.plist']))
        if info.get('CFBundleShortVersionString') != version:
            raise ValueError('GUI ZIP version differs from Homebrew source version')
        for relative in paths:
            # gui/docs/LICENSE and the two HTML documents are copied outside
            # the standalone app. gui/docs/README.md is only build documentation.
            if not relative.startswith('gui/docs/') or relative == 'gui/docs/README.md':
                continue
            # ZIP entries are keyed by NFC in zip_name(), but macOS may
            # expose the on-disk Japanese directory as decomposed NFD.
            # Normalize the lookup too; compare file BYTES without alteration.
            archive_name = normalize('NFC', relative.removeprefix('gui/docs/'))
            member = names.get(archive_name)
            if member is None:
                raise ValueError(f'Standalone GUI ZIP document missing: {relative}')
            if archive.read(member) != (ROOT / relative).read_bytes():
                raise ValueError(f'Standalone GUI ZIP document content differs: {relative}')
        for source, bundled in (
            ('gui/Assets.car', 'Rogue.app/Contents/Resources/Assets.car'),
            ('gui/image_light.png', 'Rogue.app/Contents/Resources/image_light.png'),
            ('gui/image_dark.png', 'Rogue.app/Contents/Resources/image_dark.png'),
        ):
            member = names.get(bundled)
            if member is None or archive.read(member) != (ROOT / source).read_bytes():
                raise ValueError(f'Standalone GUI asset differs: {source}')


def create(gui_zip: Path, archive_path: Path, version: str) -> str:
    if not VERSION.fullmatch(version):
        raise ValueError(f'Invalid release version: {version}')
    info = plistlib.loads((ROOT / 'gui/Info.plist').read_bytes())
    if info.get('CFBundleShortVersionString') != version:
        raise ValueError('Info.plist version changed since Stage 3')
    paths = files()
    validate_gui_zip(gui_zip, version, paths)
    archive_path.parent.mkdir(parents=True, exist_ok=True)
    if archive_path.exists():
        raise ValueError(f'Will not overwrite an existing source archive: {archive_path}')
    prefix = f'rogue-gui-{version}/'
    # Deterministic timestamps and IDs; validate every member as regular bytes.
    with archive_path.open('wb') as raw:
        with gzip.GzipFile(filename='', fileobj=raw, mode='wb', mtime=0) as gz:
            with tarfile.open(fileobj=gz, mode='w', format=tarfile.PAX_FORMAT) as archive:
                for relative in paths:
                    path = ROOT / relative
                    data = path.read_bytes()
                    member = tarfile.TarInfo(prefix + relative)
                    member.size = len(data)
                    member.uid = member.gid = 0
                    member.uname = member.gname = ''
                    member.mtime = 0
                    member.mode = 0o755 if relative in (
                        'gui/homebrew/build-gui.sh', 'gui/homebrew/verify-gui.sh',
                        'gui/homebrew/rogue-gui',
                    ) else 0o644
                    archive.addfile(member, io.BytesIO(data))
    check(archive_path, version)
    return sha256(archive_path.read_bytes())


def check(archive_path: Path, version: str) -> None:
    desired = set(files())
    prefix = f'rogue-gui-{version}/'
    seen = set()
    with tarfile.open(archive_path, 'r:gz') as archive:
        for member in archive:
            if not member.isfile() or not member.name.startswith(prefix):
                raise ValueError(f'Unexpected member in Homebrew source archive: {member.name}')
            relative = member.name[len(prefix):]
            if relative in seen or relative not in desired:
                raise ValueError(f'Duplicate or unknown Homebrew GUI member: {relative}')
            seen.add(relative)
            stream = archive.extractfile(member)
            if stream is None or stream.read() != (ROOT / relative).read_bytes():
                raise ValueError(f'Homebrew GUI source not identical to local file: {relative}')
    if seen != desired:
        raise ValueError(f'Missing Homebrew source files: {sorted(desired - seen)}')


if __name__ == '__main__':
    args = sys.argv[1:]
    verify_only = bool(args and args[0] == '--verify')
    if verify_only:
        args = args[1:]
    if len(args) != 3:
        raise SystemExit('Usage: package-homebrew-gui.py [--verify] GUI_ZIP OUTPUT_TAR_GZ VERSION')
    try:
        zip_path, archive_path, version = Path(args[0]), Path(args[1]), args[2]
        if verify_only:
            paths = files()
            validate_gui_zip(zip_path, version, paths)
            check(archive_path, version)
            value = sha256(archive_path.read_bytes())
        else:
            value = create(zip_path, archive_path, version)
        print(f'Homebrew GUI archive OK: {archive_path} sha256={value}')
    except (ValueError, OSError, KeyError, tarfile.TarError) as exc:
        raise SystemExit(f'Homebrew GUI archive error: {exc}') from exc
