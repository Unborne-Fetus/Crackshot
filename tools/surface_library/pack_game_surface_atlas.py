"""Pack the individually authored finish generators into four bounded game atlases.

Requires the original v3 bank and polished addendum generators beside this file.
512 source -> 112 tile interior + eight repeating texels on each side.
"""
import argparse
import json
from itertools import chain
from pathlib import Path
import numpy as np
from PIL import Image
import bake_meridian_metals as kit
from bake_crackshot_finishes import produce
from crackshot_finish_variants import additions, close_detail
from refined_surface_models import surfaces

COLS,ROWS,CELL,GUTTER=8,10,128,8
TILE=CELL-2*GUTTER

def old_maps():
    for group,item in chain(produce(),additions()):
        label,key,base,rough,metal,ao,h,opts=close_detail(group,item)
        yield group,label,key,base,rough,metal,ao,h,None

def rim(img,normal=False):
    if normal:
        n=np.asarray(img.resize((TILE,TILE),Image.Resampling.LANCZOS)).astype(float)/255*2-1
        pix=np.uint8((kit.normalize(n)*.5+.5)*255+.5)
    else:
        pix=np.asarray(img.resize((TILE,TILE),Image.Resampling.LANCZOS))
    return Image.fromarray(np.pad(pix,((GUTTER,GUTTER),(GUTTER,GUTTER),(0,0)),mode='wrap'))

def emit(out,script):
    kit.SIZE=512
    kit.Y,kit.X=(np.mgrid[:512,:512]+.5)/512
    materials=sorted(chain(old_maps(),surfaces()),key=lambda row:row[2])
    assert len(materials)==69 and len({row[2] for row in materials})==69
    manifest=[]
    for i,row in enumerate(materials):
        g,label,key,*_=row
        manifest.append(dict(id=i,key=key,name=label,family=g,emission=row[-1] is not None))
    # Write stable public registry first so parallel game logic can use it.
    with script.open('w') as f:
        f.write('extends RefCounted\n## Stable alphabetical material IDs for rendering, workshops and contact audio.\n')
        for field,gname,typ in [('key','IDS','StringName'),('name','NAMES','String'),('family','FAMILIES','String')]:
            vals=',\n'.join('\t'+('&' if typ=='StringName' else '')+json.dumps(m[field],ensure_ascii=False) for m in manifest)
            f.write(f'const {gname}: Array[{typ}] = [\n{vals},\n]\n')
        f.write('const ATLAS_PATH := "res://art/surface_library/"\nstatic var _atlas_bound := false\n\n')
        f.write('static func id(key: StringName) -> int:\n\treturn IDS.find(key)\n\n')
        f.write('static func apply_render_atlases() -> void:\n\tif _atlas_bound:\n\t\treturn\n\t_atlas_bound = true\n\tfor channel: String in ["albedo","orm","normal","emission"]:\n\t\tvar atlas: Texture2D = load(ATLAS_PATH+"atlas_"+channel+".png")\n\t\tRenderingServer.global_shader_parameter_set(StringName("crackshot_surface_"+channel),atlas)\n')
        f.write('\nstatic func finish(material: ShaderMaterial, key: StringName, amount: float, tiles_per_meter: float) -> void:\n\tmaterial.set_shader_parameter(&"surface_material_id", id(key))\n\tmaterial.set_shader_parameter(&"surface_material_mix", amount)\n\tmaterial.set_shader_parameter(&"surface_material_scale", tiles_per_meter)\n')
    (out/'materials.json').write_text(json.dumps(manifest,indent=2)+'\n')
    print('Catalog ready:',len(manifest),flush=True)
    atlases={k:Image.new('RGB',(COLS*CELL,ROWS*CELL)) for k in ('albedo','orm','normal','emission')}
    for i,row in enumerate(materials):
        g,label,key,base,rough,metal,ao,h,glow=row
        normal=kit.normal(h)
        selected={'albedo':base,'orm':np.stack([ao,rough,metal],axis=-1),'normal':normal*.5+.5}
        if glow is not None: selected['emission']=glow
        for k,a in selected.items():
            assert np.isfinite(a).all() and np.min(a)>=0 and np.max(a)<=1,(key,k)
            atlases[k].paste(rim(kit.pil(a),k=='normal'),((i%COLS)*CELL,(i//COLS)*CELL))
    for k,im in atlases.items(): im.save(out/('atlas_'+k+'.png'),compress_level=7,optimize=True)
    print('4 game atlases:',sum(p.stat().st_size for p in out.glob('atlas_*.png')),'bytes')

if __name__=='__main__':
    args=argparse.ArgumentParser()
    args.add_argument('out',type=Path);args.add_argument('registry',type=Path)
    a=args.parse_args();emit(a.out,a.registry)
