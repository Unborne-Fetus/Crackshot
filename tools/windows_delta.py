#!/usr/bin/env python3
"""Build a byte-exact partial download for a published Crackshot Windows EXE."""
import argparse
import hashlib
import struct
from pathlib import Path

MAGIC = b"CRKDIFF1"
BLOCK = 65536
MAX = 400 * 1024 * 1024


def make_delta(base: bytes, target: bytes) -> bytes:
    if not 0 < len(target) <= MAX or not 0 < len(base) <= MAX:
        raise ValueError("Invalid size of old or new executable")
    result = bytearray(MAGIC + hashlib.sha256(base).hexdigest().encode("ascii"))
    result += struct.pack("<I", len(target))
    for offset in range(0, len(target), BLOCK):
        data = target[offset : offset + BLOCK]
        if data == base[offset : offset + len(data)]:
            result += struct.pack("<I", 0)
        else:
            result += struct.pack("<I", len(data))
            result += data
    return bytes(result)


def reconstruct(base: bytes, patch: bytes) -> bytes:
    if patch[:8] != MAGIC or patch[8:72] != hashlib.sha256(base).hexdigest().encode("ascii"):
        raise ValueError("Wrong patch format or installed build")
    target_size = struct.unpack_from("<I", patch, 72)[0]
    if not 0 < target_size <= MAX:
        raise ValueError("Invalid target size")
    result = bytearray()
    cursor = 76
    for offset in range(0, target_size, BLOCK):
        count = min(BLOCK, target_size - offset)
        stored = struct.unpack_from("<I", patch, cursor)[0]
        cursor += 4
        if stored not in (0, count):
            raise ValueError("Invalid block size")
        part = patch[cursor:cursor + count] if stored else base[offset:offset + count]
        if len(part) != count:
            raise ValueError("Truncated block")
        result += part
        cursor += stored
    if cursor != len(patch):
        raise ValueError("Unexpected patch data")
    return bytes(result)


def main() -> None:
    cli = argparse.ArgumentParser(description=__doc__)
    for name in ("base", "target", "patch"):
        cli.add_argument(name, type=Path)
    args = cli.parse_args()
    old, new = args.base.read_bytes(), args.target.read_bytes()
    patch = make_delta(old, new)
    if reconstruct(old, patch) != new:
        raise RuntimeError("Delta did not reproduce the target executable")
    if len(patch) * 4 > len(new) * 3:
        print("Delta too large; full executable download will be used.")
        return
    args.patch.write_bytes(patch)
    print(f"Verified update delta: {len(patch):,} bytes (full: {len(new):,}).")


if __name__ == "__main__":
    main()
