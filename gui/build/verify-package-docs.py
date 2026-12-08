#!/usr/bin/env python3
"""Verify that the GUI release ZIP carries exact copies of published GUI documents.

Usage: python3 gui/build/verify-package-docs.py GUI_ZIP
Works on Linux/macOS; no native app binaries required for this check.
"""
import sys
from pathlib import Path
from unicodedata import normalize
from zipfile import BadZipFile, ZipFile

DOCUMENTS = (
    '始めにお読みください.html',
    '運命の洞窟への案内書.html',
    'LICENSE/NOTICE.txt',
    'LICENSE/rogue5.4.5/LICENSE.TXT',
    'LICENSE/ローグ・クローン２ 日本語版１.３/README.doc.txt',
)


def normalized_zip_name(item):
    """Recover unflagged UTF-8 ZIP names (as emitted by some macOS tools).

    ZIP filenames without the UTF-8 flag are decoded as CP437 by Python's
    zipfile module. Some macOS ZIP creators nevertheless store UTF-8 bytes.
    Reversing CP437 and decoding as UTF-8 recovers the intended name. Leave
    genuinely CP437-encoded filenames unchanged if UTF-8 decoding fails.
    """
    name = item.filename
    if not (item.flag_bits & 0x800):
        try:
            name = name.encode('cp437').decode('utf-8')
        except UnicodeError:
            pass
    return normalize('NFC', name)


def describe_document_names(available):
    """Show ZIP filenames for diagnosing unexpected/misencoded paths."""
    candidates = [
        f'{item.filename!r} (normalized: {name!r})'
        for name, item in available.items()
        if item.filename.lower().endswith(('.html', '.txt'))
    ]
    if not candidates:
        return 'none'
    limit = 12
    suffix = f', ... ({len(candidates) - limit} more)' if len(candidates) > limit else ''
    return ', '.join(candidates[:limit]) + suffix


def main() -> int:
    if len(sys.argv) != 2:
        raise SystemExit('usage: verify-package-docs.py GUI_ZIP')
    package = Path(sys.argv[1])
    source = Path(__file__).resolve().parent.parent / 'docs'
    try:
        with ZipFile(package) as z:
            failed = z.testzip()
            if failed is not None:
                raise ValueError(f'corrupted ZIP member: {failed}')
            # Recover unflagged UTF-8 names, normalize HFS+ decomposed names,
            # and reject duplicates after either normalization.
            available = {}
            for item in z.infolist():
                key = normalized_zip_name(item)
                if key in available:
                    raise ValueError(
                        f'duplicate path in GUI ZIP: {key!r} '
                        f'(members: {available[key].filename!r}, {item.filename!r})'
                    )
                available[key] = item
            for name in DOCUMENTS:
                expected = (source / name).read_bytes()
                member = available.get(normalize('NFC', name))
                if member is None:
                    raise ValueError(
                        f'GUI document missing: {name}; '
                        f'ZIP document names: {describe_document_names(available)}'
                    )
                # Pass ZipInfo, not a decoded string: the archive entry may
                # have originally been stored with a mislabelled encoding.
                actual = z.read(member)
                if not actual or actual != expected:
                    raise ValueError(f'GUI document empty or different from source: {name}')
            if 'Rogue.app/Contents/Info.plist' not in available:
                raise ValueError('Rogue.app/Contents/Info.plist is missing')
    except (BadZipFile, KeyError, ValueError, FileNotFoundError) as exc:
        raise SystemExit(f'GUI package documentation check failed: {exc}') from exc
    print('GUI release ZIP: 5 documentation files verified against gui/docs/')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
