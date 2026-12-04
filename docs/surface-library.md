# Surface Library

Open **Surface Workshop** from the main or pause menu to see all 80 finishes
on walkable and climbable surfaces. Pause to return without saving or migrating
the campaign checkpoint. Selected finishes are also applied to Meridian, road
decks and shoulders, terrain, tunnel sections and outpost masonry.

The material registry has stable append-only IDs aligned with the four 1024×1280
atlases and the 640 original movement cues (four steps and four climbing grips
per ID). On the next expansion append IDs or rebuild the registry, atlases and
audio bank together. The atlas uses 8×10 slots, 112×112 interiors, eight-pixel
wrapped padding and bounded sampler footprints. A small number of shared
textures serves every finish; game shaders fall back to the distant palette
where the near texture detail would alias.

Generate assets (Python NumPy/Pillow and Godot 4.7):

```sh
python tools/surface_library/pack_game_surface_atlas.py art/surface_library scripts/surface_catalog.gd
python tools/surface_library/append_material_studies.py Crackshot-12-Texture-Maps.zip
godot --headless --path . --script res://tools/bake_surface_foley.gd
```

Only active campaign time advances the finish weathering. The stock Hub
Polisher resets Meridian's finish, not the rest of the world; visual wear does
not modify damage, road grip, or collision. The volcanic materials glow only
where the authored heat mask is lit; their Workshop specimens are safe to use.

The eleven approved material studies occupy the original atlas's empty slots
69–79. The original IDs and atlas dimensions remain unchanged. The second bake
command uses the approved source archive.
Blue Brine Ice uses a separate translucent surface, not an opaque atlas slot.
