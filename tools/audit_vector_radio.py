#!/usr/bin/env python3
"""Verify the pinned Vector Velocity catalogue against its original recordings."""
import argparse
import hashlib
from pathlib import Path
import re
import subprocess

SOURCE_REV = "949ed6ea6d87ee4472a761496ed311498a81e5fc"
ROOT = Path(__file__).resolve().parents[1]
PINNED = ROOT / "scripts" / "field_radio_catalog.gd"
LEAD_TRACKS = ["viva_las_vegas", "dont_stop_me_now", "war"]


def make_catalog(source: Path) -> str:
    revision = subprocess.check_output(["git", "-C", source, "rev-parse", "HEAD"], text=True).strip()
    if revision != SOURCE_REV:
        raise ValueError(f"Expected original Vector Velocity revision {SOURCE_REV}; got {revision}")
    runtime = (source / "scripts" / "song_level.gd").read_text(encoding="utf-8")
    catalogue = (source / "scripts" / "song_catalog.gd").read_text(encoding="utf-8")
    aliases = dict(re.findall(r'^\s*"([^"]+)": "([^"]+)"', runtime.split("const UPLOAD_ALIASES := {", 1)[1].split("}", 1)[0], re.M))
    masters = set(re.findall(r'\b[0-9a-f]{64}\b', runtime))
    entries = {}
    for title, artist, stem in re.findall(r'"title":\s*"([^"]+)",\s*"artist":\s*"([^"]+)",\s*"file":\s*"([^"]+)"', runtime + catalogue):
        for alias in dict.fromkeys([stem, aliases.get(stem, stem)]):
            for extension in ["mp3", "mp3.mp3"]:
                source_file = source / "audio" / "levels" / f"{alias}.{extension}"
                if source_file.is_file():
                    data = source_file.read_bytes()
                    digest = hashlib.sha256(data).hexdigest()
                    if digest not in masters:
                        raise ValueError(f"{source_file.name} does not match Vector Velocity’s analyzed recording")
                    entries[stem] = (title, artist, source_file.name, len(data), digest)
                    break
            if stem in entries:
                break
        if stem not in entries:
            raise ValueError(f"Missing exact recording for {title}")
    if len(entries) != 22 or {e[-1] for e in entries.values()} != masters:
        raise ValueError("Roster does not exactly cover the 22 source master recordings")
    stems = LEAD_TRACKS + [stem for stem in entries if stem not in LEAD_TRACKS]
    lines = [
        "extends RefCounted",
        "## Vector Velocity recordings from the existing, user-authorized game repository.",
        "## Generated and audited by tools/audit_vector_radio.py. No audio in the game pack.",
        "",
        f'const REVISION := "{SOURCE_REV}"',
        'const SOURCE := "https://raw.githubusercontent.com/Unborne-Fetus/Cracked/"+REVISION+"/audio/levels/"',
        'const MAX_BYTES := 13*1024*1024',
        "",
        "const TRACKS: Array[Array] = [",
    ]
    for stem in stems:
        title, artist, name, size, digest = entries[stem]
        lines.append(f'\t["{title}", "{artist}", "{name}", {size}, "{digest}"],')
    lines += [
        "]", "",
        "static func track_url(index: int) -> String:",
        "\treturn SOURCE + str(TRACKS[index][2]).uri_encode()", ""
    ]
    return "\n".join(lines)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Local checkout of the pinned Cracked revision")
    parser.add_argument("--write", action="store_true", help="Regenerate the pinned catalogue")
    args = parser.parse_args()
    generated = make_catalog(args.source)
    if args.write:
        PINNED.write_text(generated, encoding="utf-8")
    elif PINNED.read_text(encoding="utf-8") != generated:
        raise SystemExit("Pinned radio catalogue differs from the authorized recordings")
    print(f"CATALOGUE PASS: all 22 recordings match the pinned source master hashes ({SOURCE_REV})")
