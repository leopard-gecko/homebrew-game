#!/usr/bin/env python3
"""Validate GUI/CUI artifacts, generate checksums, notes and a Homebrew Formula.

Usage: python3 gui/build/prepare-release.py GUI_ZIP CUI_TAR_GZ OUTPUT_DIRECTORY

This script never publishes or modifies a GitHub Release or repository files.
The only authoritative version setting is gui/Info.plist.
"""
from __future__ import annotations

import hashlib
import io
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import sys
import subprocess
import tarfile
import zipfile

ROOT = Path(__file__).resolve().parents[2]
EXPECTED_CUI = {
    "rogue-mac",
    "rogue-crt-tab.applescript",
    "README_rogue-mac.md",
    "README_rogue-mac_ja.md",
}
EXPECTED_GUI_BINS = {
    "rogue", "rogue54", "rogue-c3", "rogue-dos", "rogue52",
    "rogue36", "rogue34", "rogue-c2", "roguec2j", "roguehe",
}
VERSION_PATTERN = re.compile(r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*))?")


def fail(message: str) -> None:
    raise SystemExit(f"Release preparation failed: {message}")


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def replace_exactly_one(text: str, pattern: str, replacement: str, description: str) -> str:
    result, count = re.subn(pattern, lambda match: match.group(1) + replacement, text, flags=re.MULTILINE)
    if count != 1:
        fail(f"expected one {description} in rogue-mac.rb, found {count}")
    return result


