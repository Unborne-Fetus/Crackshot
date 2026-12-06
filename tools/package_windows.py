#!/usr/bin/env python3
"""Validate and package an embedded-resource Windows x64 Crackshot export."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import struct
import zipfile
from pathlib import Path

BUILD_NAME = "Crackshot-Windows-x64"
EXE = BUILD_NAME + ".exe"
ARCHIVE = BUILD_NAME + ".zip"
SUMS = "SHA256SUMS-windows.txt"
MANIFEST = "windows-release.json"
RELEASES_URL = "https://github.com/Unborne-Fetus/Crackshot/releases/latest"
ZIP_COMPRESSION_LEVEL = 6


def project_version(project: Path) -> str:
    text = project.read_text(encoding="utf-8")
    version = re.search(r'^config/version="((?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*))"$', text, re.MULTILINE)
    if version is None:
        raise ValueError("Set a numeric X.Y.Z application version in project.godot.")
    return version[1]


def validate_exe(binary: bytes) -> None:
    if len(binary) < 2_000_000 or binary[:2] != b"MZ":
        raise ValueError("Export is not a complete Windows executable.")
    pe, = struct.unpack_from("<I", binary, 0x3C)
    if pe > len(binary) - 24 or binary[pe:pe + 4] != b"PE\0\0":
        raise ValueError("Export does not have a valid PE header.")
    machine, count = struct.unpack_from("<HH", binary, pe + 4)
    optional_len, = struct.unpack_from("<H", binary, pe + 20)
    if machine != 0x8664 or optional_len < 2 or binary[pe + 24:pe + 26] != b"\x0b\x02":
        raise ValueError("Export is not a Windows x64 PE32+ executable.")
    sections = pe + 24 + optional_len
    if sections + 40 * count > len(binary):
        raise ValueError("Export section table is truncated.")
    for section in range(sections, sections + 40 * count, 40):
        if binary[section:section + 8].rstrip(b"\0") != b"pck":
            continue
        size, offset = struct.unpack_from("<II", binary, section + 16)
        if size >= 128 and offset > sections and offset + size <= len(binary) and binary[offset:offset + 4] == b"GDPC":
            return
    raise ValueError("Could not find a valid embedded Godot resource pack.")


def write_integrity(output: Path, version: str, commit: str, assets: list[dict]) -> None:
    (output / SUMS).write_text("".join(f"{item['sha256']}  {item['name']}\n" for item in assets), encoding="ascii", newline="\n")
    (output / MANIFEST).write_text(json.dumps({
        "version": version, "platform": "windows", "arch": "x86_64",
        "commit": commit, "release_page": RELEASES_URL, "signed": False, "assets": assets,
    }, indent=2) + "\n", encoding="utf-8", newline="\n")


def prepare_native_input(source: Path, output: Path, version: str, commit: str) -> None:
    binary = source.read_bytes()
    validate_exe(binary)
    output.mkdir(parents=True, exist_ok=True)
    exe_path = output / EXE
    if source.resolve() != exe_path.resolve():
        shutil.copyfile(source, exe_path)
    assets = [{"name": exe_path.name, "size": len(binary), "sha256": hashlib.sha256(binary).hexdigest()}]
    write_integrity(output, version, commit, assets)
    print(f"Verified Windows x64 native test input v{version} ({len(binary):,} bytes).")


def package(source: Path, output: Path, version: str, commit: str) -> None:
    binary = source.read_bytes()
    validate_exe(binary)
    output.mkdir(parents=True, exist_ok=True)
    exe_path = output / EXE
    if source.resolve() != exe_path.resolve():
        shutil.copyfile(source, exe_path)
    zip_path = output / ARCHIVE
    with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=ZIP_COMPRESSION_LEVEL) as archive:
        member = zipfile.ZipInfo(EXE, date_time=(2020, 1, 1, 0, 0, 0))
        member.external_attr = 0o644 << 16
        archive.writestr(member, binary, compress_type=zipfile.ZIP_DEFLATED, compresslevel=ZIP_COMPRESSION_LEVEL)
    with zipfile.ZipFile(zip_path) as archive:
        if archive.namelist() != [EXE] or archive.read(EXE) != binary:
            raise ValueError("Packaged executable failed the ZIP round-trip.")
    assets = []
    for asset in (exe_path, zip_path):
        assets.append({"name": asset.name, "size": asset.stat().st_size, "sha256": hashlib.sha256(asset.read_bytes()).hexdigest()})
    write_integrity(output, version, commit, assets)
    print(f"Packaged Crackshot Windows x64 v{version} ({len(binary):,} bytes).")
    print(f"SHA-256: {assets[0]['sha256']}")


def restore_packaged_exe(output: Path) -> None:
    manifest = json.loads((output / MANIFEST).read_text(encoding="utf-8"))
    expected = next((asset for asset in manifest["assets"] if asset["name"] == EXE), None)
    if expected is None or not isinstance(expected["size"], int) or expected["size"] <= 0:
        raise ValueError("Release manifest lacks an executable witness.")
    with zipfile.ZipFile(output / ARCHIVE) as archive:
        if archive.namelist() != [EXE] or archive.getinfo(EXE).file_size != expected["size"]:
            raise ValueError("Release ZIP does not contain exactly the expected executable.")
        binary = archive.read(EXE)
    validate_exe(binary)
    if hashlib.sha256(binary).hexdigest() != expected["sha256"]:
        raise ValueError("EXE from the ZIP does not match the release manifest.")
    exe_path = output / EXE
    if exe_path.exists():
        raise ValueError("Unexpected loose EXE in the ZIP-only transfer.")
    exe_path.write_bytes(binary)
    print("Restored and verified the exact EXE from the release ZIP.")


def main() -> None:
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--project", type=Path, default=Path("project.godot"))
    cli.add_argument("--print-version", action="store_true")
    cli.add_argument("--native-input", action="store_true", help="Write the verified EXE-only input for native tests, without release packaging.")
    cli.add_argument("--restore-exe", action="store_true", help="Recover the exact verified EXE from a ZIP-only release transfer.")
    cli.add_argument("--exe", type=Path)
    cli.add_argument("--output", type=Path)
    cli.add_argument("--commit", default="")
    args = cli.parse_args()
    try:
        if args.restore_exe:
            if args.output is None or args.native_input or args.print_version or args.exe is not None:
                cli.error("--restore-exe needs only --output")
            restore_packaged_exe(args.output)
            return
        version = project_version(args.project)
        if args.print_version:
            print(version)
            return
        if args.exe is None or args.output is None:
            cli.error("--exe and --output are required for packaging")
        if args.commit and not re.fullmatch(r"[a-f0-9]{40}", args.commit):
            cli.error("--commit must be a full lowercase commit hash")
        if args.native_input:
            prepare_native_input(args.exe, args.output, version, args.commit)
        else:
            package(args.exe, args.output, version, args.commit)
    except (ValueError, OSError, KeyError, zipfile.BadZipFile) as error:
        cli.error(str(error))


if __name__ == "__main__":
    main()
