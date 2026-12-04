"""Reference-inspired, original Crackshot PBR maps. No third-party bitmap input.

python tools/bake_crackshot_finishes.py out [--size 512]
Requires numpy and Pillow. At default, bake high-resolution close-up studies.
Use --size 512 for a smaller Web texture budget. No runtime generators needed.
"""
import argparse
from itertools import chain
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import bake_meridian_metals as kit
import crackshot_finish_variants as expansion

def produce():
    X, Y = kit.X, kit.Y
    s = kit.smooth
    color = kit.lerp_color
    p = kit.periodic
    broad = p(5,5,14)
    med = p(21,19,34)
    grit = p(101,126,237)
    fine = p(min(330,kit.SIZE//2),min(337,kit.SIZE//2),91)
    m = .61*broad+.28*med+.11*grit
    weather = s(.06,.45,.7*broad+.3*med)
    z = np.zeros_like(X)
    flat = 1+z
    clamp = lambda v: np.clip(v,0,1)
    def tint(rgb, val): return np.asarray(rgb)*val[...,None]
    def sample(label,key,c,r,h,ao=flat,metal=z,**values):
        return (label,key,clamp(c),clamp(r+z),clamp(metal+z),clamp(ao),h,values)
    # Nearest sites and their boundaries from a torus-wrapped jittered lattice.
    def cells(nx,ny,seed,jitter=.36):
        rng=np.random.default_rng(seed)
        points=rng.uniform(-jitter,jitter,(ny,nx,2))
        ids=rng.uniform(-1,1,(ny,nx))
        x=(X+p(7,7,seed+1)*.014)*nx
        y=(Y+p(8,9,seed+2)*.014)*ny
        ix,iy=np.floor(x).astype(int),np.floor(y).astype(int)
        d1=np.full_like(X,99.); d2=d1.copy(); tag=z.copy()
        for j in (-1,0,1):
            for i in (-1,0,1):
                gx,gy=ix+i,iy+j
                v=points[gy%ny,gx%nx]
                d=np.hypot(gx+.5+v[...,0]-x,gy+.5+v[...,1]-y)
                closer=d<d1
                d2=np.where(closer,d1,np.minimum(d2,d))
                d1=np.minimum(d1,d)
                tag=np.where(closer,ids[gy%ny,gx%nx],tag)
        return d1,d2-d1,tag
    wood_warp=p(5,8,619)*.022+p(9,17,622)*.007
    knot=p(8,19,627)
    fibers=np.sin(np.pi*2*(Y+wood_warp+knot*.006)*52)
    grain=.46*p(6,160,23)+.33*p(24,70,24)+.21*fibers
    pores=s(.30,.76,p(19,254,53)*.66+.27*grain)
    def boards(x,y,nx,ny,stagger=False):
        row=np.floor(y*ny).astype(int)
        u=(x*nx+(.5*(row%2) if stagger else 0))%1
        v=(y*ny)%1
        return np.minimum(np.minimum(u,1-u),np.minimum(v,1-v)),row
    plank,_=boards(X,Y,2,6,True)
    lip=s(.012,.065,plank)
    longwood=tint([.64,.411,.216],.92+.24*grain+.16*broad-.09*pores)
    yield 'Wood', sample('Oiled grain','oiled_wood',longwood,.36+.11*grain,.75*grain+.09*fine)
    peel=s(.29,.59,.55*p(13,58,29)+.22*grain+.31*broad)
    painted=color(tint([.30,.48,.47],.91+.13*med),longwood,peel)
    yield 'Wood',sample('Chipped painted boards','painted_wood',color([.16,.17,.16],painted,lip),.46+.32*peel+.16*(1-lip),.61*lip+.41*grain-.28*peel,.61+.39*lip)
    px=(X+Y)%1; py=(Y-X)%1
    for pattern in ('staggered','diagonal'):
        q,_=boards(X,Y,3,12,True) if pattern=='staggered' else boards(px,py,3,12,True)
        rim=s(.012,.049,q)
        shade=p(13,12,351)
        base=tint([.62,.39,.20],.94+.16*grain+.2*shade)
        yield 'Wood',sample(pattern.capitalize()+' parquet','parquet_'+pattern,color([.18,.105,.055],base,rim),.35+.09*shade+.22*(1-rim),.48*rim+.35*grain,.7+.3*rim)
    d,b,tag=cells(8,8,600)
    bevel=s(.033,.225,b+.038*grit+.026*med)
    rock=tint([.45,.43,.414],.84+.22*tag+.14*med+.1*grit)
    for variant,moss in [('dry',z),('mossed',s(-.09,.28,m)*(.46+.48*(1-bevel)))]:
        a=color([.20,.191,.158],rock,bevel)
        a=color(a,[.26,.314,.177],moss)
        yield 'Ground',sample(variant.capitalize()+' cobbles','cobble_'+variant,a,.58+.23*(1-bevel)+.07*grit,.97*bevel-.39*d+.25*med+.12*grit,.57+.43*bevel)
    d2,b2,tag2=cells(10,11,109)
    crack=1-s(.009,.040,b2+.018*grit)
    chips=s(.46,.83,grit*.85+fine*.3)
    dry_clay=tint([.44,.305,.21],.9+.37*m+.09*fine)
    yield 'Ground',sample('Dry clay','dry_clay',color(dry_clay,[.23,.15,.11],crack*.64),.86+.065*med,.60*m+.14*grit-.41*crack,1-.26*crack)
    wet=s(-.24,-.13,m)
    puddle=1-wet
    wetclay=color(tint([.39,.255,.165],.88+.2*m),[.17,.126,.107],puddle)
    mudh=np.maximum(-.14,m)*2+.21*wet*grit+.1*wet*fine
    yield 'Ground',sample('Clay and puddles','puddled_clay',wetclay,.105+.61*wet+.06*grit*wet,mudh,1-.14*crack*wet)
    swamp=s(-.19,.26,.59*broad+.41*med)
    algae=s(.11,.32,.72*med+.28*grit)*swamp
    yield 'Ground',sample('Swamp silt','swamp_silt',color(color([.12,.152,.115],[.31,.32,.187],swamp),[.24,.34,.16],algae),.17+.52*swamp,.83*swamp+.24*med*swamp+.23*grit*swamp,.82+.18*swamp)
    sandwaves=np.sin(2*np.pi*(Y*13+.38*np.sin(2*np.pi*X)+.77*broad))
    yield 'Ground',sample('Rippled sand','rippled_sand',tint([.66,.44,.27],.94+.10*sandwaves+.14*broad+.08*fine),.82+.08*grit,.55*sandwaves+.21*fine+.49*m)
    rubble=s(.10,.51,.7*med+.37*grit)
    yield 'Ground',sample('Mud with stone','mud_rock',color(wetclay,tint([.45,.42,.39],.88+tag*.16+.2*med),rubble),.15+.57*np.maximum(wet,rubble),mudh+1.0*rubble,1-.26*rubble*(1-puddle))
    snow=s(-.13,.26,.65*broad+.35*med)
    yield 'Terrain',sample('Snow over rock','snowy_rock',color(rock,tint([.84,.87,.895],.94+.08*grit),snow),.74+.12*snow,.39*snow+.76*bevel*(1-snow)+.32*med+.1*grit,.68+.32*np.maximum(snow,bevel))
    yield 'Terrain',sample('Wind-packed snow','wind_snow',tint([.86,.89,.92],.96+.05*sandwaves+.05*m),.79+.13*med,.5*sandwaves+.4*m+.14*fine)
    ice=s(-.31,.04,m)
    yield 'Terrain',sample('Frozen mud','frozen_mud',color([.57,.64,.675],dry_clay,ice),.23+.54*ice+.13*crack,1.0*m-.27*crack+.3*ice*grit,1-.23*crack)
    stratum=np.sin(np.pi*2*(Y*17+X*2+1.1*broad+.4*med))
    layer=s(-.60,.35,stratum)
    yield 'Terrain',sample('Layered cliff','layered_rock',tint([.46,.406,.355],.67+.29*layer+.17*med+.1*grit),.74+.12*med,.88*layer+.58*m+.36*grit,.67+.33*layer)
    _, cleft, face = cells(6, 4, 431, .45)
    split=s(.011,.19,cleft+.064*med+.025*grit)
    lamina=np.sin(2*np.pi*(X*7+Y*13+.67*broad+.21*face))
    yield 'Terrain',sample('Fractured basalt','fractured_rock',color([.105,.102,.114],tint([.33,.32,.35],.96+.22*face+.32*m+.11*grit+.14*lamina),split),.71+.16*med,1.46*split+.69*m+.34*grit+.35*lamina,.57+.43*split)
    for name,wetness in [('dry',z),('wet',1-s(-.21,.21,m))]:
        asphalt=tint([.33,.325,.31],.93+.21*grit+.12*fine+.14*m-.27*wetness)
        yield 'Architecture',sample(name.capitalize()+' cracked asphalt','asphalt_'+name,color(asphalt,[.105,.095,.085],crack*.76),.84-.59*wetness+.08*grit-.1*crack,.6*grit*(1-.65*wetness)+.24*fine-.72*crack,1-.26*crack)
    q,_=boards(X,Y,6,6)
    square=s(.018,.084,q)
    checks=(np.floor(X*6)+np.floor(Y*6))%2
    for name,c in [('porcelain',color([.78,.753,.703],[.33,.38,.4],checks*.7)),('ceramic',tint([.60,.405,.257],.96+.26*m+.10*med))]:
        yield 'Architecture',sample(name.capitalize()+' tiles',name+'_tile',color([.16,.151,.135],c,square),.22+.15*m+.64*(1-square),.69*square+.10*m,.57+.43*square)
    ridges=(np.floor(X*52)+np.floor(Y*52))%2
    rib=np.maximum(0,np.cos(2*np.pi*X*52))*np.maximum(0,np.cos(2*np.pi*Y*52))
    yield 'Architecture',sample('Grip rubber','rubber',tint([.23,.247,.256],.94+.17*rib-.025*ridges+.09*m),.71+.13*(1-rib)+.06*grit,.64*rib+.15*fine,.74+.26*rib)
    pin=s(.45,.92,.66*fine+.44*grit)
    yield 'Architecture',sample('Cast concrete','concrete',tint([.62,.58,.49],.91+.2*m+.105*grit-.23*pin),.77+.10*weather,.4*m+.21*grit-.32*pin,1-.54*pin)
    for variant,dirt in [('clean',z),('weathered',s(.07,.48,.47*broad+.35*med+.18*grit))]:
        # Actual transparency and glass edge reflection are separate runtime controls.
        yield 'Glass',sample(variant.capitalize()+' glass','glass_'+variant,color([.62,.77,.80],[.53,.55,.51],dirt),.075+.52*dirt,.09*dirt+.08*grit*dirt,opacity=.22,dirty=(variant=='weathered'))
    gp,_=boards(X,Y,4,10,True)
    uneven=gp+.015*grit+.016*med
    grout=s(.013,.097,uneven)
    course=np.fmod(np.floor(Y*10)*.39+np.floor((X*4+(.5*(np.floor(Y*10)%2))))*.57,1)
    for name,base in [('fired',[.61,.292,.156]),('sooted',[.345,.274,.224]),('mineral',[.54,.44,.345])]:
        brick=tint(base,.76+.28*course+.23*m+.14*grit+.10*fine)
        yield 'Architecture',sample(name.capitalize()+' brick','brick_'+name,color([.265,.248,.22],brick,grout),.65+.22*(1-grout)+.095*grit,.98*grout+.53*med+.2*grit,.54+.46*grout)
    # Preserve approved steel colors. Extra directional satin micrograins mostly
    # affect roughness and normals, not color, so wide shots stay quiet.
    hair=p(19,min(481,kit.SIZE//2),208)
    roll=p(5,145,244)
    for label,key,a,r,mt,ao,h in kit.make_maps():
        steel=key=='meridian_steel'
        yield 'Metals',sample(label,key,a,r+.017*hair if steel else r,h+.083*hair+.04*roll if steel else h,ao,mt)
    for label,key,base,rough in [
            ('Bead-blasted aluminum','aluminum',[.65,.70,.73],.37),
            ('Bright chrome','chrome',[.72,.74,.77],.105),
            ('Gold alloy','gold',[.80,.63,.28],.235),
            ('Rolled copper','copper',[.73,.411,.263],.28)]:
        amount = 0.09 if key=='chrome' else 0.32 if key=='aluminum' else 1.0
        relief = amount*(.23*roll+.16*hair)+(.19 if key=='aluminum' else .04 if key=='chrome' else .10)*grit
        yield 'Metals',sample(label,key,tint(base,.97+.034*m+amount*(.035*roll+.012*hair)),rough+.06*m+amount*.029*hair,relief,flat,.97)
    _,_,spangle=cells(16,17,771)
    yield 'Metals',sample('Galvanized zinc','galvanized',tint([.58,.625,.64],.96+.17*spangle+.045*m),.35+.105*spangle+.035*grit,.31*spangle+.12*grit,flat,.9)

def bake(dest,res):
    kit.SIZE=res
    kit.Y,kit.X=(np.mgrid[:res,:res]+.5)/res
    dest.mkdir(parents=True,exist_ok=True)
    rows={}
    manifest={}
    for group,data in chain(produce(),expansion.additions()):
        label,key,base,rough,metal,ao,h,options=expansion.close_detail(group,data)
        # Central derivatives compare equal world-space distances at either bake size.
        normal=kit.normal(h*res/512)
        orm=np.stack([ao,rough,metal],axis=-1)
        source={name:a for name,a in [('albedo',base),('normal',normal*.5+.5),('orm',orm)]}
        for kind,a in source.items():
            assert np.isfinite(a).all() and a.min()>=0 and a.max()<=1,(key,kind)
            cross=max(np.mean(abs(a[:,0]-a[:,-1])),np.mean(abs(a[0]-a[-1])))
            row_jump=np.mean(abs(np.diff(a,axis=0)),axis=tuple(range(1,a.ndim)))
            col_jump=np.mean(abs(np.diff(a,axis=1)),axis=(0,) if a.ndim==2 else (0,2))
            local=max(np.quantile(row_jump,.995),np.quantile(col_jump,.995))
            assert cross < max(.035,1.65*local),(key,kind,cross,local)
            kit.pil(a).save(dest/(key+'_'+kind+'.png'),compress_level=2)
        assert np.allclose(np.linalg.norm(normal,axis=-1),1.0,atol=.0001)
        assert key=="glass_clean" or np.ptp(rough)>.015,(key,'roughness contains no detail')
        manifest[key]={'family':group,'name':label,'texture_size':res,**options}
        sphere=kit.shade_sphere(base,rough,metal,ao,normal,size=232)
        # Preview the glass as a tinted pane over a checker, explicitly not opaque paint.
        if group=='Glass':
            yy,xx=np.mgrid[:232,:232]
            mask=(xx-115.5)**2+(yy-115.5)**2<99**2
            check=np.where(((xx//15+yy//15)%2)==0,.18,.34)
            rgb=np.asarray(sphere)/255
            transmit=(.61 if options['dirty'] else .82)
            sphere=kit.pil(np.where(mask[...,None],rgb*.48+check[...,None]*transmit,rgb))
        if options.get('variant_set') == 'detail':
            rows.setdefault(group,[]).append((label,sphere))
    for categories,name in [
        (['Metals','Wood'],'crackshot-v3-metals-wood'),
        (['Ground','Terrain'],'crackshot-v3-ground-terrain'),
        (['Architecture','Glass'],'crackshot-v3-architecture-glass')]:
        ordered=[(g,items) for g,items in rows.items() if g in categories]
        height=90+sum(45+((len(items)+3)//4)*269 for g,items in ordered)
        board=Image.new('RGB',(1024,height),'#101820')
        draw=ImageDraw.Draw(board)
        font=ImageFont.truetype('DejaVuSans.ttf',16)
        heading=ImageFont.truetype('DejaVuSans.ttf',29)
        draw.text((25,19),'CRACKSHOT  /  MATERIAL DETAIL PASS',font=heading,fill='#e4eaeb')
        draw.text((26,61),'Baked PBR maps · matched lighting · offline swatches, not a game capture',font=font,fill='#a6b6c3')
        y=91
        for group,items in ordered:
            draw.text((25,y+10),group.upper(),font=font,fill='#dbb279')
            y+=36
            for i,(label,sphere) in enumerate(items):
                x=26+(i%4)*250; py=y+(i//4)*269
                board.paste(sphere,(x,py))
                draw.text((x+8,py+239),label,font=font,fill='#e4eaeb')
            y+=((len(items)+3)//4)*269+9
        board.save(dest/(name+'.png'))
    (dest/'materials.json').write_text(json.dumps(manifest,indent=2)+'\n')
    print(f'{len(manifest)} materials; {3*len(manifest)} tileable PNG maps at {res}×{res}')

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('out',type=Path)
    parser.add_argument('--size',type=int,choices=(512,1024),default=1024)
    args=parser.parse_args()
    bake(args.out,args.size)
