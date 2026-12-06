"""Stage and reassemble same-run Windows release artifacts, without repacking assets."""

import argparse
import json
import os
import re
from pathlib import Path

PREFIX = "crackshot-win-publish-"
CORE = ("Crackshot-Windows-x64.zip", "SHA256SUMS-windows.txt", "windows-release.json")
EXE = "Crackshot-Windows-x64.exe"
PATCH = re.compile(r"Crackshot-Windows-x64-from-v([0-9]+\.[0-9]+\.[0-9]+)\.patch")
DIGEST = re.compile(r"[0-9a-f]{64}")
VERSION = re.compile(r"[0-9]+\.[0-9]+\.[0-9]+")


def fail(reason):
    raise ValueError(reason)


def names(path):
    if not path.is_dir() or path.is_symlink():
        fail("Missing regular artifact directory")
    entries = tuple(path.iterdir())
    if any(p.is_symlink() or not p.is_file() for p in entries):
        fail("Unexpected link or directory in artifact")
    return {p.name for p in entries}


def inventory(core, version, commit, exe_sha):
    if not VERSION.fullmatch(version) or not DIGEST.fullmatch(exe_sha):
        fail("Invalid expected release identity")
    meta = json.loads((core / CORE[2]).read_text(encoding="utf-8"))
    if (
        meta["version"] != version or meta["commit"] != commit
        or meta["platform"] != "windows" or meta["arch"] != "x86_64"
    ):
        fail("Candidate release identity changed in transit")
    items = meta["assets"]
    if not isinstance(items, list) or not 2 <= len(items) <= 5:
        fail("Unexpected asset count")
    by_name = {}
    for item in items:
        name, size, digest = item["name"], item["size"], item["sha256"]
        if name in by_name or type(size) is not int or size <= 0 or not DIGEST.fullmatch(digest):
            fail("Invalid or repeated manifest asset")
        by_name[name] = (size, digest)
    if list(by_name)[:2] != [EXE, CORE[0]] or by_name[EXE][1] != exe_sha:
        fail("Candidate executable digest changed in transit")
    current = tuple(map(int, version.split(".")))
    for name in list(by_name)[2:]:
        match = PATCH.fullmatch(name)
        if not match or tuple(map(int, match[1].split("."))) >= current:
            fail("Unexpected delta base version")
    # Preserve the published checksum file and make its entries agree with the
    # manifest, not just the artifact filenames. The publisher still verifies
    # each actual file's SHA256 after restoring the EXE from the ZIP.
    sums = (core / CORE[1]).read_text(encoding="ascii").splitlines()
    if sums != [f"{digest}  {name}" for name, (_, digest) in by_name.items()]:
        fail("Checksums disagree with the manifest")
    return by_name


def validate_file(path, size):
    if path.is_symlink() or not path.is_file() or path.stat().st_size != size:
        fail(f"Missing or incorrectly sized asset: {path.name}")


def stage(src, transport, args):
    names(src)
    inv = inventory(src, args.version, args.commit, args.exe_sha)
    if names(src) != set(inv) | {CORE[1], CORE[2]}:
        fail("Unexpected file in checked package")
    for name, (size, _) in inv.items():
        validate_file(src / name, size)
    transport.mkdir()
    core = transport / (PREFIX + "core")
    core.mkdir()
    for name in CORE:
        os.link(src / name, core / name)
    for i, name in enumerate(list(inv)[2:], 1):
        shard = transport / f"{PREFIX}delta-{i}"
        shard.mkdir()
        os.link(src / name, shard / name)
    if args.outputs:
        with args.outputs.open("a", encoding="utf-8", newline="\n") as out:
            for i in range(1, 4):
                print(f"delta_{i}={'true' if i <= len(inv) - 2 else 'false'}", file=out)


def assemble(transport, dst, args):
    if not transport.is_dir() or transport.is_symlink():
        fail("Missing artifact set")
    core = transport / (PREFIX + "core")
    if names(core) != set(CORE):
        fail("Missing or unexpected core file")
    inv = inventory(core, args.version, args.commit, args.exe_sha)
    validate_file(core / CORE[0], inv[CORE[0]][0])
    inputs = {name: core / name for name in CORE}
    expected = {core.name}
    for i, name in enumerate(list(inv)[2:], 1):
        shard = transport / f"{PREFIX}delta-{i}"
        expected.add(shard.name)
        if names(shard) != {name}:
            fail(f"Missing or unexpected contents in {shard.name}")
        validate_file(shard / name, inv[name][0])
        inputs[name] = shard / name
    if {p.name for p in transport.iterdir()} != expected:
        fail("Unexpected artifact in publication set")
    dst.mkdir()
    for name, path in inputs.items():
        path.rename(dst / name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("stage", "assemble"))
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--version", required=True)
    parser.add_argument("--commit", required=True)
    parser.add_argument("--exe-sha", required=True)
    parser.add_argument("--outputs", type=Path)
    args = parser.parse_args()
    try:
        (stage if args.mode == "stage" else assemble)(args.input, args.output, args)
    except (ValueError, OSError, KeyError, TypeError) as exc:
        parser.exit(1, f"Windows artifact transfer rejected: {exc}\n")
    print("CRACKSHOT WINDOWS ARTIFACT TRANSPORT PASS")


if __name__ == "__main__":
    main()
