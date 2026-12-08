#!/usr/bin/env python3
"""Check a completed one-click local build against its exact successful GitHub run.

Usage: verify-local-release.py WORK_DIR LIVE_RUN_JSON REPO DEFAULT_BRANCH
Prints 'VERSION<TAB>SHA<TAB>RUN_ID' if and only if the build is consistent.
No network calls or write operations; the caller fetches LIVE_RUN_JSON via gh.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import plistlib
import re
import subprocess
import sys

WORKFLOW = '.github/workflows/build-for-local-mac.yml'
BINARIES = (
    'rogue', 'rogue54', 'rogue-c3', 'rogue-dos', 'rogue52',
    'rogue36', 'rogue34', 'rogue-c2', 'roguec2j', 'roguehe',
)


def abort(message: str) -> None:
    raise SystemExit('Local Release verification failed: ' + message)


def read_json(path: Path) -> dict:
    if not path.is_file():
        abort('Missing ' + str(path))
    try:
        data = json.loads(path.read_text(encoding='utf-8'))
    except (OSError, ValueError) as exc:
        abort(f'Cannot read JSON {path}: {exc}')
    if not isinstance(data, dict):
        abort(f'JSON is not an object: {path}')
    return data


def digest(path: Path) -> str:
    if not path.is_file() or not path.stat().st_size:
        abort(f'Missing/empty file: {path}')
    h = hashlib.sha256()
    with path.open('rb') as f:
        for block in iter(lambda: f.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def git(source: Path, *args: str) -> str:
    try:
        return subprocess.check_output(['git', '-C', str(source), *args], stderr=subprocess.PIPE, text=True).strip()
    except (subprocess.CalledProcessError, FileNotFoundError) as exc:
        abort('Git source verification failed: ' + str(exc))


def validate_run(run: dict, repo: str, branch: str) -> tuple[str, int]:
    if run.get('repository', {}).get('full_name') != repo:
        abort('Workflow repository differs from expected project')
    if run.get('path', '').split('@')[0] != WORKFLOW:
        abort('Workflow is not the local-Mac lightweight build')
    if run.get('head_branch') != branch:
        abort('Workflow was not run from the default branch')
    if run.get('status') != 'completed' or run.get('conclusion') != 'success':
        abort('Workflow did not finish successfully')
    sha = run.get('head_sha', '')
    if not isinstance(sha, str) or not re.fullmatch(r'[0-9a-f]{40}', sha):
        abort('Invalid workflow commit SHA')
    run_id = run.get('id')
    if type(run_id) is not int or run_id <= 0:
        abort('Invalid workflow run ID')
    return sha, run_id


def checksum_manifest(path: Path, expected: set[str]) -> dict[str, str]:
    if not path.is_file():
        abort('Missing checksum manifest: ' + str(path))
    out = {}
    for line in path.read_text(encoding='utf-8').splitlines():
        found = re.fullmatch(r'([0-9a-f]{64})  ([A-Za-z0-9_.-]+)', line)
        if not found or found.group(2) in out:
            abort(f'Unexpected checksum manifest entry in {path}: {line!r}')
        out[found.group(2)] = found.group(1)
    if set(out) != expected:
        abort(f'Unexpected checksum manifest file names in {path}: {set(out)} != {expected}')
    return out


def main() -> None:
    if len(sys.argv) != 5:
        abort('Usage: verify-local-release.py WORK_DIR LIVE_RUN_JSON REPO DEFAULT_BRANCH')
    work = Path(sys.argv[1]).resolve()
    live = read_json(Path(sys.argv[2]))
    repo, branch = sys.argv[3:]
    if repo != 'leopard-gecko/homebrew-game' or not re.fullmatch(r'[A-Za-z0-9_.-]+', branch):
        abort('Unexpected repository or default branch')
    saved = read_json(work / 'run.json')
    sha, run_id = validate_run(saved, repo, branch)
    live_sha, live_id = validate_run(live, repo, branch)
    if (sha, run_id) != (live_sha, live_id):
        abort('Saved run differs from current GitHub run')
    if re.fullmatch(rf'Run_{run_id}(?:_[2-9][0-9]*)?', work.name) is None:
        abort('Build folder name does not match the GitHub Actions run ID')

    source = work / 'source'
    if git(source, 'rev-parse', 'HEAD') != sha:
        abort('Local source commit differs from successful GitHub build')
    if git(source, 'status', '--porcelain', '--untracked-files=no'):
        abort('Local source has modifications; release must use unmodified GitHub source')
    origin = git(source, 'config', '--get', 'remote.origin.url')
    if origin not in (f'https://github.com/{repo}.git', f'https://github.com/{repo}'):
        abort('Unexpected Git remote origin URL')

    info_path = source / 'gui/Info.plist'
    if not info_path.is_file():
        abort('Missing source gui/Info.plist')
    info = plistlib.loads(info_path.read_bytes())
    version = info.get('CFBundleShortVersionString', '')
    if not isinstance(version, str) or re.fullmatch(r'(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*))?', version) is None:
        abort('Invalid project version')
    if info.get('CFBundleName') != 'Rogue for macOS':
        abort('Unexpected project name')

    remote_meta = read_json(work / 'archives/manifest/handoff.json')
    local_meta = read_json(work / 'handoff-check/handoff.json')
    if remote_meta != local_meta:
        abort('Downloaded handoff metadata differs from previously verified handoff')
    if remote_meta.get('source_commit') != sha or remote_meta.get('version') != version or remote_meta.get('project') != 'Rogue for macOS':
        abort('Handoff commit, project or version mismatch')
    sources = read_json(source / 'gui/build/sources.json')
    if remote_meta.get('source_repositories') != sources.get('sources'):
        abort('Handoff pinned game revisions differ from local source')
    names = (source / 'gui/build/binaries.txt').read_text(encoding='utf-8').splitlines()
    names = tuple(line.strip() for line in names if line.strip() and not line.lstrip().startswith('#'))
    if names != BINARIES:
        abort('Unexpected game binary list')
    archive_files = {
        'rogue-macos-arm64.tar.gz': work / 'archives/arm64/rogue-macos-arm64.tar.gz',
        'rogue-macos-x86_64.tar.gz': work / 'archives/x86_64/rogue-macos-x86_64.tar.gz',
        f'rogue-mac-{version}.tar.gz': work / f'archives/cui/rogue-mac-{version}.tar.gz',
    }
    checksums_remote = checksum_manifest(work / 'archives/manifest/SHA256SUMS', set(archive_files))
    checksums_local = checksum_manifest(work / 'handoff-check/SHA256SUMS', set(archive_files))
    if checksums_remote != checksums_local:
        abort('Handoff SHA256 manifests are different')
    for name, path in archive_files.items():
        if digest(path) != checksums_remote[name]:
            abort('Handoff archive was modified: ' + name)
    expected_artifacts = {'rogue-native-arm64', 'rogue-native-x86_64', 'rogue-cui-source'}
    artifacts = remote_meta.get('artifacts')
    if not isinstance(artifacts, list) or len(artifacts) != 3:
        abort('Unexpected handoff artifacts')
    found = {}
    for artifact in artifacts:
        if not isinstance(artifact, dict) or artifact.get('name') in found:
            abort('Invalid handoff artifacts')
        found[artifact.get('name')] = artifact
    if set(found) != expected_artifacts:
        abort('Missing handoff artifacts')
    for label, name in (
        ('rogue-native-arm64', 'rogue-macos-arm64.tar.gz'),
        ('rogue-native-x86_64', 'rogue-macos-x86_64.tar.gz'),
        ('rogue-cui-source', f'rogue-mac-{version}.tar.gz'),
    ):
        item = found[label]
        if item.get('file') != name or item.get('sha256') != checksums_remote[name]:
            abort('Handoff artifact name/hash mismatch: ' + label)

    dist = work / 'dist'
    gui_name, cui_name = 'Rogue_for_macOS_Universal.zip', f'rogue-mac-{version}.tar.gz'
    final_checksums = checksum_manifest(dist / 'SHA256SUMS', {gui_name, cui_name})
    if digest(dist / gui_name) != final_checksums[gui_name]:
        abort('Finished GUI ZIP differs from original built checksum')
    if digest(dist / cui_name) != final_checksums[cui_name]:
        abort('Finished CUI archive differs from original built checksum')
    if final_checksums[cui_name] != checksums_remote[cui_name]:
        abort('Finished CUI archive differs from verified GitHub CUI archive')
    if not (dist / 'Rogue.app/Contents/Info.plist').is_file():
        abort('Finished Rogue.app is missing')
    app_info = plistlib.loads((dist / 'Rogue.app/Contents/Info.plist').read_bytes())
    if app_info.get('CFBundleName') != 'Rogue for macOS' or app_info.get('CFBundleShortVersionString') != version:
        abort('Finished Rogue.app project name or version mismatch')
    for required in ('gui/build/prepare-release.py', 'gui/build/create-release-draft.sh',
                     'gui/build/verify-app.sh', 'gui/build/verify-version-pair.sh', 'rogue-mac.rb'):
        if not (source / required).is_file():
            abort('Missing source release tool: ' + required)
    print(f'{version}\t{sha}\t{run_id}')


if __name__ == '__main__':
    main()
