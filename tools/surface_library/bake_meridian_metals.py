"""Original, tileable Meridian finish maps and a CPU material swatch.

Python 3 + numpy + Pillow. No reference pixels, photos or external assets.
Usage: python tools/bake_meridian_metals.py /tmp/meridian-metals
Each material exports sRGB albedo, RGB tangent normal, and linear ORM
(R=occlusion, G=roughness, B=metalness).
"""
from pathlib import Path
import argparse
import numpy as np
from PIL import Image, ImageDraw, ImageFont

SIZE = 512
Y, X = np.mgrid[:SIZE, :SIZE] / SIZE


def periodic(nx, ny, seed):
    rng = np.random.default_rng(seed)
    grid = rng.uniform(-1, 1, (ny, nx))
    x, y = X * nx, Y * ny
    i, j = x.astype(int), y.astype(int)
    tx, ty = x-i, y-j
    tx, ty = tx*tx*(3-2*tx), ty*ty*(3-2*ty)
    return ((1-ty)*((1-tx)*grid[j % ny, i % nx]+tx*grid[j % ny, (i+1) % nx])
            +ty*((1-tx)*grid[(j+1) % ny, i % nx]+tx*grid[(j+1) % ny, (i+1) % nx]))


def smooth(lo, hi, value):
    f = np.clip((value-lo)/(hi-lo), 0, 1)
    return f*f*(3-2*f)


def lerp_color(a, b, p):
    return np.asarray(a)+(np.asarray(b)-a)*np.asarray(p)[..., None]


def make_maps():
    patch = periodic(5, 5, 712)
    small = periodic(47, 43, 744)
    micro = periodic(118, 108, 635)
    roller = periodic(7, 93, 905)
    brush = periodic(32, 221, 139)*.52+roller*.48
    noise = .67*periodic(5, 6, 301)+.23*periodic(13, 16, 390)+.09*periodic(48, 61, 654)+.05*micro
    ox = smooth(.19, .33, noise)
    rind = smooth(.13, .24, noise)*(1-ox*.65)
    pits = smooth(.49, .92, .77*small+.31*micro)
    chips = smooth(.38, .52, noise+.09*small) * smooth(.08,.51,patch+.14*small)
    steel = np.array([.59,.64,.65])*(.96+.055*roller+.033*brush+.038*patch)[..., None]
    yield ("Brushed steel", "meridian_steel", steel, .29+.055*brush+.06*patch,
           np.ones_like(patch)*.96, 1-.04*pits, .105*brush+.034*micro)
    enamel = np.array([.67,.472,.189])*(.99+.053*patch+.037*small)[...,None]
    enamel = lerp_color(enamel, [.45,.49,.50], chips*.92)
    yield ("Satin-painted steel", "meridian_enamel", enamel,
           np.clip(.36+.08*patch+.16*chips+.037*small,.235,.68),
           .035+.83*chips, 1-.07*pits-.11*chips, .10*small+.125*micro-.36*chips)
    rust = lerp_color([.299,.115,.063], [.56,.285,.124], smooth(-.21,.39,small*.6+patch*.56))
    oxidized = lerp_color(steel*.78,rust,ox)
    oxidized = lerp_color(oxidized,[.27,.22,.18],rind*.29)
    yield ("Oxidized steel", "meridian_oxide", oxidized,
           .38+.34*ox+.075*rind+.065*small, .92*(1-ox)+.045*ox, 1-.18*ox-.13*pits*ox,
           .12*micro+.36*ox+.17*rind+.15*small*ox)


def normal(height):
    dx = (np.roll(height,-1,1)-np.roll(height,1,1))*.62
    dy = (np.roll(height,-1,0)-np.roll(height,1,0))*.62
    n = np.stack([-dx,-dy,np.ones_like(dx)],axis=-1)
    return n/np.linalg.norm(n,axis=-1,keepdims=True)


def pil(rgb):
    return Image.fromarray(np.uint8(np.clip(rgb,0,1)*255+.5))


def normalize(v):
    return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-8)


def tile_sample(m, u, v):
    u, v = u*SIZE, v*SIZE
    x, y = np.floor(u).astype(int), np.floor(v).astype(int)
    a, b = u-x, v-y
    if m.ndim==3:
        a, b=a[...,None],b[...,None]
    i,j,k,l=x%SIZE,y%SIZE,(x+1)%SIZE,(y+1)%SIZE
    return (1-b)*((1-a)*m[j,i]+a*m[j,k])+b*((1-a)*m[l,i]+a*m[l,k])


