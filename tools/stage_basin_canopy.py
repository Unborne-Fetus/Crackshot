#!/usr/bin/env python3
"""Assemble deterministic authored Basin canopy data for one export platform."""
import argparse
import concurrent.futures
import os
import pathlib
import struct
import subprocess
import tempfile

HEADER = struct.Struct("<IHhhHHH")
ENTRY = struct.Struct("<IH")
MAGIC = 0x314C5343
STRIDE = 14


def read_part(path, mode):
    data = path.read_bytes()
    magic, found, x, y, width, height, stride = HEADER.unpack_from(data)
    if (magic, found, stride) != (MAGIC, mode, STRIDE):
        raise ValueError(f"Unexpected canopy header in {path.name}")
    expected_min, expected_width = (-40, 160) if mode else (0, 80)
    if (x != expected_min or width != expected_width or height < 1
            or y < expected_min or y + height > expected_min + expected_width):
        raise ValueError(f"Bad canopy bounds in {path.name}")
    count = width * height
    cursor = HEADER.size + ENTRY.size * count
    records = []
    total = 0
    for i in range(count):
        offset, n = ENTRY.unpack_from(data, HEADER.size + ENTRY.size * i)
        if offset != cursor or n > 48 or offset + n * STRIDE > len(data):
            raise ValueError(f"Invalid canopy record {i} in {path.name}")
        cursor = offset + n * STRIDE
        total += n
        records.append(data[offset:cursor])
    if cursor != len(data) or total < 100:
        raise ValueError(f"Missing or trailing canopy data in {path.name}")
    return x, y, width, height, records, total


def bake(mode, workers, destination):
    lo, width = (-40, 160) if mode else (0, 80)
    root = pathlib.Path(__file__).resolve().parent.parent
    with tempfile.TemporaryDirectory(prefix="basin-canopy-") as scratch:
        parts = []
        for i in range(workers):
            start = lo + width * i // workers
            stop = lo + width * (i + 1) // workers - 1
            path = pathlib.Path(scratch) / f"canopy-{i}.cslod"
            log = pathlib.Path(scratch) / f"canopy-{i}.log"
            parts.append((start, stop, path, log))

        def run(part):
            start, stop, path, log = part
            with log.open("w") as sink:
                result = subprocess.run(
                    ["godot", "--headless", "--path", str(root),
                     "--script", "res://tools/bake_basin_canopy.gd", "--",
                     f"--mode={mode}", "--reach=100", f"--first-row={start}",
                     f"--last-row={stop}", f"--output={path}"],
                    cwd=root, stdout=sink, stderr=subprocess.STDOUT, timeout=400,
                    check=False)
            messages = log.read_text()
            if result.returncode or any(s in messages for s in ("Parse Error:", "SCRIPT ERROR:", "ERROR: Failed to load")):
                raise RuntimeError(messages[-5000:])
            print(messages.strip(), flush=True)
            return read_part(path, mode)

        with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as runner:
            decoded = list(runner.map(run, parts))

    data = []
    next_row = lo
    for x, y, columns, rows, trees, _ in decoded:
        if (x, y, columns) != (lo, next_row, width):
            raise ValueError("Canopy row order or extent differs from export platform")
        next_row += rows
        data.extend(trees)
    if next_row != lo + width or len(data) != width * width:
        raise ValueError("Canopy did not cover the whole supported topology")
    destination.parent.mkdir(parents=True, exist_ok=True)
    temporary = destination.with_suffix(".tmp")
    with temporary.open("wb") as stream:
        stream.write(HEADER.pack(MAGIC, mode, lo, lo, width, width, STRIDE))
        cursor = HEADER.size + len(data) * ENTRY.size
        for row in data:
            stream.write(ENTRY.pack(cursor, len(row) // STRIDE))
            cursor += len(row)
        stream.writelines(data)
    read_part(temporary, mode)
    temporary.replace(destination)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mode", required=True, type=int, choices=(0, 1))
    parser.add_argument("--verify", action="store_true")
    parser.add_argument("--workers", type=int, default=min(4, os.cpu_count() or 1), choices=(1, 2, 3, 4))
    args = parser.parse_args()
    destination = pathlib.Path(__file__).resolve().parents[1] / "generated" / f"basin_canopy_{args.mode}.cslod"
    if not args.verify:
        bake(args.mode, args.workers, destination)
    _, _, width, height, _, total = read_part(destination, args.mode)
    if width != height or total < (700_000 if args.mode else 180_000):
        raise ValueError("Canopy pack is empty or does not span the full export footprint")
    print(f"BASIN CANOPY PACK mode={args.mode} cells={width * height} authored trees={total}")


if __name__ == "__main__":
    main()

