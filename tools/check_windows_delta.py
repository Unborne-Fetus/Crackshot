#!/usr/bin/env python3
"""Exercise the publisher-to-Godot delta path using a portable Windows build."""
import subprocess
import sys
import tempfile
from pathlib import Path

from windows_delta import make_delta, reconstruct

target = Path(sys.argv[1]).resolve()
expected = target.read_bytes()
with tempfile.TemporaryDirectory(prefix="crackshot-delta-check-") as tmp:
    stage = Path(tmp)
    base = bytearray(expected)
    # Preserve the PE header, but force a literal block and check copied blocks.
    base[-1024] ^= 0x10
    old = stage / "previous.exe"
    old.write_bytes(base)
    patch = make_delta(base, expected)
    assert reconstruct(base, patch) == expected and len(patch) < len(expected) // 3
    (stage / "delta.patch").write_bytes(patch)
    subprocess.run(
        ["godot", "--headless", "--path", ".", "--script", "res://tests/windows_delta_cli.gd",
         "--", str(old), str(target), str(stage)], check=True)
