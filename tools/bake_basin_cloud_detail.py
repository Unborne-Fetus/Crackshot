#!/usr/bin/env python3
"""Bake the tileable fine cloud optical packet (linear RGB, not display color)."""
import math
import struct
import zlib
from pathlib import Path

WIDTH, HEIGHT = 896, 704
MASK = 0xFFFFFFFF


def hash_cell(x, y, seed):
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & MASK
    n = ((n ^ (n >> 13)) * 1274126177) & MASK
    return (n ^ (n >> 16)) / MASK


def field(x, y, nx, ny, seed):
    px, py = x * nx / WIDTH, y * ny / HEIGHT
    ix, iy = math.floor(px), math.floor(py)
    a, b = px - ix, py - iy
    u, v = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
    def h(xx, yy):
        return hash_cell(xx % nx, yy % ny, seed)
    return (h(ix, iy) * (1 - u) + h(ix + 1, iy) * u) * (1 - v) + (h(ix, iy + 1) * (1 - u) + h(ix + 1, iy + 1) * u) * v


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & MASK)


def main():
    raw = bytearray()
    for y in range(HEIGHT):
        raw.append(1)  # PNG Sub filter, per-channel previous pixel.
        last = [0, 0, 0]
        for x in range(WIDTH):
            for c in range(3):
                seed = 37 + c * 71
                z = (0.43 * field(x, y, 16, 12, seed)
                     + 0.30 * field(x, y, 32, 24, seed + 1)
                     + 0.17 * field(x, y, 64, 48, seed + 2)
                     + 0.10 * field(x, y, 128, 96, seed + 3))
                value = max(0, min(255, math.floor(128 + (z - 0.5) * 250 + 0.5)))
                raw.append((value - last[c]) & 255)
                last[c] = value
    data = (b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">IIBBBBB", WIDTH, HEIGHT, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9))
            + chunk(b"IEND", b""))
    path = Path(__file__).resolve().parents[1] / "art" / "basin_cloud_detail.png"
    path.write_bytes(data)
    print(f"{path.name}: {WIDTH}x{HEIGHT}, {len(data)} bytes")


if __name__ == "__main__":
    main()
