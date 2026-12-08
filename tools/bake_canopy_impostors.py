#!/usr/bin/env python3
"""Rasterize the actual authored near canopy meshes into the far-view atlas.

Usage: godot --headless --path . -s res://tools/export_canopy_triangles.gd -- --output=/tmp/trees.bin
       python tools/bake_canopy_impostors.py /tmp/trees.bin art/basin_canopy_impostors.png
Numerical projection matches shaders/basin_canopy_impostor.gdshader. No placement data is changed.
"""
import pathlib
import struct
import sys
import numpy as np
from PIL import Image

N, ANGLES, SCALE = 80, 12, 2
ELEVATIONS = (-25, 0, 25)
X0, X1, Y0, Y1 = -.86, .86, -.5, 1.35


def bases(angle, elevation):
    a, e = angle * np.pi * 2 / ANGLES, np.radians(elevation)
    toward = np.array([np.sin(a)*np.cos(e), np.sin(e), np.cos(a)*np.cos(e)])
    right = np.array([np.cos(a), 0, -np.sin(a)])
    return np.transpose((right, np.cross(toward, right), toward))


def project(model, angle, elev):
    n = N * SCALE
    basis = bases(angle, elev)
    pts = model[:, :, :3] @ basis
    pix = pts[:, :, :2] * (n/(X1-X0), -n/(Y1-Y0)) + (-X0*n/(X1-X0), Y1*n/(Y1-Y0))
    assert pix.min() > 1 and pix.max() < n-1, (pix.min(), pix.max())
    depth = np.full((n,n), -np.inf)
    color = np.zeros((n,n,4))
    for p, xyz, tri in zip(pix, pts, model):
        left, top = np.maximum(0,np.floor(p.min(axis=0)).astype(int))
        right, bottom = np.minimum(n-1,np.ceil(p.max(axis=0)).astype(int))
        xx, yy = np.meshgrid(np.arange(left,right+1)+.5,np.arange(top,bottom+1)+.5)
        a, b, c = p
        d = (b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(d)<1e-8: continue
        wa = ((b[1]-c[1])*(xx-c[0])+(c[0]-b[0])*(yy-c[1]))/d
        wb = ((c[1]-a[1])*(xx-c[0])+(a[0]-c[0])*(yy-c[1]))/d
        weights = np.dstack((wa, wb, 1-wa-wb))
        z = (weights * xyz[:,2]).sum(axis=2)
        piece = depth[top:bottom+1,left:right+1]
        mask = (weights.min(axis=2)>=0) & (z>piece)
        if not mask.any(): continue
        piece[mask] = z[mask]
        # Side/rim separation helps distinguish suspended lobes and open cages.
        # Keep the light broad and view-relative: game time and fog still light the card.
        ns = weights[mask] @ tri[:,6:9]
        facing = np.abs(ns @ basis[:,2])
        uplift = np.abs(ns[:,1])
        ambient = .86 + .10*facing + .08*uplift
        linear = np.clip((weights[mask] @ tri[:,3:6])*ambient[:,None],0,1)
        srgb = np.where(linear<.0031308,12.92*linear,1.055*np.power(linear,1/2.4)-.055)
        section = color[top:bottom+1,left:right+1]
        section[mask,:3] = srgb
        section[mask,3] = 1
    return Image.fromarray(np.uint8(np.rint(color*255))).resize((N,N),Image.Resampling.BOX)


def main():
    source, output = map(pathlib.Path,sys.argv[1:3])
    data = source.read_bytes()
    atlas=Image.new("RGBA",(N*ANGLES,N*len(ELEVATIONS)*6))
    pos=0
    for species in range(6):
        size, = struct.unpack_from("<I",data,pos)
        pos += 4
        model=np.frombuffer(data,"<f4",size*9,pos).reshape(-1,3,9)
        pos += size*36
        for row,elev in enumerate(ELEVATIONS):
            for angle in range(ANGLES):
                atlas.paste(project(model,angle,elev),(angle*N,(species*len(ELEVATIONS)+row)*N))
    assert pos==len(data)
    atlas.save(output,optimize=True)


if __name__=="__main__":
    main()
