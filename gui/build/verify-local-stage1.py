#!/usr/bin/env python3
"""Validate Stage 1 local archives and safely materialize fixed-source native inputs.

Usage: verify-local-stage1.py STAGE1_DIR OUTPUT_DIR

This verifier performs no network access. Only 10 known executable names and
source-commits.tsv can be extracted; traversal, links, and unknown files are
rejected. Sources must match the local sources.json pinned revisions.
"""
from __future__ import annotations

import hashlib
import json
import plistlib
import re
import shutil
import sys
import tarfile
from pathlib import Path

BUILD = Path(__file__).resolve().parent
ROOT = BUILD.parent.parent
ARCHES = ("arm64", "x86_64")
KEYS = ("54", "c3", "dos", "52", "36", "34", "c2", "c2j", "he")


def fail(msg: str) -> None:
    raise ValueError(msg)


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for part in iter(lambda: f.read(1024 * 1024), b""):
            h.update(part)
    return h.hexdigest()


def expected_sources() -> tuple[bytes, set[str]]:
    manifest = json.loads((BUILD / "sources.json").read_text(encoding="utf-8"))
    if manifest.get("schema") != 1 or set(manifest.get("sources", {})) != set(KEYS):
        fail("sources.json must describe exactly nine pinned games")
    lines = []
    for key in KEYS:
        src = manifest["sources"][key]
        repo, commit = src["repository"], src["commit"]
        if not re.fullmatch(r"leopard-gecko/[\w.-]+", repo, flags=re.ASCII):
            fail(f"invalid repository name for {key}: {repo}")
        if not re.fullmatch(r"[0-9a-f]{40}", commit):
            fail(f"invalid pinned commit for {key}")
        lines.append(f"{key}\t{repo}\t{commit}\n")
    names = [line.strip() for line in (BUILD / "binaries.txt").read_text(encoding="utf-8").splitlines()
             if line.strip() and not line.lstrip().startswith("#")]
    if len(names) != 10 or len(names) != len(set(names)) or any(
            not re.fullmatch(r"[A-Za-z0-9_.-]+", name) for name in names):
        fail("binaries.txt must contain 10 unique safe executable names")
    return "".join(lines).encode("utf-8"), set(names)


def validate_build_log(stage1: Path) -> str:
    info = plistlib.loads((ROOT / "gui/Info.plist").read_bytes())
    version = info.get("CFBundleShortVersionString", "")
    if not isinstance(version, str) or not re.fullmatch(r"\d+\.\d+(?:\.\d+)?", version):
        fail("gui/Info.plist contains an invalid version")
    log = stage1 / "build.log"
    if not log.is_file():
        fail("Stage 1 build.log is missing")
    with log.open(encoding="utf-8", errors="replace") as f:
        prefix = "".join(f.readline() for _ in range(10))
    match = re.search(r"=== Rogue for macOS ([0-9.]+) / ローカル第1段階 ===", prefix)
    if not match:
        fail("Stage 1 build.log does not identify the expected local build")
    if match.group(1) != version:
        fail(f"Stage 1 build was version {match.group(1)} but gui/Info.plist is {version}; rerun Stage 1")
    return version


def verify_manifest(stage1: Path) -> dict[str, Path]:
    manifest = stage1 / "SHA256SUMS"
    if not manifest.is_file():
        fail("Stage 1 SHA256SUMS is missing (Stage 1 may not have completed)")
    recorded = {}
    for line in manifest.read_text(encoding="utf-8").splitlines():
        match = re.fullmatch(r"([0-9a-f]{64})  (rogue-native-(?:arm64|x86_64)\.tar\.gz)", line)
        if not match or match.group(2) in recorded:
            fail(f"unexpected or duplicate Stage 1 checksum entry: {line!r}")
        recorded[match.group(2)] = match.group(1)
    expected = {f"rogue-native-{arch}.tar.gz" for arch in ARCHES}
    if set(recorded) != expected:
        fail(f"Stage 1 checksum list is incomplete: {set(recorded)}")
    result = {}
    for arch in ARCHES:
        path = stage1 / f"rogue-native-{arch}.tar.gz"
        if not path.is_file() or path.stat().st_size == 0:
            fail(f"missing or empty Stage 1 archive: {path}")
        if sha256(path) != recorded[path.name]:
            fail(f"checksum mismatch in Stage 1 archive: {path.name}")
        result[arch] = path
    return result


def extract_checked(archive: Path, out: Path, files: set[str], provenance: bytes) -> None:
    if out.exists() and any(out.iterdir()):
        fail(f"refusing to overwrite nonempty Stage 2 input: {out}")
    out.mkdir(parents=True, exist_ok=True)
    expected = files | {"source-commits.tsv"}
    seen: set[str] = set()
    with tarfile.open(archive, "r:gz") as tar:
        for member in tar:
            # GNU/BSD tar -czf ARCHIVE -C DIR . creates a harmless './'.
            name = member.name
            if member.isdir() and name in (".", "./"):
                continue
            if name.startswith("./"):
                name = name[2:]
            if name not in expected or name in seen or not member.isfile():
                fail(f"unexpected or duplicate archive entry: {member.name!r}")
            if not 0 < member.size <= 64 * 1024 * 1024:
                fail(f"unexpected file size in archive: {name}")
            if name in files and not (member.mode & 0o111):
                fail(f"archive has nonexecutable game: {name}")
            src = tar.extractfile(member)
            if src is None:
                fail(f"unable to read archive entry: {name}")
            target = out / name
            with target.open("xb") as dest:
                shutil.copyfileobj(src, dest)
            if target.stat().st_size != member.size:
                fail(f"wrong extracted size: {name}")
            target.chmod(0o755 if name in files else 0o644)
            seen.add(name)
    if seen != expected:
        fail(f"archive is missing inputs: {sorted(expected - seen)}")
    if (out / "source-commits.tsv").read_bytes() != provenance:
        fail("Stage 1 provenance does not match current pinned sources.json")


def main() -> int:
    if len(sys.argv) != 3:
        raise SystemExit("usage: verify-local-stage1.py STAGE1_DIR OUTPUT_DIR")
    stage1 = Path(sys.argv[1]).expanduser().resolve()
    output = Path(sys.argv[2]).expanduser().resolve()
    if not stage1.is_dir():
        fail(f"Stage 1 directory does not exist: {stage1}")
    if output == stage1 or stage1 in output.parents:
        fail("Stage 2 materialized inputs must be outside Stage 1")
    version = validate_build_log(stage1)
    provenance, names = expected_sources()
    archives = verify_manifest(stage1)
    for arch in ARCHES:
        extract_checked(archives[arch], output / arch, names, provenance)
        print(f"Validated pinned Stage 1 {arch} archive: {len(names)} executables")
    print(f"Stage 1 input OK: Rogue for macOS {version}, pinned games and checksums match")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (ValueError, OSError, tarfile.TarError, KeyError, TypeError) as exc:
        raise SystemExit(f"Local Stage 1 verification failed: {exc}") from exc
