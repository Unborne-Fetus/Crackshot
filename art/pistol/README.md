# Colt Navy handgun

`colt_navy_source.glb` is the user's supplied **Colt NAVY.glb**, preserved
unchanged. Its metadata identifies ImageToStl.com as the converter; it does
not identify an original artist or license.

`blondie_navy.glb` uses that geometry, with fitted game coordinates, named
parts, corrected shading normals and bilateral raised silver snake inlays.
The finish follows the supplied Blondie reference: blued octagonal barrel
and cylinder, mottled case-hardened frame and loading lever, aged brass
trigger guard/backstrap, oiled walnut and silver snakes.

Rebuild with `blender -b --python tools/finish_colt_navy.py` from the project
root. The source needs no textures or UVs: `colt_navy_finish.gdshader` adds
object-space wood grain, restrained case colors and metal surface detail.
The exported GLB also contains ordinary PBR material colors for other viewers.

The live handgun, its dual-wield copy and Workshop specimens share the art.
Hammer/cylinder motion and a stylized spare-cylinder exchange are cosmetic;
the existing weapon role, ammunition, reload timer and combat rules remain.
