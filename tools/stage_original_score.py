#!/usr/bin/env python3
"""Verify a complete generated original-score bank before replacing export assets."""
import argparse
import ast
import hashlib
import json
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "tools" / "compose_frontier_score.py"
TARGET = ROOT / "audio" / "frontier_score"

def expected_titles():
    tree = ast.parse(SOURCE.read_text(encoding="utf-8"))
    cues = next(ast.literal_eval(node.value) for node in tree.body
                if isinstance(node, ast.Assign) and any(isinstance(t, ast.Name) and t.id == "CUES" for t in node.targets))
    titles = [cue[0] for cue in cues]
    if len(titles) != 33 or len(set(titles)) != len(titles):
        raise ValueError("Original score catalogue must contain exactly 33 unique titles")
    return set(titles)

def inspect(bank):
    expected = expected_titles()
    rows = json.loads((bank / "composition-manifest.json").read_text(encoding="utf-8"))
    if len(rows) != len(expected) or {row["title"] for row in rows} != expected:
        raise ValueError("Rendered manifest does not match written catalogue")
    if {p.stem for p in bank.glob("*.ogg")} != expected:
        raise ValueError("Rendered bank has missing or unexpected tracks")
    digests = {}
    for row in rows:
        path = bank / (row["title"] + ".ogg")
        data = path.read_bytes()
        if len(data) < 16384 or not data.startswith(b"OggS") or row["render_seconds"] < 60:
            raise ValueError(f"Invalid generated track: {path.name}")
        digests[path.name] = hashlib.sha256(data).hexdigest()
    return digests

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bank", type=Path)
    parser.add_argument("--seal", action="store_true", help="Record hashes immediately after successful render")
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    digests = inspect(args.bank)
    stamp = args.bank / "sha256.json"
    if args.seal:
        stamp.write_text(json.dumps(digests, sort_keys=True, indent=2)+"\n", encoding="utf-8")
    elif json.loads(stamp.read_text(encoding="utf-8")) != digests:
        raise ValueError("Rendered score digest mismatch")
    if not args.verify_only:
        existing = {p.name for p in TARGET.glob("*.ogg")}
        separate_manual_only = {"house_of_the_rising_sun.ogg"}
        if existing != set(digests) | separate_manual_only:
            raise ValueError("Game score paths differ from generated titles")
        for filename in digests:
            shutil.copyfile(args.bank / filename, TARGET / filename)
        for filename, digest in digests.items():
            if hashlib.sha256((TARGET / filename).read_bytes()).hexdigest() != digest:
                raise ValueError(f"Staged asset digest mismatch: {filename}")
        rows = json.loads((args.bank / "composition-manifest.json").read_text(encoding="utf-8"))
        witness = {"format": 1, "composer_sha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
                   "tracks": [{"title": row["title"], "seconds": row["render_seconds"],
                               "sha256": digests[row["title"] + ".ogg"]} for row in rows]}
        (TARGET / "recomposition_manifest.json").write_text(
            json.dumps(witness, sort_keys=True, indent=2)+"\n", encoding="utf-8")
    print(f"ORIGINAL SCORE PASS: {len(digests)} complete, verified recomposed tracks" +
          (" (preview only)" if args.verify_only else " staged for Godot import"))

if __name__ == "__main__":
    main()
