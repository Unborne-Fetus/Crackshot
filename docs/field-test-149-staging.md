# Field Test 149 staging — not a release

Priority: exact approved 07 Bronze Marshal (full_lower_marshal_v2.glb, 3,018,372 bytes).
Place it at art/player/bronze_marshal.glb before enabling the release. Imported
model contains 19 joints and 12 clips: idle, walk, sprint, crouch, crouch_walk,
jump, fall, land, slide, aim, climb, ride. The first-person import filters the
fps_lower_ material surfaces; gallery uses the full mesh. Existing arms, camera,
collision and gameplay remain independent. Native visual checks are required
for scale, materials, skin, crouch, landing, action and camera clearance.

After adding the asset, import in Godot and regenerate
assets/workshop_specimens.res with tools/bake_workshop_models.gd (the existing
field_suit catalog ID is deliberately retained). Verify distant and near
previews, first-person arms and lower body, browser/Windows exports, and all
12 clips; aim, climb and ride still need explicit action wiring/visual checks.

Report candidates implemented in this staging commit, not runtime verified:
- v147 a94c2f3c7f5d942bcba570f263847cba: inward-facing mounts.
- v148 51a9e8622379ecad35a1b8c5d1f005d4: pickup cue and on-demand eligible detail.
- v147 f46984f11778195c80e810765395176c: visible elevator door seam.
- v147 3a267a9a63a3e15dae037870a029916a: dismount before riding, prevent mounting on lift.
- v147 bdbb16edf6d876c0a71fee21642715f1: stronger flat slide deceleration.

Not fixed yet: miniature route/structures, two-sided elevator, day/night mat,
gallery bike mirrors, taller displays, ladder location, and wider museum/audio/
flora/fauna requests. Do not publish until roughly ten genuine report fixes and
the exact Marshal asset are integrated and verified. Main remains v148.


## Asset transfer verified
The approved `full_lower_marshal_v2.glb` is now stored at `art/player/bronze_marshal.glb` (3,018,372 bytes). SHA-256: `ed18bbb57d678e67f40cecc3ee1db3d757b5c272e8d093f8b6bd89533fd89164`. Git blob: `75bde74eb0ee450fbbaae4c0f63549c6f57d9c70`. The original Blender export script is included for provenance; it requires the source Blender scene. Runtime validation remains pending.
