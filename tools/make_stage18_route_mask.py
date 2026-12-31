"""Generate a world-coordinate signed(absolute) distance mask from the canonical route.
R8 samples at 0.5 m, distances in [0,16] metres; outside the raster is fresh snow.
The route JSON and physics are never changed by this process.
"""
import json
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
P = np.array(json.loads((ROOT / "game/data/valley_route.json").read_text())["points"])[:, [0, 2]]
ORIGIN = np.array([-160., -24.])
STEP = .5
W, H = 800, 1760
MAX_DIST = 16.
field = np.full((H, W), MAX_DIST**2, dtype=np.float32)
for a, b in zip(P[:-1], P[1:]):
    i0, j0 = np.maximum(0, np.floor((np.minimum(a, b) - MAX_DIST - ORIGIN) / STEP).astype(int))
    i1, j1 = np.minimum([W, H], np.ceil((np.maximum(a, b) + MAX_DIST - ORIGIN) / STEP).astype(int) + 1)
    if i0 >= i1 or j0 >= j1:
        continue
    x = ORIGIN[0] + (np.arange(i0, i1) + .5) * STEP
    z = ORIGIN[1] + (np.arange(j0, j1) + .5) * STEP
    xx, zz = np.meshgrid(x, z)
    d = b - a
    t = np.clip(((xx-a[0])*d[0] + (zz-a[1])*d[1]) / max(np.dot(d,d), 1e-8), 0, 1)
    ds = (xx-a[0]-t*d[0])**2 + (zz-a[1]-t*d[1])**2
    field[j0:j1,i0:i1] = np.minimum(field[j0:j1,i0:i1], ds)
mask = np.round(np.sqrt(field) / MAX_DIST * 255).astype(np.uint8)
assert mask[0].min() == 255 and mask[-1].min() == 255 and mask[:,0].min() == 255 and mask[:,-1].min() == 255
assert mask.min() < 5
Image.fromarray(mask).save(ROOT / "game/graphics/textures/stage18_route_distance.png", optimize=True)
print("route mask", mask.shape, "range", mask.min(), mask.max())
