#!/usr/bin/env python3
"""Read/change the sole app version, preserving the exact Info.plist formatting.

Also verify that a local Info.plist differs from HEAD *only* in its version.
Designed to be used with macOS's system Python; no external dependencies.
"""
import os
import plistlib
import re
import stat
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PLIST = ROOT / 'gui/Info.plist'
KEY = 'CFBundleShortVersionString'
VERSION = re.compile(r'(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*))?\Z')
KEY_PATTERN = re.compile(r'(<key>CFBundleShortVersionString</key>\s*<string>)([^<]*)(</string>)')


def error(message):
    raise SystemExit(f'アプリ版数の検証に失敗しました: {message}')


def parsed_version(data):
    try:
        info = plistlib.loads(data)
    except (ValueError, plistlib.InvalidFileException) as exc:
        error(f'Info.plistの形式が不正です: {exc}')
    value = info.get(KEY)
    if not isinstance(value, str) or not VERSION.fullmatch(value):
        error(f'{KEY}の値が不正です: {value!r}')
    return value


def replace_version(data, version):
    if not VERSION.fullmatch(version):
        error('版数は 0.69 や 0.69.1 の形式で指定してください（先頭の不要な0は不可）。')
    old = parsed_version(data)
    try:
        text = data.decode('utf-8')
    except UnicodeDecodeError:
        error('Info.plistはUTF-8のXMLである必要があります。')
    updated, count = KEY_PATTERN.subn(lambda m: m.group(1) + version + m.group(3), text)
    if count != 1:
        error(f'{KEY}が1か所に特定できません（{count}か所）。')
    result = updated.encode('utf-8')
    if parsed_version(result) != version:
        error('変更後のInfo.plistを正しく解析できません。')
    return old, result


def main():
    args = sys.argv[1:]
    if args == ['--get']:
        print(parsed_version(PLIST.read_bytes()))
    elif len(args) == 2 and args[0] == '--set':
        desired = args[1]
        current = PLIST.read_bytes()
        old, changed = replace_version(current, desired)
        if changed == current:
            print(f'アプリバージョンは変更なし: {old}')
            return
        fd, name = tempfile.mkstemp(prefix='.Info.plist.', dir=str(PLIST.parent))
        try:
            with os.fdopen(fd, 'wb') as output:
                output.write(changed)
            os.chmod(name, stat.S_IMODE(PLIST.stat().st_mode))
            os.replace(name, PLIST)
        finally:
            if os.path.exists(name):
                os.unlink(name)
        print(f'アプリバージョン: {old} → {desired} （gui/Info.plist を更新）')
    elif args == ['--verify-version-only-from-stdin']:
        head = sys.stdin.buffer.read()
        local = PLIST.read_bytes()
        old_version = parsed_version(head)
        local_version = parsed_version(local)
        _, normalized = replace_version(local, old_version)
        if normalized != head:
            error('gui/Info.plistにバージョン番号以外の差分があります。手動で確認・コミットしてください。')
        print(f'Info.plistの変更は版数のみ: {old_version} → {local_version}')
    else:
        error('usage: version-plist.py --get | --set VERSION | --verify-version-only-from-stdin')


if __name__ == '__main__':
    main()
