"""Construction-aware replacement for the ten addendum surfaces."""
import numpy as np
import bake_meridian_metals as kit

def surfaces():
    X,Y=kit.X,kit.Y
    n=kit.SIZE
    s,c,p=kit.smooth,kit.lerp_color,kit.periodic
    z=np.zeros_like(X)
    broad=p(6,7,176)
    mid=p(23,27,69)
    fine=p(97,101,237)
    micro=p(165,191,487)
    tone=.53*broad+.33*mid+.14*fine
    pore=s(.38,.86,.65*fine+.44*micro)
    def wave(a,b,w=0): return np.sin(2*np.pi*(a*X+b*Y+w))
    def tint(rgb,f): return np.asarray(rgb)*f[...,None]
    def build(group,name,key,b,r,h,m=0,ao=1,g=None):
        return group,name,key,np.clip(b,0,1),np.clip(r+z,0,1),np.clip(m+z,0,1),np.clip(ao+z,0,1),h,g
    def tiles(nx,ny,stagger=0.,xwarp=0.,ywarp=0.,seed=21):
        yy=Y*ny+.31+ywarp
        j=np.floor(yy).astype(int)
        xx=X*nx+.13+(j%2)*stagger+xwarp
        i=np.floor(xx).astype(int)
        raw=np.random.default_rng(seed).uniform(-1,1,(ny,nx))
        return xx%1,yy%1,raw[j%ny,i%nx]
    # Barrel roof: individual clay half-rounds, concave channel between
    # ridges, and overlapping lips with small low-frequency edge breaks.
    u,v,cell=tiles(5,7,.0,mid*.075,mid*.039,302)
    tooth=np.power(np.maximum(0,np.cos(np.pi*(u-.50))),2.6)
    lip=(1-s(.055,.19,v))*s(.012,.054,v)
    ledge=s(.011,.058,v)
    joint=s(.014,.055,np.minimum(u,1-u))
    firing=s(-.19,.28,tone+.24*cell)
    clay=c([.44,.202,.121],[.67,.361,.20],firing)
    clay*= (1+.085*cell+.14*mid+.047*fine-.11*pore)[...,None]
    clay=c([.23,.115,.079],clay,.45+.55*ledge*joint)
    yield build('Roof and utility','Rounded terracotta roof','terracotta_roof',clay,.59+.14*mid+.15*(1-ledge)+.11*pore,
          2.25*tooth+1.04*lip+.34*ledge+.19*fine-.24*pore,ao=.65+.35*ledge*joint)
    # Slate is much flatter, split into bevelled overlapping scale-like
    # units, with striations almost parallel to the cleavage.
    u,v,cell=tiles(6,8,.5,mid*.085+.039*fine,.095*mid+.030*fine,749)
    tip=(1-np.abs(u-.5)*2)**.68
    lip=v-(.10+(1-tip)*.27)
    cover=s(-.012,.069,lip)*s(.008,.045,np.minimum(u,1-u))
    micro_layers=p(13,143,903)*.58+p(33,62,604)*.42
    slab=c([.255,.272,.325],[.414,.433,.474],s(-.40,.55,.63*cell+.50*mid))
    albedo=c([.094,.11,.137],slab*(.96+.11*micro_layers+.09*fine)[...,None],cover*.86)
    yield build('Roof and utility','Overlapping slate shingles','slate_shingles',albedo,.69+.17*(1-cover)+.11*micro_layers,
          1.20*cover+.66*cover*v+.31*micro_layers+.17*mid,ao=.49+.51*cover)
    # Manufactured surfaces stay square. Wafer lines are local to each
    # cell and quieter than the bus bars. Glass stays smooth.
    u,v,cell=tiles(5,4,seed=498)
    corner=np.hypot(np.maximum(np.abs(u-.5)-.414,0),np.maximum(np.abs(v-.5)-.414,0))
    glass=1-s(.054,.077,corner)
    fingers=1-s(.015,.063,np.abs((v*15+.25)%1-.5))
    bar=1-s(.006,.015,np.minimum(np.abs(u-.32),np.abs(u-.67)))
    ink=tint([.091,.181,.283],.95+.18*cell+.075*mid+.035*fine)
    ink=c(ink,[.32,.40,.46],fingers*.25+bar*.37)
    substrate=c([.215,.229,.251],ink,glass)
    yield build('Roof and utility','Photovoltaic cell glass','solar_cell_grid',substrate,.125+.052*mid+.34*(1-glass)+.023*fine,
          .30*glass+.045*bar+.028*fingers+.015*micro,.095+.24*bar,ao=.84+.16*glass)

    # Explicit raised yarns and under-crossings, rather than crossing high-frequency sine fields.
    def cloth(nx,ny,twill):
        x=X*nx+.08*mid+.031*fine; y=Y*ny+.08*mid+.027*fine
        u=x%1; v=y%1
        i=np.floor(x).astype(int); j=np.floor(y).astype(int)
        warp=np.sqrt(np.maximum(0,1-((u-.5)/.515)**2))
        weft=np.sqrt(np.maximum(0,1-((v-.5)/.515)**2))
        order=(i+j)%4 if twill else (i+j)%2
        warp_top=(order!=0).astype(float) if twill else (order==0).astype(float)
        # Blend only at the corner where a yarn is actually bending below.
        high=warp_top*warp+(1-warp_top)*weft
        low=(1-warp_top)*warp+warp_top*weft
        profile=high*.72+low*.20
        foot=s(.07,.8,high)
        lines=p(nx//2,min(n//3,ny*3),848)
        cross=p(min(n//3,nx*3),ny//2,847)
        thread=lines*warp_top+cross*(1-warp_top)
        nap=s(.31,.75,.37*fine+.65*micro)
        return warp_top,profile,foot,thread,nap
    top,h,ao,yarn,nap=cloth(56,52,True)
    denim=c([.290,.345,.401],[.142,.208,.306],top*.74)
    denim*= (.84+.20*ao+.105*yarn+.13*tone+.07*nap)[...,None]
    yield build('Fabric','Diagonal indigo twill','indigo_twill',denim,.76+.11*nap+.08*(1-ao),
          .72*h+.19*yarn+.23*nap,ao=.68+.32*ao)
    top,h,ao,yarn,nap=cloth(46,42,False)
    canvas=c([.51,.453,.344],[.65,.574,.434],.35+.32*top+.14*tone)
    canvas*= (.84+.20*ao+.105*yarn+.20*tone+.06*nap)[...,None]
    yield build('Fabric','Coarse woven canvas','woven_canvas',canvas,.84+.11*(1-ao)+.04*nap,
          .83*h+.19*yarn+.24*nap,ao=.66+.34*ao)

    # Individually tapered, curved leaves with shared canopy density and
    # deterministic wrap. Pixel neighborhoods are bounded, not full stamps.
    def blades(dry):
        rng=np.random.default_rng(5891 if dry else 16432)
        base=tint([.211,.159,.118] if dry else [.165,.169,.127],
                  .93+.21*tone+.12*fine)
        height=.38*tone+.16*fine
        crown=np.zeros_like(X)
        for _ in range(5850 if dry else 6450):
            xp,yp=rng.random(2)
            a,b=int(xp*n)%n,int(yp*n)%n
            bind=(broad[b,a]*.55+mid[b,a]*.45)
            if rng.uniform(-.65,.6)>bind+.35: continue
            angle=rng.normal(.51,.36) if dry else rng.uniform(-np.pi,np.pi)
            length=rng.uniform(.015,.055) if dry else rng.uniform(.012,.047)
            width=rng.uniform(.0013,.0030) if dry else rng.uniform(.0020,.0049)
            bend=rng.uniform(-.28,.28)
            radius=int(np.ceil(n*(length+width)))+2
            ix=(np.arange(a-radius,a+radius+1)%n)[None,:]
            iy=(np.arange(b-radius,b+radius+1)%n)[:,None]
            dx=(X[iy,ix]-xp+.5)%1-.5
            dy=(Y[iy,ix]-yp+.5)%1-.5
            u=(dx*np.cos(angle)+dy*np.sin(angle))/length
            v=(-dx*np.sin(angle)+dy*np.cos(angle))/width-bend*u*u*length/width
            spine=1-s(.18,.89,np.abs(v)/np.maximum(.25,1-.65*u))
            segment=s(-.17,.12,u)*(1-s(.81,1.08,u))
            cover=spine*segment
            color=c([.279,.203,.108],[.64,.471,.255],rng.uniform(.10,.98)) if dry else c([.203,.271,.158],[.46,.539,.25],rng.uniform(.05,.99))
            strength=rng.uniform(.63,.97)
            local_color=tint(color,.69+.42*s(.01,.8,u)+.22*spine)
            base[iy,ix]=c(base[iy,ix],local_color,cover*strength)
            height[iy,ix]=np.maximum(height[iy,ix],(.18+.77*spine)*segment*strength)
            crown[iy,ix]=np.maximum(crown[iy,ix],cover)
        return base,height,crown
    for dry,gname,key in [(False,'Dense alien sod','alien_sod'),(True,'Dry wind-combed thatch','dry_thatch')]:
        rgb,h,cover=blades(dry)
        yield build('Ground cover',gname,key,rgb,.94-(.14 if dry else .19)*cover+.05*fine,h,ao=.64+.35*cover)

    # Multiple boundary distances and tile jitter for broad separated crust
    # rafts. Glow follows an authored heat gradient inside the ink-dark crust.
    def cells(k,seed):
        rng=np.random.default_rng(seed)
        field=rng.uniform(-.44,.44,(k,k,2))
        shade=rng.uniform(-1,1,(k,k))
        x=(X+.026*mid+.011*fine)*k;y=(Y+.028*mid+.010*fine)*k
        i,j=np.floor(x).astype(int),np.floor(y).astype(int)
        d=np.full_like(X,8.);d2=d.copy();tag=z.copy()
        for a in (-1,0,1):
            for b in (-1,0,1):
                u,v=i+a,j+b
                delta=field[v%k,u%k]
                ds=np.hypot(u+.5+delta[...,0]-x,v+.5+delta[...,1]-y)
                nearest=ds<d
                d2=np.where(nearest,d,np.minimum(d2,ds))
                d=np.minimum(ds,d)
                tag=np.where(nearest,shade[v%k,u%k],tag)
        return d2-d,d,tag
    def ramp(t):
        # Wide dark-red bank, incandescent core with small gold flecks;
        # no single flat orange emission value or painted orange crust.
        t=np.clip(t,0,1)
        stops=[0,.13,.31,.61,.91,1.]
        palette=[[0,0,0],[.18,.006,.003],[.53,.021,.006],[.92,.100,.014],[1.,.37,.047],[1.,.77,.20]]
        return np.stack([np.interp(t,stops,[v[i] for v in palette]) for i in range(3)],axis=-1)
    gap,distance,tag=cells(8,72)
    gap2,dist2,tag2=cells(5,438)
    channel=1-s(.010,.149,gap+.021*mid+.013*fine)
    raft_edges=1-s(.009,.215,gap2+.056*mid+.020*fine)
    lava_pool=s(-.15,.29,.67*broad+.34*mid+.12*fine-.16*dist2)
    raft=np.maximum(raft_edges*.36,lava_pool*(1-.53*s(.11,.39,gap2)))
    stream=np.sin(2*np.pi*(Y*7+X*2+1.07*broad+.16*mid))
    folds=s(-.16,.77,stream+.23*mid)
    for name,key,field,crust,column in [
        ('Fissured ember crust','lava_ember_crust',channel,s(.018,.21,gap),tag),
        ('Rafted basalt over lava','lava_basalt_rafts',raft,s(.027,.283,gap2),tag2),
        ('Ropey molten flow','lava_ropey_flow',folds,.36+.47*(1-folds),mid)
    ]:
        depth=field*(.80+.16*mid+.13*field)+.08*fine*field
        temp=np.power(s(.03,.88,depth),1.66)
        glow=ramp(temp)*(s(.014,.27,field)*(.84+.16*fine))[...,None]
        dark=c([.07,.052,.046],[.185,.159,.149],s(-.34,.53,.41*column+.55*tone))
        base=c(dark,[.32,.080,.026],s(.11,.83,field)*.56)
        curl=(np.sin(2*np.pi*(13*Y+4*X+1.08*broad+.32*mid))+.38*fine)*.13 if key=='lava_ropey_flow' else .13*fine
        h=1.20*crust-.68*field+.43*mid+.25*pore+curl
        yield build('Volcanic',name,key,base,.72-.41*temp+.10*pore,h,ao=.99-.35*s(.08,.77,field),g=glow)
