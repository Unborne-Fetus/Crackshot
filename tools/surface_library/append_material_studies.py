"""Append the 11 approved PBR studies into the original atlas' empty slots.

Run after pack_game_surface_atlas.py with the approved Crackshot-12-Texture-Maps.zip.
The separately rendered, translucent Blue Brine Ice deliberately isn't a slot here.
"""
import argparse
import io
import json
from pathlib import Path
from zipfile import ZipFile

from PIL import Image
from pack_game_surface_atlas import CELL, COLS, ROWS, rim

FINISHES = (
    ("fabrication", "braided-indigo-insulation", "Braided indigo insulation", "Fabric"),
    ("fabrication", "celadon-enamel-tile", "Celadon enamel tile", "Architecture"),
    ("field", "cracked-iron-clay", "Cracked iron clay", "Ground"),
    ("reactive", "emberglass-aggregate", "Emberglass aggregate", "Volcanic"),
    ("fabrication", "hammered-nickel", "Hammered nickel", "Metals"),
    ("reactive", "iridescent-prismite", "Iridescent prismite", "Terrain"),
    ("reactive", "layered-amber-resin", "Layered amber resin", "Fabrication"),
    ("field", "orchid-vein-slate", "Orchid-vein slate", "Terrain"),
    ("fabrication", "patinated-bronze", "Patinated bronze", "Metals"),
    ("reactive", "rose-ash-terrazite", "Rose-ash terrazite", "Architecture"),
    ("field", "verdigris-pumice", "Verdigris pumice", "Terrain"),
)
MAPS = dict(albedo="base-color", normal="normal", orm="orm", emission="emission")
BASE_COUNT = 69

def append(zip_path, output, registry):
    manifest_path = output / "materials.json"
    manifest = json.loads(manifest_path.read_text())
    expected = [
        dict(id=BASE_COUNT+i, key=slug.replace("-", "_"), name=name, family=family,
             emission=slug == "emberglass-aggregate")
        for i, (_, slug, name, family) in enumerate(FINISHES)
    ]
    if len(manifest) not in (BASE_COUNT, COLS*ROWS) or (
            len(manifest) != BASE_COUNT and manifest[BASE_COUNT:] != expected):
        raise ValueError("Incompatible catalog; don't overwrite existing populated slots")
    with ZipFile(zip_path) as source:
        atlases = {}
        for channel, filename in MAPS.items():
            atlas = Image.open(output / f"atlas_{channel}.png").convert("RGB")
            if atlas.size != (COLS*CELL, ROWS*CELL):
                raise ValueError(f"Unexpected atlas size: {atlas.size}")
            for (group, slug, _, _), item in zip(FINISHES, expected):
                entry = f"{group}/{slug}/{filename}.png"
                if channel == "emission" and not item["emission"]:
                    continue
                image = Image.open(io.BytesIO(source.read(entry))).convert("RGB")
                if image.size != (384, 384):
                    raise ValueError(f"Unexpected source size: {entry} {image.size}")
                index = item["id"]
                atlas.paste(rim(image, channel == "normal"), (index % COLS * CELL, index // COLS * CELL))
            atlases[channel] = atlas
    for channel, atlas in atlases.items():
        atlas.save(output / f"atlas_{channel}.png", compress_level=7, optimize=True)
    manifest = manifest[:BASE_COUNT] + expected
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n")
    gdscript = registry.read_text()
    profile = (gdscript[:gdscript.index("const IDS:")]
               .replace("Stable alphabetical material IDs", "Stable append-only material IDs"))
    for field, name, kind in (("key", "IDS", "StringName"), ("name", "NAMES", "String"),
                               ("family", "FAMILIES", "String")):
        prefix = "&" if kind == "StringName" else ""
        value = "".join("\t" + prefix + json.dumps(row[field], ensure_ascii=False) + ",\n" for row in manifest)
        profile += f"const {name}: Array[{kind}] = [\n{value}]\n"
    registry.write_text(profile + gdscript[gdscript.index("const ATLAS_PATH"):])
    print(f"Appended {len(expected)} approved finishes; {len(manifest)} total, existing atlas dimensions unchanged.")

if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("source_zip", type=Path)
    cli.add_argument("--atlas", type=Path, default=Path("art/surface_library"))
    cli.add_argument("--registry", type=Path, default=Path("scripts/surface_catalog.gd"))
    args = cli.parse_args()
    append(args.source_zip, args.atlas, args.registry)
