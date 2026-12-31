"""Small original texture remixed only from the project's original rock map.
White lower island leaves woody vertex color intact; mineral grain above.
"""
from pathlib import Path
from PIL import Image,ImageFilter
import numpy as np
root=Path(__file__).resolve().parents[1]
im=Image.open(root/'game/graphics/textures/stage04_rock_albedo.png').convert('L').resize((256,192),Image.Resampling.LANCZOS)
a=np.asarray(im,dtype=np.float32)/255.
rng=np.random.default_rng(30191)
# Grain is shading detail, not a second material or displacement.
a=np.clip(.75 + .65*(a-.40)+rng.normal(0,.045,a.shape),.42,1.)
a=(a*255).astype('uint8')
out=Image.new('L',(256,256),255);out.paste(Image.fromarray(a),(0,0))
out.convert('RGB').save(root/'game/graphics/textures/stage30_stone_grain.png',optimize=True)