def shade_sphere(albedo, roughmap, metalmap, ao, normalmap, size=336):
    y, x = (np.mgrid[:size,:size]+.5)/size*2-1
    x, y=x/.86,-y/.86
    valid=(x*x+y*y)<=1
    z=np.sqrt(np.maximum(0,1-x*x-y*y))
    n=np.stack([x,y,z],axis=-1)
    u=.5+np.arctan2(x,z)/(2*np.pi)
    v=.5-np.arcsin(np.clip(y,-1,1))/np.pi
    tile_u,tile_v=u*1.7+.17,v*1.7+.10
    base=tile_sample(albedo,tile_u,tile_v)**2.2
    rough=tile_sample(roughmap,tile_u,tile_v)
    metal=tile_sample(metalmap,tile_u,tile_v)[...,None]
    occl=tile_sample(ao,tile_u,tile_v)[...,None]
    detail=tile_sample(normalmap,tile_u,tile_v)
    tangent=normalize(np.stack([z,np.zeros_like(z),-x],axis=-1))
    bitangent=np.cross(n,tangent)
    n=normalize(n*detail[...,2,None]+tangent*detail[...,0,None]+bitangent*detail[...,1,None])
    view=np.array([0,0,1])
    f0=.04*(1-metal)+base*metal
    rim=(1-np.clip(n[...,2,None],0,1))**3
    rgb=base*(1-metal)*.42*occl+f0*(.19+.23*rim)
    lights=[((-.41,.66,.58),(1.31,1.15,.86),1.0,.075),
            ((.68,.23,.65),(.50,.85,1.32),.8,.10),
            ((.03,-.56,.82),(.78,.87,.89),.46,.14),
            ((-.75,-.15,.54),(1.18,.64,.37),.42,.07)]
    for direction,col,energy,area in lights:
        l=normalize(np.array(direction))
        half=normalize(l+view)
        ndotl=np.clip(n@l,0,1)
        ndoth=np.clip(n@half,0,1)
        rough2=rough*rough+area
        spread=np.maximum(0.,2/(rough2*rough2)-2)
        glow=ndoth**spread / np.maximum(.105,rough2*.81)
        rgb+=energy*np.asarray(col)*(base*(1-metal)*ndotl[...,None]*.64+
             f0*glow[...,None]*ndotl[...,None]*.73)
    rgb=1-np.exp(-1.34*rgb)
    bg=np.array([.062,.083,.104])+np.clip((y+.85),0,1)[...,None]*.025
    return pil(np.where(valid[...,None],rgb**(1/2.2),bg))


def main():
    args=argparse.ArgumentParser()
    args.add_argument("out",type=Path)
    opts=args.parse_args()
    dest=opts.out
    dest.mkdir(parents=True,exist_ok=True)
    board=Image.new("RGB",(1120,504),"#101820")
    draw=ImageDraw.Draw(board)
    font=ImageFont.truetype("DejaVuSans.ttf",20)
    heading=ImageFont.truetype("DejaVuSans.ttf",30)
    draw.text((35,19),"MERIDIAN  /  ORIGINAL MATERIAL STUDY",font=heading,fill="#e4eaeb")
    draw.text((36,63),"Same light, different finishes. CPU preview of baked texture maps.",font=font,fill="#a6b6c3")
    for i,(label,key,base,rough,metal,ao,h) in enumerate(make_maps()):
        n=normal(h)
        pil(base).save(dest/(key+"_albedo.png"))
        pil(n*.5+.5).save(dest/(key+"_normal.png"))
        pil(np.stack([ao,rough,metal],axis=-1)).save(dest/(key+"_orm.png"))
        x=35+i*357
        board.paste(shade_sphere(base,rough,metal,ao,n),(x,98))
        draw.text((x+13,446),label,font=font,fill="#e4eaeb")
        av=np.maximum(np.mean(abs(base[:,0]-base[:,-1])),np.mean(abs(base[0]-base[-1])))
        assert av<.024,(key,av)
        assert np.allclose(np.linalg.norm(n,axis=-1),1.0,atol=.001)
        print(f"{key}: roughness {np.quantile(rough,.05):.3f}–{np.quantile(rough,.95):.3f}; tiled-edge mean difference {av:.4f}")
    board.save(dest/"meridian-material-study.png")


if __name__=="__main__":
    main()
