"""Generate six periodic RGB relief swatches for the Basin canopy material."""
from pathlib import Path

import numpy as np
from PIL import Image

SIZE, GUTTER, CELL = 104, 12, 128
y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE * (2 * np.pi)
atlas = Image.new("RGB", (3 * CELL, 2 * CELL))
for kind in range(6):
    # Each surface has its own physical grain direction and fissure shape.
    wrinkle = np.sin(3 * y + x) + .34 * np.sin(6 * y - 3 * x)
    broken = np.sin(11 * x - 3 * y + .45 * np.sin(7 * y)) * np.sin(9 * y + x)
    if kind == 0:  # ragged, raised cork with tapered furrows
        height = .64 - .54 * np.abs(np.sin(10 * x + .58 * wrinkle)) ** .39 + .13 * broken
    elif kind == 1:  # thin alternating iris scales
        height = .44 + .23 * np.sin(9 * y + 1.13 * np.sin(5 * x)) + .13 * np.cos(10 * x + 7 * y) + .05 * broken
    elif kind == 2:  # mineral pipe pores in diagonal chains
        height = .63 - .50 * np.maximum(0, np.cos(9 * x - 4 * y) * np.cos(8 * y + 2 * x)) ** 3 + .09 * np.sin(5 * y)
    elif kind == 3:  # long ribbonwood strands; broad split edges
        height = .55 - .38 * np.abs(np.sin(5 * x + .31 * wrinkle)) ** .47 + .16 * np.sin(16 * x + 2 * y) + .075 * broken
    elif kind == 4:  # wax flows and fault plates
        height = .46 + .22 * np.sin(5 * (x + y) + .7 * np.cos(5 * y - 2 * x)) + .14 * np.sin(13 * y - 3 * x) + .06 * broken
    else:  # pale near-horizontal spindle lamination
        height = .53 + .25 * np.sin(10 * y + .50 * np.sin(4 * x)) + .11 * np.cos(3 * x + 5 * y) + .06 * broken
    height = np.clip(height, .05, .95)
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * .5
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * .5
    pixels = np.round(np.clip(np.stack((.5 - 1.1 * dx, .5 - 1.1 * dy, height), axis=2), 0, 1) * 255).astype(np.uint8)
    padded = np.pad(pixels, ((GUTTER, GUTTER), (GUTTER, GUTTER), (0, 0)), mode="wrap")
    atlas.paste(Image.fromarray(padded), (CELL * (kind % 3), CELL * (kind // 3)))
atlas.save(Path(__file__).resolve().parents[1] / "art" / "basin_bark_species.png", optimize=True)
