#!/usr/bin/env python3
"""Bake original Basin sky optical detail, no source photographs, no runtime noise.

Linear RGB atlas: left = rocky albedo and XY height slopes; right = gas cloud
lightness, warm pigment and high haze. Both hemispheric textures have gutters.
"""
from pathlib import Path
import numpy as np
from PIL import Image

N = 512
RNG = np.random.default_rng(548292)
P = np.linspace(-1.067, 1.067, N, dtype=np.float32)
X, Y = np.meshgrid(P, P)
Z = np.sqrt(np.maximum(1 - X * X - Y * Y, 0))

def grain(size):
    a = RNG.random((size, size), dtype=np.float32)
    return np.asarray(Image.fromarray(a).resize((N, N), Image.Resampling.BICUBIC)) - .5

def bell(x, lo, hi):
    f = np.clip((x-lo)/(hi-lo), 0, 1)
    return f*f*(3-2*f)

small, fines, powder = grain(45), grain(102), grain(178)
shelves = .60*grain(8) + .26*grain(19) + .14*small
rock = .49 + shelves*.71 + small*.13 + fines*.095 + powder*.072
height = .009*shelves + small*.0016 + fines*.0004
centres = [(-.33,.25,.244),(.37,.39,.168),(.46,-.34,.219),(-.55,-.43,.145),
           (-.04,-.31,.113),(-.62,.09,.107),(.02,.59,.091),(-.69,.45,.062)]
for _ in range(118):
    x, y = RNG.uniform(-.92, .92, 2)
    if x*x+y*y < .94:
        centres.append((x,y,RNG.uniform(.026,.063)))
for k, (x,y,radius) in enumerate(centres):
    z = np.sqrt(1-x*x-y*y)
    dx,dy = X-x,Y-y
    distance = np.sqrt(dx*dx + dy*dy + (Z-z)**2)/radius
    theta = np.arctan2(dy,dx)
    uneven = 1+.048*np.sin(theta*7+k)+.027*np.cos(theta*11+.78*k)
    radial = distance*uneven + small*.075
    bowl = 1-bell(radial,.12,.95)
    inner_mar = .55 + small*.36
    rim = np.exp(-((radial-.92)/.112)**2)
    rim_light = np.exp(-((radial-1.03)/.14)**2)
    ejecta = np.maximum(np.sin(theta*(8+k%12)+.61*k),0)**9
    ejecta *= (1-bell(radial,1.20,2.10))*bell(radial,.87,1.05)
    height += radius*(-.105*bowl+.045*rim)
    rock += -.104*bowl*inner_mar + .070*rim_light + .062*ejecta
sy, sx = np.gradient(height, float(P[1]-P[0]))
rocky = np.stack([rock, np.clip(sx*.60+.5,0,1), np.clip(sy*.60+.5,0,1)], axis=-1)

sway = .081*grain(8) + .034*grain(16) + .012*small
shear = (Y+sway)*35.5 + .25*np.sin(X*11.7 + 3*Y)
storm = np.zeros_like(X)
for x, y, w, h, turn in [(-.21,-.11,.24,.085,.1),(.51,.23,.19,.063,-.2),
                           (-.51,.48,.16,.061,-.31),(.23,-.49,.15,.055,.3)]:
    dx,dy = X-x,Y-y
    u,v=(dx+dy*turn)/w,(dy-dx*turn)/h
    r=np.sqrt(u*u+v*v)
    wake=np.exp(-.64*r*r)
    eye=np.sin(r*14+np.arctan2(v,u)*2.+small*4.)
    shear += wake*(.9*eye+u*.31)
    storm += wake*(.62+.20*eye)
core = np.sin(shear) + .38*np.sin(shear*2.75+.49*np.sin(X*8))
fibres = np.sin(shear*8.2+X*10.6+fines*2.4)
haze = .32 + .32*storm + .23*grain(24) + .12*powder
gas = np.stack([.47 + .13*core + .047*fibres + .15*small,
                .40 + .155*core + .32*storm + .16*grain(14), haze],axis=-1)
image = np.concatenate([rocky,gas],axis=1)
path = Path(__file__).resolve().parents[1]/"art"/"basin_planet_detail.png"
Image.fromarray(np.round(np.clip(image,0,1)*255).astype(np.uint8)).save(path,optimize=True)
