"""Bake six deterministic, periodic bark reliefs (normal XY and split-cork pigment)."""
from pathlib import Path

import numpy as np
from PIL import Image

SIZE, GUTTER, CELL = 208, 24, 256
Y, X = np.mgrid[0:SIZE, 0:SIZE] / SIZE


def noise(rng, x, y, nx, ny):
    """Wrap a random lattice without copying or mirroring its boundary."""
    grid = rng.uniform(-1, 1, (ny, nx))
    xx, yy = x * nx, y * ny
    i, j = np.floor(xx).astype(int), np.floor(yy).astype(int)
    u, v = xx - i, yy - j
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    a = grid[j % ny, i % nx] * (1 - u) + grid[j % ny, (i + 1) % nx] * u
    b = grid[(j + 1) % ny, i % nx] * (1 - u) + grid[(j + 1) % ny, (i + 1) % nx] * u
    return a * (1 - v) + b * v


def relief(kind):
    rng = np.random.default_rng(41121 + 117 * kind)
    # Independent displacement in two axes keeps visible splits jagged and
    # discontinuous. Every grain profile remains periodic through its gutter.
    x = X + .041 * noise(rng, X, Y, 7, 5) + .012 * noise(rng, X, Y, 17, 15)
    y = Y + .052 * noise(rng, X, Y, 6, 7)
    widths = (15, 18, 21, 10, 14, 16)
    lengths = (6, 10, 5, 4, 8, 7)
    nx, ny = widths[kind], lengths[kind]
    # Two ranks of wandering fibers form splits, not isolated periodic dimples.
    ridge = noise(rng, x, y, nx, ny)
    plates = noise(rng, x, y, max(6, nx // 2), ny + 4)
    bracts = noise(rng, x, y, nx * 2, ny * 3)
    cap = np.clip((ridge * .81 + plates * .19 + .40) / .80, 0, 1)
    # Tapered splits lose contrast where peeling scales cover them.
    seams = np.clip((.25 - np.abs(ridge + .21 * plates)) * 5.5, 0, 1)
    breaks = np.clip((bracts + .34) * 1.5, 0, 1)
    strand = noise(rng, x, y, nx * 4, ny * 2)
    chip = noise(rng, X, Y, 79, 91)
    height = .43 + .28 * cap + .11 * plates - .16 * seams * breaks + .09 * bracts + .05 * strand + .025 * chip
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * .5
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * .5
    # Relief is not directly the albedo: warm interwoven fibers and exposed
    # edges resolve as material, not as uniformly black pits.
    pigment = .53 + .21 * cap + .12 * plates - .27 * seams * breaks + .09 * bracts + .05 * chip
    rgb = np.stack((.5 - 1.85 * dx, .5 - 1.85 * dy, pigment), axis=2)
    return np.round(np.clip(rgb, 0, 1) * 255).astype(np.uint8)


def atlas():
    result = Image.new("RGB", (3 * CELL, 2 * CELL))
    for kind in range(6):
        padded = np.pad(relief(kind), ((GUTTER, GUTTER), (GUTTER, GUTTER), (0, 0)), mode="wrap")
        result.paste(Image.fromarray(padded), (CELL * (kind % 3), CELL * (kind // 3)))
    return result


if __name__ == "__main__":
    atlas().save(Path(__file__).resolve().parents[1] / "art" / "basin_bark_species.png", optimize=True)