def main() -> None:
    if len(sys.argv) != 4:
        fail("usage: prepare-release.py GUI_ZIP CUI_TAR_GZ OUTPUT_DIRECTORY")

    gui_zip, cui_tar, output = map(Path, sys.argv[1:])
    if not gui_zip.is_file():
        fail(f"GUI ZIP not found: {gui_zip}. Download it without auto-extraction using skip-decompress: true")
    if not cui_tar.is_file():
        fail(f"CUI tar.gz not found: {cui_tar}")
    if not output.exists():
        output.mkdir(parents=True)
    if any(output.iterdir()):
        fail(f"output directory is not empty: {output}")

    info = plistlib.loads((ROOT / "gui/Info.plist").read_bytes())
    version = info.get("CFBundleShortVersionString")
    if not isinstance(version, str) or not VERSION_PATTERN.fullmatch(version):
        fail("invalid numeric version in gui/Info.plist")
    if info.get("CFBundleName") != "Rogue for macOS":
        fail("the project name must be Rogue for macOS")
    tag = f"v{version}"
    expected_cui_name = f"rogue-mac-{version}.tar.gz"
    if cui_tar.name != expected_cui_name:
        fail(f"CUI archive name must be {expected_cui_name}")
    if gui_zip.name != "Rogue_for_macOS_Universal.zip":
        fail("GUI archive name is unexpected")

    # Validate that this release ZIP includes the checked-in GUI manuals and
    # license notices.  This runs before any GitHub Release is prepared.
    subprocess.run(
        [sys.executable, str(Path(__file__).with_name('verify-package-docs.py')), str(gui_zip)],
        check=True,
    )
    with zipfile.ZipFile(gui_zip) as archive:
        bad = archive.testzip()
        if bad:
            fail(f"GUI ZIP corrupted member: {bad}")
        names = set(archive.namelist())
        prefix = "Rogue.app/Contents/"
        plist_path = prefix + "Info.plist"
        if plist_path not in names:
            fail("GUI archive is missing Rogue.app/Contents/Info.plist")
        actual_info = plistlib.loads(archive.read(plist_path))
        if actual_info.get("CFBundleShortVersionString") != version:
            fail("GUI app version does not match gui/Info.plist")
        if actual_info.get("CFBundleName") != "Rogue for macOS":
            fail("GUI app name does not match the project name")
        needed = {prefix + "MacOS/applet"}
        needed.update(prefix + "MacOS/bin/" + x for x in EXPECTED_GUI_BINS)
        missing = sorted(needed - names)
        if missing:
            fail(f"GUI archive missing executables: {missing}")

    with tarfile.open(cui_tar, mode="r:gz") as archive:
        files = {}
        metadata = set()
        for member in archive.getmembers():
            name = member.name.removeprefix("./")
            if name in EXPECTED_CUI:
                if name in files or not member.isfile():
                    fail(f"CUI archive has a duplicate or nonregular file: {name}")
                files[name] = member
            elif name.startswith("._") and name[2:] in EXPECTED_CUI:
                # macOS tar can store AppleDouble resource-fork/xattr data as
                # extra ._ entries; verify the header instead of accepting
                # arbitrary additional archive payloads.
                if name in metadata or not member.isfile() or member.size > 8 * 1024 * 1024:
                    fail(f"CUI archive has invalid AppleDouble metadata: {name}")
                stream = archive.extractfile(member)
                if stream is None or stream.read(4) != b"\x00\x05\x16\x07":
                    fail(f"CUI archive has malformed AppleDouble metadata: {name}")
                metadata.add(name)
            else:
                fail(f"CUI archive has an unexpected member: {member.name!r}")
        if set(files) != EXPECTED_CUI:
            fail(f"CUI archive file list differs from the 4 expected files: {sorted(files)}")
        if metadata:
            print(f"CUI: accepted {len(metadata)} macOS AppleDouble metadata entries; "
                  "the four release files are verified separately.")
        source_stream = archive.extractfile(files["rogue-mac"])
        if source_stream is None:
            fail("cannot read CUI script")
        source = source_stream.read().decode("utf-8")
        if len(re.findall(r"^VERSION=", source, re.MULTILINE)) != 1:
            fail("CUI script must have one VERSION assignment")
        if re.search(r"^VERSION=" + re.escape(version) + r"$", source, re.MULTILINE) is None:
            fail("CUI script does not have the expected version")
        if "Rogue for macOS" not in source:
            fail("CUI script is missing the project name")
        # The four distributed files must match this source checkout, not
        # merely have the expected filenames and a plausible VERSION line.
        source_cui = (ROOT / "rogue-mac").read_text(encoding="utf-8")
        marker = r'(?ms)^# ROGUE_FOR_MACOS_VERSION_BEGIN\n.*?^# ROGUE_FOR_MACOS_VERSION_END$'
        rendered, replacements = re.subn(
            marker,
            f'# ROGUE_FOR_MACOS_VERSION_BEGIN\nVERSION={version}\n# ROGUE_FOR_MACOS_VERSION_END',
            source_cui,
        )
        if replacements != 1:
            fail("CUI source version markers are missing or duplicated")
        for name, member in files.items():
            stream = archive.extractfile(member)
            if stream is None:
                fail(f"cannot read CUI archive file: {name}")
            expected_bytes = (rendered.encode("utf-8") if name == "rogue-mac"
                              else (ROOT / name).read_bytes())
            if stream.read() != expected_bytes:
                fail(f"CUI archive file differs from local source: {name}")
        if not (files["rogue-mac"].mode & 0o111):
            fail("CUI script lost executable permission")

    repo = os.environ.get("GITHUB_REPOSITORY", "leopard-gecko/homebrew-game")
    if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repo):
        fail("invalid GitHub repository name")
    commit = os.environ.get("GITHUB_SHA", "")
    if commit and re.fullmatch(r"[0-9a-f]{40}", commit) is None:
        fail("invalid GitHub commit SHA")

    gui_dest = output / gui_zip.name
    cui_dest = output / cui_tar.name
    shutil.copy2(gui_zip, gui_dest)
    shutil.copy2(cui_tar, cui_dest)
    gui_hash, cui_hash = sha256(gui_dest), sha256(cui_dest)

    # The Homebrew GUI source MUST be built from the exact local GUI sources
    # used for this release. The packager checks bundled ZIP documents/assets.
    gui_src_name = f"rogue-gui-{version}-src.tar.gz"
    gui_src = output / gui_src_name
    subprocess.run(
        [sys.executable, str(Path(__file__).with_name('package-homebrew-gui.py')),
         str(gui_zip), str(gui_src), version], check=True,
    )
    gui_src_hash = sha256(gui_src)
    (output / "SHA256SUMS").write_text(
        f"{gui_hash}  {gui_dest.name}\n"
        f"{cui_hash}  {cui_dest.name}\n"
        f"{gui_src_hash}  {gui_src_name}\n", encoding="utf-8"
    )

    formula_path = ROOT / "rogue-mac.rb"
    formula = formula_path.read_text(encoding="utf-8")
    if "class RogueMac < Formula" not in formula:
        fail("rogue-mac.rb is not the expected Formula")
    new_url = f"https://github.com/{repo}/releases/download/{tag}/{expected_cui_name}"
    formula = replace_exactly_one(formula, r'^(\s*url\s+)"[^"\n]+"\s*$', f'"{new_url}"', "Formula URL")
    formula = replace_exactly_one(formula, r'^(\s*version\s+)"[^"\n]+"\s*$', f'"{version}"', "Formula version")
    formula = replace_exactly_one(formula, r'^(\s*sha256\s+)"[0-9a-f]{64}"\s*$', f'"{cui_hash}"', "Formula sha256")
    formula = replace_exactly_one(
        formula,
        r'^(\s*assert_match\s+)"rogue-mac [^"\n]+"(?=\s*,)',
        f'"rogue-mac {version}"', "Formula test version",
    )
    (output / "rogue-mac.rb").write_text(formula, encoding="utf-8")

    # The source archive and Formula candidate are generated together so the
    # Homebrew SHA256 can never be a manually copied/stale value.
    gui_formula = (ROOT / 'rogue-gui.rb').read_text(encoding='utf-8')
    if 'class RogueGui < Formula' not in gui_formula:
        fail('rogue-gui.rb is not the expected Formula template')
    gui_url = f"https://github.com/{repo}/releases/download/{tag}/{gui_src_name}"
    gui_formula = replace_exactly_one(gui_formula, r'^(\s*url\s+)"[^"\n]+"\s*$',
                                      f'"{gui_url}"', 'GUI Formula URL')
    gui_formula = replace_exactly_one(gui_formula, r'^(\s*version\s+)"[^"\n]+"\s*$',
                                      f'"{version}"', 'GUI Formula version')
    gui_formula = replace_exactly_one(gui_formula, r'^(\s*sha256\s+)"[0-9a-f]{64}"\s*$',
                                      f'"{gui_src_hash}"', 'GUI Formula sha256')
    gui_formula = replace_exactly_one(gui_formula,
        r'^(\s*assert_match\s+)"rogue-gui [^"\n]+"(?=\s*,)',
        f'"rogue-gui {version}"', 'GUI Formula test version')
    (output / 'rogue-gui.rb').write_text(gui_formula, encoding='utf-8')

    notes = f"""# Rogue for macOS {version}

GUI版とCUI版を同じソースコミットから作成した配布物です。

- **GUI版**：`{gui_dest.name}` — Intel / Apple Silicon対応のRogue.app。9種類のRogue（実行ファイル10本）を収録。
- **CUI版**：`{cui_dest.name}` — Homebrew向けのターミナルランチャー本体、CRT補助スクリプト、案内書。
- **Homebrew GUI用ソース**：`{gui_src_name}` — インストール先のMacでGUIを作成するためのソース。
- **チェックサム**：`SHA256SUMS` — 上記3アーカイブのSHA-256。
- **Homebrew Formula**：`rogue-mac.rb` および `rogue-gui.rb` — CUI・GUIの更新候補。Release公開後、GitHub Actionsが内容を検証してFormulaを自動更新します。

GUI版は**アドホック署名**のみで、Developer ID署名・Apple公証は行っていません。macOSのGatekeeperにより、ダウンロード直後の起動が制限される場合があります。

CUI版は従来どおりHomebrewで各ゲームをインストールします。GUIに同梱されたゲームのバイナリとHomebrew版のバイナリが完全に同一であることまでは保証しません。

---

The standalone GUI includes ten Universal game executables. The Homebrew GUI source archive creates a local GUI app using separately installed Rogue Formulae. Both GUI and CUI Formula candidates are generated at Release preparation. Published releases trigger validation and automatic Formula updates (subject to GitHub Actions write permissions). The GUI is ad hoc signed, **not notarized**.
"""
    (output / "RELEASE_NOTES.md").write_text(notes, encoding="utf-8")
    metadata = {
        "project": "Rogue for macOS", "version": version, "tag": tag,
        "repository": repo, "commit": commit,
        "gui": gui_dest.name, "cui": cui_dest.name,
        "homebrew_gui_source": gui_src_name,
        "sha256": {gui_dest.name: gui_hash, cui_dest.name: cui_hash,
                   gui_src_name: gui_src_hash},
    }
    (output / "release_metadata.json").write_text(
        json.dumps(metadata, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"Release preparation OK: {tag} from {repo} {commit or '(local test)'}")
    print(f"GUI: {gui_dest.name} sha256={gui_hash}")
    print(f"CUI: {cui_dest.name} sha256={cui_hash}")
    print(f"Homebrew GUI source: {gui_src_name} sha256={gui_src_hash}")
    print("Formula candidates: rogue-mac.rb and rogue-gui.rb (source Formulae untouched)")
    print("Release is NOT published by this script.")


if __name__ == "__main__":
    main()
