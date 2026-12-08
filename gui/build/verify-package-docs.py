#!/usr/bin/env python3
"""Verify that the GUI release ZIP carries exact copies of all published GUI documents.

Usage: python3 gui/build/verify-package-docs.py GUI_ZIP
Works on Linux/macOS; no native app binaries required for this check.
"""
import sys
from pathlib import Path
from zipfile import ZipFile, BadZipFile
from unicodedata import normalize

DOCUMENTS = (
    '始めにお読みください.html',
    '運命の洞窟への案内書.html',
    'LICENSE/NOTICE.txt',
    'LICENSE/rogue5.4.5/LICENSE.TXT',
    'LICENSE/ローグ・クローン２ 日本語版１.３/README.doc.txt',
)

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
            # macOS archives may use decomposed Unicode names. Match via NFC
            # while refusing duplicate normalized paths.
            available = {}
            for item in z.namelist():
                key = normalize('NFC', item)
                if key in available:
                    raise ValueError(f'duplicate path in GUI ZIP: {key}')
                available[key] = item
            for name in DOCUMENTS:
                expected = (source / name).read_bytes()
                member = available.get(normalize('NFC', name))
                if member is None:
                    raise ValueError(f'GUI document missing: {name}')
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
