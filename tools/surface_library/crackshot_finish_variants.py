"""Distinct original construction/terrain finishes and sparse close-up relief."""
import numpy as np
import bake_meridian_metals as kit

def additions():
    X,Y = kit.X,kit.Y
    p,s,c = kit.periodic,kit.smooth,kit.lerp_color
    z=np.zeros_like(X)
    fine=p(190,203,512)
    fleck=p(101,94,721)
    grain=p(11,169,793)
    broad=p(5,7,713)
    mid=p(23,29,136)
    blend=.55*broad+.28*mid+.17*fleck
    pore=s(.37,.81,.65*fine+.4*fleck)
    speck=s(.33,.63,.8*fleck+.3*broad)
    def wave(nx,ny,w=0.): return np.sin(2*np.pi*(nx*X+ny*Y+w))
    def tint(a,val): return np.asarray(a)*val[...,None]
    def sample(g,label,key,base,r,h,ao=1.,met=0.,**extra):
        return g,(label,key,np.clip(base,0,1),np.clip(r+z,0,1),np.clip(met+z,0,1),np.clip(ao+z,0,1),h+z,{'variant_set':'detail',**extra})
    def grid(cols,rows,stagger=.0):
        row=np.floor((Y+.041)*rows)
        u=((X+.017)*cols+stagger*(row%2))%1
        v=((Y+.041)*rows)%1
        return np.minimum(np.minimum(u,1-u),np.minimum(v,1-v)),u,v
    def point_spots(fx,fy):
        ux=(X*fx)%1-.5; vy=(Y*fy)%1-.5
        return 1-s(.055,.095,np.hypot(ux,vy)+.02*mid)
    # Metals: machining, overlaps and weathering are authored masks, not color swaps.
    score=s(.42,.83,.65*grain+.38*fine)
    mill=wave(0,183,.3*broad+.18*mid)
    yield sample('Metals','Precision-milled steel','milled_steel',tint([.58,.61,.64],.96+.042*mill+.026*broad),.258+.047*mill+.041*score,.09*mill-.16*score-.12*pore,1-.22*pore,.97)
    y=((Y+.15)*4)%1
    narrow=np.minimum(y,1-y)
    heat=1-s(.03,.23,narrow)
    bead=1-s(.022,.058,narrow+.018*wave(24,0)+.007*mid)
    weld=c(tint([.53,.58,.61],.91+.052*grain),c([.30,.33,.44],[.65,.48,.26],s(.18,.89,heat)),heat*.75)
    yield sample('Metals','Heat-tinted weld steel','weld_tint_steel',c(weld,[.57,.558,.495],bead*.72),.30+.29*bead+.09*heat+.04*fleck,.62*bead+.12*bead*wave(33,0)+.13*grain,1-.15*bead,.94-.23*bead)
    q,u,v=grid(3,4,.5)
    enamel=s(.021,.12,q+.048*grain+.036*mid)
    scuff=s(.28,.64,.72*broad+.42*grain)
    bolts=point_spots(3,4)
    yield sample('Metals','Chipped enamel panels','chipped_enamel',c(c([.26,.27,.28],tint([.56,.343,.141],.98+.23*blend),enamel),[.40,.44,.43],bolts*.9),.34+.27*(1-enamel)+.13*scuff,.58*enamel+.13*grain+.41*bolts,.64+.36*enamel,.04+.83*(1-enamel))
    pat=s(-.06,.38,blend)
    oxide=s(-.24,.08,blend)*(1-pat)
    copper=c(c([.58,.29,.15],[.26,.16,.105],oxide),[.225,.43,.35],pat)
    yield sample('Metals','Verdigris copper','verdigris_copper',copper,.27+.4*pat+.14*oxide+.08*fine,.17*grain+.67*pat+.22*speck,1-.19*pat,.97*(1-pat)+.055*pat)
    carbon=wave(91,0)*wave(0,93)
    weave=s(-.78,.80,carbon+.18*fine)
    yield sample('Metals','Woven carbon laminate','carbon_laminate',tint([.20,.222,.247],.84+.32*weave+.12*blend),.24+.19*(1-weave)+.048*broad,.31*weave+.08*grain,.81+.19*weave)
    # Wood: knots have an actual flow field; char and saturation alter physical response.
    warp=.038*wave(2,0)+.026*broad
    fibers=wave(0,88,88*warp+.49*grain)
    wood=tint([.58,.354,.168],.96+.20*fibers+.22*grain+.21*blend)
    q,u,v=grid(2,6,.5)
    plank=s(.015,.067,q+.026*mid)
    yield sample('Wood','Knotty split timber','knotty_timber',c([.20,.14,.08],wood,plank),.60+.29*(1-plank)+.08*blend,.51*plank+.37*fibers-.27*pore,.63+.37*plank)
    char=s(-.26,.25,blend)
    delam=s(.18,.6,.6*grain+.3*mid+.21*fibers)
    yield sample('Wood','Charred grain','charred_wood',c([.11,.114,.108],wood,delam*.56*(1-char)),.68+.27*char+.04*fine,.26*fibers+.39*delam+.17*char*fleck,1-.18*char-.20*delam)
    saturation=s(-.24,.18,blend)
    yield sample('Wood','Rain-darkened planks','wet_wood',c(wood*.56,wood*.85,saturation)*(.70+.30*plank)[...,None],.19+.48*saturation+.21*(1-plank),.4*plank+.31*fibers*saturation+.08*grain,.63+.37*plank)
    endgrain=wave(0,1,3.6*(np.cos(2*np.pi*X)+np.cos(2*np.pi*Y))+.36*broad)
    yield sample('Wood','End-grain blocks','end_grain',c([.23,.14,.07],tint([.65,.43,.235],.93+.13*endgrain+.13*fine+.16*blend),plank),.47+.22*(1-plank)+.08*blend,.32*endgrain+.58*plank-.19*pore,.65+.35*plank)
    # Ground and terrain: unlike a blanket noise layer, inclusions and transitions move normals and roughness together.
    crust=s(.015,.42,.64*broad+.31*mid+.20*fleck)
    fiss=1-s(.034,.115,np.abs(wave(2,3,1.8*broad+.31*mid)))
    yield sample('Ground','Mineral salt pan','salt_pan',c([.31,.26,.21],[.76,.72,.62],crust*(1-.67*fiss)),.76+.18*crust,.69*crust-.72*fiss+.16*fine,1-.34*fiss)
    dark=s(-.11,.17,blend)
    rip=wave(1,20,2.1*broad+.61*mid)
    yield sample('Ground','Wet tidal sand','wet_tidal_sand',c(tint([.35,.286,.226],.94+.22*dark),[.64,.46,.32],speck*.26),.21+.31*dark+.06*fleck,.23*rip+.34*dark+.16*speck,1-.15*speck)
    clast=s(.49,.73,.72*fleck+.38*fine+.28*mid)
    yield sample('Ground','Sharp shale gravel','shale_gravel',c(tint([.28,.289,.312],.94+.26*blend),[.58,.61,.60],clast*.82),.79-.12*clast+.095*mid,1.48*clast+.3*mid+.3*fleck,1-.27*clast)
    bleed=s(-.25,.10,blend)
    tar=s(.27,.64,.68*mid+.26*fleck)
    yield sample('Ground','Tar seep over shale','tar_shale',c([.135,.13,.15],[.36,.294,.251],bleed*(1-tar)),.21+.54*bleed*(1-tar)+.06*fine,.38*bleed+.8*clast*bleed+.33*tar,1-.23*clast)
    clay=c([.24,.16,.125],[.56,.387,.257],bleed)
    drift=.034*wave(0,1)+.024*p(3,7,784)
    aligned=(X+drift)%1
    rut=1-s(.014,.036,np.minimum(np.abs(aligned-.335),np.abs(aligned-.655))+.005*mid)
    yield sample('Ground','Rutted service mud','rutted_mud',c(clay,[.18,.16,.142],rut*.73),.61-.4*rut+.12*blend,.49*blend-.85*rut+.24*fleck*(1-rut),1-.34*rut)
    slag=s(-.16,.29,blend+.1*wave(0,12,1.1*broad))
    yield sample('Terrain','Pitted volcanic scoria','volcanic_scoria',c(tint([.27,.205,.20],.86+.39*slag),[.11,.11,.12],pore*.75),.82+.08*slag+.08*fine,.59*slag-.98*pore+.62*speck,1-.48*pore)
    vein=1-s(.034,.104,np.abs(wave(4,2,1.3*broad+.28*mid)))
    basalt=tint([.244,.24,.277],.81+.37*blend+.11*fleck)
    yield sample('Terrain','Quartz-veined dark stone','veined_stone',c(basalt,[.65,.63,.611],vein*.86),.77-.34*vein+.08*mid,.53*blend+.58*vein+.37*fleck,1-.19*speck)
    frosting=s(.015,.32,.67*broad+.32*mid+.17*fleck)
    snow=c([.26,.38,.48],[.75,.85,.90],frosting)
    yield sample('Terrain','Glacial ice and frost','glacial_frost',c(snow,[.66,.74,.78],fiss*.56),.15+.66*frosting+.07*fine,.35*frosting-.35*fiss+.15*fleck,1-.13*fiss)
    slope=wave(1,12,2.4*broad+.19*mid)
    yield sample('Terrain','Sheared sandstone','sheared_sandstone',tint([.64,.379,.225],.89+.22*slope+.19*blend+.13*fine),.72+.14*mid,.81*slope+.42*blend+.27*fleck,1-.20*speck)
    # Architecture: each surface uses a different relief hierarchy with repeatable macro seams.
    joints,_,_=grid(4,8,.5)
    relief=s(.027,.102,joints+.036*fleck+.027*mid)
    brick=tint([.38,.426,.37],.84+.32*blend+.11*fleck)
    yield sample('Architecture','Eroded cinder block','cinder_block',c([.22,.23,.20],brick,relief),.65+.23*(1-relief)+.08*mid,1.16*relief-.45*pore+.51*mid,.55+.45*relief)
    slab,_,_=grid(3,4)
    plate=s(.015,.11,slab+.027*mid)
    seep=s(.14,.54,.56*p(58,14,543)+.40*blend)
    yield sample('Architecture','Streaked cast slabs','streaked_slabs',c([.21,.22,.19],tint([.55,.51,.435],.96+.28*blend-.36*seep-.16*pore),plate),.66+.17*seep+.21*(1-plate),.98*plate+.20*blend-.23*pore,.59+.41*plate)
    road=s(-.22,.27,blend)
    chip=s(.25,.69,.65*fleck+.38*fine)
    yield sample('Architecture','Exposed road aggregate','road_aggregate',c(tint([.252,.242,.223],.82+.33*road),[.49,.42,.335],chip*.88),.73+.12*road+.08*chip,.82*chip-.34*fiss+.21*mid,1-.30*fiss)
    tile,_,_=grid(6,6)
    gloss=s(.015,.080,tile+.008*fleck)
    terrazzo=c(tint([.62,.582,.49],.97+.19*blend),[.27,.42,.43],clast)
    terrazzo=c(terrazzo,[.35,.237,.19],speck*(1-clast))
    yield sample('Architecture','Polished terrazzo','terrazzo',c([.27,.23,.205],terrazzo,gloss),.25+.47*(1-gloss)+.075*fine,.43*gloss+.08*clast-.06*pore,.67+.33*gloss)
    rib=1-s(.17,.62,np.abs(wave(83,0)))
    wear=s(-.03,.34,blend)
    yield sample('Architecture','Worn ribbed rubber','ribbed_rubber',tint([.242,.244,.239],.86+.28*rib-.18*wear+.09*fleck),.69+.18*(1-wear)-.10*rib,.73*rib*(1-.28*wear)+.15*fine,.72+.28*rib)
    etched=.62+.28*wave(0,50,.17*broad)+.10*fine
    yield sample('Glass','Fluted privacy glass','fluted_glass',tint([.67,.787,.78],.83+.17*etched),.26+.21*etched+.04*broad,.64*etched+.12*fine,1.,0.,opacity=.34,dirty=False)

def close_detail(group,data):
    """Scale-only microstructure; restrained albedo, stronger contact cues."""
    label,key,base,r,metal,ao,h,options=data
    if group=='Glass' or key=='chrome': return data
    p,s=kit.periodic,kit.smooth
    n=kit.SIZE
    small=p(n//5,n//5,772)
    micro=p(n//2-7,n//2-11,332)
    sparse=s(.38,.94,.83*small+.47*micro)
    if group in ('Metals','Wood'):
        direction=p(n//22,n//3,218)
    else:
        direction=p(n//7,n//8,218)
    strength={'Metals':.38,'Wood':.42,'Ground':.70,'Terrain':.68,'Architecture':.53}[group]
    existing=np.clip(r,.26,.90)
    h=h+strength*(.24*micro+.22*direction-.38*sparse)*existing
    r=np.clip(r+strength*(.035*direction+.12*sparse),0,1)
    ao=np.clip(ao-strength*.18*sparse,0,1)
    return label,key,base,r,metal,ao,h,options
