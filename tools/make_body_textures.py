"""Small tileable original microtextures, no external assets."""
from PIL import Image
import numpy as np
from pathlib import Path
out=Path(__file__).resolve().parents[1]/'art_source/textures';out.mkdir(exist_ok=True)
n=512;rng=np.random.default_rng(42);y,x=np.mgrid[:n,:n]
weave=(np.cos(x*np.pi/2)*np.cos(y*np.pi/2))*0.026 + .019*np.sin(x*np.pi/4+y*np.pi/3) + .018*rng.normal(size=(n,n))
macro=.015*np.sin(2*np.pi*x/n*4)+.01*np.cos(2*np.pi*y/n*7)
for name,c in {'home':(.35,.38,.40),'pants':(.24,.28,.31),'navy':(.145,.195,.28),'orange':(.85,.38,.17),'reflect':(.70,.74,.77),'rubber':(.13,.14,.15),'skin':(.68,.49,.39),'dark':(.14,.15,.16),'lace':(.26,.27,.29)}.items():
 scale=.6 if name=='skin' else .45 if name=='reflect' else 1.
 t=np.clip(np.asarray(c)[None,None,:]*(1+scale*(weave+macro))[:,:,None],0,1)
 Image.fromarray((t*255).astype('uint8'),'RGB').save(out/f'nathan_{name}_albedo.png')
h=weave*.045+macro*.02
dx=np.roll(h,-1,axis=1)-np.roll(h,1,axis=1);dy=np.roll(h,-1,axis=0)-np.roll(h,1,axis=0)
norm=np.stack([-dx*20,-dy*20,np.ones_like(h)],axis=-1);norm/=np.linalg.norm(norm,axis=-1,keepdims=True)
Image.fromarray(((norm*.5+.5)*255).astype('uint8'),'RGB').save(out/'nathan_weave_normal.png')
