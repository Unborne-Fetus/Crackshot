"""Author repeatable Basin surface scans without source photographs.

R = diffuse relief/value, G = signed fossil relief for grazing light,
B = weak mineral inclusion mask. All channels are periodic. Run with
Python 3, numpy and Pillow. The game only needs the two baked PNGs.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from PIL.PngImagePlugin import PngInfo

SIZE = 512
u = np.arange(SIZE, dtype=np.float64) / SIZE
x, y = np.meshgrid(u, u)


def noise(u, v, nx, ny, seed):
    """Periodic bicubic-like lattice interpolation; axes can have different scale."""
    rng = np.random.default_rng(seed)
    table = rng.uniform(-1.0, 1.0, (ny, nx))
    xx, yy = u * nx, v * ny
    i, j = np.floor(xx).astype(np.int32), np.floor(yy).astype(np.int32)
    a, b = xx - i, yy - j
    a = a * a * a * (10 - 15 * a + 6 * a * a)
    b = b * b * b * (10 - 15 * b + 6 * b * b)
    return (
        (1 - a) * (1 - b) * table[j % ny, i % nx]
        + a * (1 - b) * table[j % ny, (i + 1) % nx]
        + (1 - a) * b * table[(j + 1) % ny, i % nx]
        + a * b * table[(j + 1) % ny, (i + 1) % nx]
    )


def soften(lo, hi, field):
    t = np.clip((field - lo) / (hi - lo), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def draw_inclusions(uv, vv, count, seed, limits):
    """Irregular elliptical inclusions with erosion and soft raised shoulders."""
    rng = np.random.default_rng(seed)
    mass = np.zeros_like(x)
    carve = np.zeros_like(x)
    chips = np.zeros_like(x)
    for _ in range(count):
        ox, oy = rng.uniform(0.0, 1.0, 2)
        a = rng.uniform(*limits)
        b = a * rng.uniform(0.35, 0.78)
        if b < 0.002:  # never drop a discrete one-texel stipple in the scan
            continue
        c, s = np.cos(p := rng.uniform(0.0, np.pi)), np.sin(p)
        # Sparse marks are slow in full-size numpy grids. Use a periodic local box
        # of five half-widths including any displacement in the supplied field.
        i, j = int(ox * SIZE), int(oy * SIZE)
        span = int(np.ceil(SIZE * min(0.50, a * 1.9 + .033)))
        ix, iy = np.meshgrid(
            np.arange(i - span, i + span + 1) % SIZE,
            np.arange(j - span, j + span + 1) % SIZE,
        )
        X = (uv[iy, ix] - ox + 0.5) % 1.0 - 0.5
        Y = (vv[iy, ix] - oy + 0.5) % 1.0 - 0.5
        px, py = (X * c + Y * s) / a, (Y * c - X * s) / b
        r = np.hypot(px, py)
        theta = np.arctan2(py, px)
        r += 0.09 * np.cos(theta * 3 + rng.uniform(0, 7)) + 0.055 * np.sin(theta * 5)
        strength = rng.uniform(.33, 1.0)
        core = 1.0 - soften(.35, .94, r)
        rim = soften(.42, .81, r) * (1 - soften(.87, 1.26, r))
        mass[iy, ix] += core * strength
        carve[iy, ix] += rim * strength
        if rng.uniform() > 0.44:
            chips[iy, ix] += core * strength
    return tuple(np.clip(t, 0.0, 1.0) for t in (mass, carve, chips))


def pressure_beds(u, v, table_shape, seed):
    """Faint and irregular mineral seams from elliptical pillow fractures."""
    nx, ny = table_shape
    rng = np.random.default_rng(seed)
    sx = rng.uniform(0.07, .93, (ny, nx))
    sy = rng.uniform(0.07, .93, (ny, nx))
    sh = rng.uniform(-.20,.20,(ny,nx))
    scale_x = rng.uniform(.89, 1.14,(ny,nx))
    scale_y = rng.uniform(.92, 1.10,(ny,nx))
    px, py = u*nx, v*ny
    ix, iy = np.floor(px).astype(np.int32), np.floor(py).astype(np.int32)
    best, second = np.full_like(x, 16.0), np.full_like(x, 16.0)
    color = np.zeros_like(x)
    for ry in [-1,0,1]:
        for rx in [-1,0,1]:
            j = (iy + ry) % ny
            i = (ix + rx) % nx
            dx = (px-ix-rx-sx[j,i])*scale_x[j,i]
            dy = (py-iy-ry-sy[j,i])*scale_y[j,i]
            radius_sq = dx*dx+dy*dy
            hit = radius_sq < best
            second = np.where(hit,best,np.minimum(second,radius_sq))
            best = np.where(hit,radius_sq,best)
            color = np.where(hit,sh[j,i],color)
    taper = np.sqrt(second)-np.sqrt(best)
    seam = 1.0-soften(.015,.17,taper)
    bed = color * soften(.038,.29,taper)
    return seam, bed


def basalt():
    wx = x + noise(x, y, 5, 5, 723) * 0.019
    wy = y + noise(x, y, 5, 5, 263) * 0.023
    # Low frequencies sculpt clusters of eroded tuff. Medium motion is broken
    # and slightly slanted, but never a regular stacked/parallel stratum.
    swell = noise(wx, wy, 5, 4, 18)
    tuff = noise(wx, wy + swell * .037, 14, 11, 802)
    pepper = noise(x, y, 71, 68, 62)
    weather = noise(x, y, 8, 9, 81)
    erosion = soften(-.25, .50, .52 * tuff + .48 * swell)
    seam, bed = pressure_beds(wx + .030*weather, wy - .036*tuff, (7,7), 6217)
    # Keep the rock from reading as tiles: let the majority of contacts erode
    # away while the rest trace a few small asymmetric pressure lips.
    seam *= soften(-.16,.80,.67*weather+.53*tuff)
    vesicles, rims, _ = draw_inclusions(wx, wy, 405, 32, (0.0035, .019))
    flecks, _, silica = draw_inclusions(wx, wy, 214, 321, (0.0038, .013))
    shadow = np.clip(vesicles * .71 - rims * .29, 0, 1)
    elevation = .50 + .085*swell + .070*tuff + .096*flecks + .019*pepper - shadow*.27 - seam*.142 + bed*.33
    albedo = .51 + .067*swell + .067*erosion + .110*silica + .025*pepper - .217*shadow - seam*.184 + bed*.46
    silica_stain = .48 + weather*.16 + flecks*.16 - vesicles*.13 + seam*.22
    return albedo, elevation, silica_stain


def ash():
    wx = x + noise(x, y, 6, 6, 653) * .022
    wy = y + noise(x, y, 5, 5, 657) * .025
    swell = noise(wx, wy, 6, 7, 6534)
    fine = noise(wx, wy, 109, 93, 82)
    grains = noise(x, y, 58, 63, 44)
    # In the dust, basin-scale wind scours alternate with mixed pebble
    # deposits on the scale of a boot. No edge of this field is a brush direction.
    rolls = noise(wx, wy, 15, 14, 330)
    # Some local soft scours and rare basalt fragments, leaving stretches of
    # calm powder between them. Avoid unbroken periodic dune lines.
    powder = soften(-0.37, .77, rolls + .53 * swell)
    chips, rims, crystals = draw_inclusions(wx, wy, 151, 531, (.003, .021))
    shadow = rims * .13
    albedo = .52 + .019*swell + .028*powder + .034*grains + .024*fine - .180*chips + .116*crystals - .046*shadow
    elevation = .49 + .04*powder + .028*swell + .023*fine + .041*grains + .15*chips - .10*shadow
    mineral = .5 + .11 * swell - .10 * chips + .24 * crystals
    return albedo, elevation, mineral


def main():
    out = Path(__file__).resolve().parent.parent / "art"
    comments = PngInfo()
    comments.add_text("Description", "Periodic Ashfall Basin material: R=value, G=relief, B=mineral; generated for Crackshot.")
    for name, author in (("basalt", basalt), ("grit", ash)):
        data = np.uint8(np.round(np.clip(np.stack(author(), axis=-1), 0.0, 1.0) * 255))
        Image.fromarray(data).save(out / f"ashfall_{name}.png", optimize=True, pnginfo=comments)


if __name__ == "__main__":
    main()
