#!/usr/bin/env python3
"""Automatically pin the ten Rogue sources to their latest published releases.

Only public, published, non-prerelease releases are eligible. The *tag's commit*
(not target_commitish/main) becomes the pin; an annotated tag is peeled. LICENSE bytes at that same SHA are copied into the GUI distribution docs,
except for JEC distribution sequence numbers in selected title lines.
Game guides are intentionally not rewritten: a manual-review list is printed.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = Path('gui/build/sources.json')
LEGAL_README = Path('gui/docs/LICENSE/README.md')
# Key order matches the two launcher menus / sources.json.
SOURCES = {
    '54': ('5.4 JEC', 'leopard-gecko/rogue_5.4_jec', 'LICENSE.TXT', 'rogue5.4/LICENSE.TXT'),
    'c3': ('Clone III JEC', 'leopard-gecko/rogue_clone_iii_jec', 'LICENSE.txt', 'rogue-clone-iii/LICENSE.txt'),
    'dos': ('DOS Tribute', 'leopard-gecko/rogue_dos_tribute', 'LICENSE.TXT', 'rogue-dos-tribute/LICENSE.TXT'),
    '52': ('5.2 JEC', 'leopard-gecko/rogue_5.2_jec', 'LICENSE.TXT', 'rogue5.2/LICENSE.TXT'),
    '53': ('5.3 JEC', 'leopard-gecko/rogue_5.3_jec', 'LICENSE', 'rogue5.3/LICENSE'),
    '36': ('3.6 JEC', 'leopard-gecko/rogue_3.6_jec', 'LICENSE.txt', 'rogue3.6/LICENSE.txt'),
    '34': ('3.4 JEC', 'leopard-gecko/rogue_3.4_jec', 'LICENSE', 'rogue3.4/LICENSE'),
    'c2': ('Clone II JEC', 'leopard-gecko/rogue_clone_ii_jec', 'LICENSE.txt', 'rogue-clone-ii/LICENSE.txt'),
    'c2j': ('クローン２日本語版', 'leopard-gecko/rogue_clone_ii_j_1.3', 'LICENSE.txt', 'ローグ・クローン２ 日本語版１.３/LICENSE.txt'),
    'he': ('Hybrid Edition', 'leopard-gecko/rogue_hybrid_edition', 'LICENSE.TXT', 'rogue-hybrid-edition/LICENSE.TXT'),
}
HTTP_TIMEOUT = 15
GIT_TIMEOUT = 30


def fail(message: str) -> None:
    raise ValueError(message)


def fetch(url: str, max_bytes: int) -> bytes:
    headers = {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'Rogue-for-macOS-release-pins',
        'X-GitHub-Api-Version': '2022-11-28',
    }
    token = os.environ.get('GH_TOKEN') or os.environ.get('GITHUB_TOKEN')
    if token and urllib.parse.urlparse(url).hostname == 'api.github.com':
        headers['Authorization'] = f'Bearer {token}'
    request = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(request, timeout=HTTP_TIMEOUT) as response:
        data = response.read(max_bytes + 1)
    if len(data) > max_bytes:
        fail(f'取得内容が大きすぎます: {url}')
    return data


def tag_commit(repo: str, tag: str) -> str:
    if not re.fullmatch(r'v[0-9]+(?:\.[0-9]+)*', tag):
        fail(f'{repo}: 不正なReleaseタグ: {tag}')
    url = f'https://github.com/{repo}.git'
    env = os.environ.copy()
    env['GIT_TERMINAL_PROMPT'] = '0'
    result = subprocess.run(
        ['git', 'ls-remote', '--tags', url, f'refs/tags/{tag}', f'refs/tags/{tag}^{{}}'],
        check=True, capture_output=True, text=True, timeout=GIT_TIMEOUT, env=env,
    )
    refs = {}
    for line in result.stdout.splitlines():
        match = re.fullmatch(r'([0-9a-f]{40})\t(refs/tags/[^\s]+)', line)
        if match:
            refs[match.group(2)] = match.group(1)
    # For annotated tags, the peeled ^{} ref is the commit, while the plain
    # ref points to the tag object. For lightweight tags use the plain ref.
    commit = refs.get(f'refs/tags/{tag}^{{}}') or refs.get(f'refs/tags/{tag}')
    if not commit:
        fail(f'{repo}: Releaseタグ {tag} がGit上に見つかりません')
    return commit


def get_latest(key: str, source: dict) -> dict:
    label, repo, _, _ = SOURCES[key]
    url = f'https://api.github.com/repos/{repo}/releases/latest'
    data = json.loads(fetch(url, 256 * 1024).decode('utf-8'))
    if not isinstance(data, dict) or data.get('draft') or data.get('prerelease') or not data.get('published_at'):
        fail(f'{repo}: 公開済みの通常Releaseを確認できません')
    tag = data.get('tag_name')
    if not isinstance(tag, str):
        fail(f'{repo}: Releaseタグが見つかりません')
    commit = tag_commit(repo, tag)
    return {'key': key, 'label': label, 'repo': repo, 'tag': tag,
            'old': source['commit'], 'new': commit, 'published_at': data['published_at']}


def load_manifest() -> tuple[bytes, dict]:
    original = (ROOT / MANIFEST).read_bytes()
    document = json.loads(original.decode('utf-8'))
    if document.get('schema') != 1 or set(document.get('sources', {})) != set(SOURCES):
        fail('sources.json: 固定ソース10件の構成が一致しません')
    for key, (_, repo, _, _) in SOURCES.items():
        item = document['sources'][key]
        if item.get('repository') != repo or not re.fullmatch('[a-f0-9]{40}', item.get('commit', '')):
            fail(f'sources.json: {key} の指定元またはコミットが不正です')
    return original, document


def preflight_git(paths: list[Path]) -> None:
    try:
        toplevel = subprocess.run(['git', '-C', str(ROOT), 'rev-parse', '--show-toplevel'],
                                  capture_output=True, text=True, check=True).stdout.strip()
    except subprocess.CalledProcessError:
        print('Git管理外のZIP展開ソース: 変更は保存しますが、後で手動コミットが必要です。')
        return
    if Path(toplevel).resolve() != ROOT.resolve():
        fail('GitのルートがRogue for macOSのソースディレクトリと一致しません')
    for path in paths:
        rel = path.as_posix()
        tracked = subprocess.run(['git', '-C', str(ROOT), 'ls-files', '--error-unmatch', '--', rel],
                                 capture_output=True)
        if tracked.returncode != 0:
            fail(f'Git未登録のファイルを自動更新できません: {rel}')
        dirty = subprocess.run(['git', '-C', str(ROOT), 'status', '--porcelain', '--', rel],
                               capture_output=True, text=True, check=True)
        if dirty.stdout.strip():
            fail(f'未コミット・ステージ済みの変更を上書きしません: {rel}')


def omit_distribution_number(key: str, body: bytes) -> bytes:
    """Remove only JEC release counters from selected license title lines.

    Original attribution, redistribution requirements and disclaimer text
    must remain intact, including its original line-ending style.
    """
    if key == 'c3':
        return re.sub(rb'(?m)^(Rogue Clone III JEC) [0-9]+(?=\r?$)', rb'\1', body, count=1)
    if key == 'dos':
        return re.sub(rb'(?m)^(Rogue DOS Tribute) \(JEC\.[0-9]+\)(?= \xe2\x80\x94 project notes\r?$)',
                      rb'\1', body, count=1)
    if key == 'he':
        body = re.sub(rb'(?m)^(ROGUE HYBRID EDITION) [0-9]+(?=: ADDITIONAL NOTICES AND ACKNOWLEDGMENTS\r?$)',
                      rb'\1', body, count=1)
        title = ' 追加・変更部分のライセンスと謝辞'.encode('utf-8')
        return re.sub(rb'(?m)^(Rogue Hybrid Edition) [0-9]+(?=' + re.escape(title) + rb'\r?$)',
                      rb'\1', body, count=1)
    return body


def plan_changes(original: bytes, updates: list[dict]) -> dict[Path, bytes]:
    # Prepare every file in memory before touching the working tree.
    changes: dict[Path, bytes] = {}
    text = original.decode('utf-8')
    legal = (ROOT / LEGAL_README).read_text(encoding='utf-8')
    for item in updates:
        key, old, new = item['key'], item['old'], item['new']
        label, repo, source_license, local_license = SOURCES[key]
        url = f'https://raw.githubusercontent.com/{repo}/{new}/{urllib.parse.quote(source_license)}'
        body = fetch(url, 1024 * 1024)
        if not body or body.lstrip().lower().startswith(b'<!doctype html'):
            fail(f'{label}: LICENSEの取得内容が正しくありません')
        destination = Path('gui/docs/LICENSE') / local_license
        if not (ROOT / destination).is_file():
            fail(f'{label}: 同梱LICENSEが見つかりません: {destination}')
        changes[destination] = omit_distribution_number(key, body)
        # Avoid unrelated formatting changes in the pinned-source manifest.
        needle = f'"commit": "{old}"'
        if text.count(needle) != 1:
            fail(f'{label}: sources.json内の旧コミットが1件ではありません')
        text = text.replace(needle, f'"commit": "{new}"', 1)
        row_pattern = re.compile(r'(?m)^(\|[^\n]*https://github\.com/' + re.escape(repo) + r'\s*\|\s*`)'
                                 + re.escape(old) + r'(`\s*\|[^\n]*$)')
        legal, count = row_pattern.subn(lambda match: match.group(1) + new + match.group(2), legal)
        if count != 1:
            fail(f'{label}: LICENSE/README.mdの固定コミット欄が一致しません')
    # Remove stale creation date if present; the pins are updated independently.
    text = re.sub(r'Pinned source commits for Rogue for macOS Universal binary build \([0-9]{4}-[0-9]{2}-[0-9]{2}\)',
                  'Pinned source commits for Rogue for macOS Universal binary build', text, count=1)
    updated = json.loads(text)
    for item in updates:
        if updated['sources'][item['key']]['commit'] != item['new']:
            fail(f'{item["label"]}: ソース更新結果を検証できません')
    changes[MANIFEST] = text.encode('utf-8')
    changes[LEGAL_README] = legal.encode('utf-8')
    return changes


def write_atomically(path: Path, content: bytes) -> None:
    parent = (ROOT / path).parent
    parent.mkdir(parents=True, exist_ok=True)
    old_mode = (ROOT / path).stat().st_mode & 0o777
    fd, temp = tempfile.mkstemp(prefix='.rogue-update-', dir=parent)
    try:
        os.fchmod(fd, old_mode)
        with os.fdopen(fd, 'wb') as output:
            output.write(content)
            output.flush()
            os.fsync(output.fileno())
        os.replace(temp, ROOT / path)
    finally:
        if os.path.exists(temp):
            os.unlink(temp)


def write_changes(updates: list[dict], changes_path: Path | None) -> list[str]:
    changes = plan_changes((ROOT / MANIFEST).read_bytes(), updates)
    # Check all managed targets, even if a local file already happens to equal
    # the proposed bytes; never accept unrelated dirty/staged legal documents.
    preflight_git(sorted(changes))
    paths = sorted(path for path, content in changes.items() if (ROOT / path).read_bytes() != content)
    backups = {path: (ROOT / path).read_bytes() for path in paths}
    written = []
    try:
        for path in paths:
            write_atomically(path, changes[path])
            written.append(path)
        # Validate manifest and provenance after the updates.
        _, m = load_manifest()
        readme = (ROOT / LEGAL_README).read_text(encoding='utf-8')
        for update in updates:
            label, repo, _, dest = SOURCES[update['key']]
            if m['sources'][update['key']]['commit'] != update['new']:
                fail(f'{label}: コミット更新後の照合に失敗')
            if f'`{update["new"]}`' not in readme:
                fail(f'{label}: ライセンス案内の更新後照合に失敗')
            if not (ROOT / 'gui/docs/LICENSE' / dest).is_file():
                fail(f'{label}: 同梱ライセンスがありません')
    except Exception:
        for path in reversed(written):
            write_atomically(path, backups[path])
        raise
    results = [x.as_posix() for x in paths]
    if changes_path is not None:
        # Keep exact original bytes outside the repository for rollback if any
        # subsequent build stage fails. The report also drives the limited
        # auto-commit and is never added to the distributed application.
        report = {
            'paths': results,
            'updated': updates,
            'backups': {
                path.as_posix(): {
                    'original': base64.b64encode(backups[path]).decode('ascii'),
                    'updated_sha256': hashlib.sha256(changes[path]).hexdigest(),
                }
                for path in paths
            },
        }
        try:
            # Write the rollback report atomically; if creation fails, restore
            # the working tree rather than leave untracked dirty files.
            fd, filename = tempfile.mkstemp(prefix='.rogue-report-', dir=changes_path.parent)
            try:
                with os.fdopen(fd, 'w', encoding='utf-8') as stream:
                    json.dump(report, stream, ensure_ascii=False, indent=2)
                    stream.write('\n')
                    stream.flush()
                    os.fsync(stream.fileno())
                os.replace(filename, changes_path)
            finally:
                if os.path.exists(filename):
                    os.unlink(filename)
        except Exception:
            for path in reversed(paths):
                write_atomically(path, backups[path])
            raise
    return results


def rollback(changes_path: Path) -> None:
    if not changes_path.is_file():
        return
    data = json.loads(changes_path.read_text(encoding='utf-8'))
    allowed = {MANIFEST, LEGAL_README} | {
        Path('gui/docs/LICENSE') / src[3] for src in SOURCES.values()
    }
    names = data.get('paths')
    backups = data.get('backups')
    if (not isinstance(names, list) or len(names) != len(set(names)) or
            not isinstance(backups, dict) or set(names) != set(backups)):
        fail('復旧レポートが不正です')
    pending: dict[Path, bytes] = {}
    # Verify every managed path before writing even one. Never overwrite any
    # file changed since the automatic update (e.g. by an editor).
    for name in names:
        path = Path(name)
        if path not in allowed or path.as_posix() != name or path.is_absolute():
            fail(f'復旧対象に不正なファイルがあります: {name}')
        item = backups[name]
        original = base64.b64decode(item['original'], validate=True)
        current = (ROOT / path).read_bytes()
        if hashlib.sha256(current).hexdigest() != item['updated_sha256']:
            fail(f'ビルド後に変更されたため復旧できません: {name}')
        pending[path] = original
    for path, original in pending.items():
        write_atomically(path, original)
    print(f'固定コミット・LICENSEを元に戻しました: {len(pending)}ファイル')


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--changes-file', type=Path, required=True,
                        help='ビルド作業フォルダ内の更新記録（失敗時の復旧にも利用）')
    parser.add_argument('--rollback', action='store_true',
                        help='ビルド失敗時、今回のソース・LICENSE更新を元に戻す')
    args = parser.parse_args()
    changes_file = args.changes_file
    if not changes_file.is_absolute() or not changes_file.parent.is_dir():
        fail('--changes-fileには既存の作業フォルダ内の絶対パスを指定してください')
    if args.rollback:
        rollback(changes_file)
        return 0
    if changes_file.exists():
        fail('--changes-fileには未使用のパスを指定してください')

    _, manifest = load_manifest()
    print('\n========== 収録ゲーム：公開済みの最新Releaseを取得 ==========', flush=True)
    releases = []
    for key in SOURCES:
        # Any failed Release lookup aborts the entire build; no old-source
        # fallback, and no partial update of sources.json or license docs.
        release = get_latest(key, manifest['sources'][key])
        releases.append(release)
        print(f"{release['label']:<22} {release['tag']}  ({release['new'][:12]})", flush=True)

    updates = [release for release in releases if release['old'] != release['new']]
    if not updates:
        print('10種類すべて最新公開Releaseを使用します（変更ファイルなし）。')
        return 0
    paths = write_changes(updates, changes_file)
    print(f'最新Releaseへの固定コミット・LICENSE更新: {len(updates)}種類、{len(paths)}ファイル')
    print('案内書は自動変更しません。次の版の記載・再配布条件を公開前に確認してください:')
    for release in updates:
        print(f"  {release['label']} ({release['tag']})")
    print('ビルド成功後に、更新されたファイルのみGitコミットします。')
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (ValueError, OSError, urllib.error.URLError, subprocess.SubprocessError,
            KeyError, TypeError, json.JSONDecodeError) as exc:
        print(f'Rogue最新Releaseの取得・更新エラー: {exc}', file=sys.stderr)
        sys.exit(1)
