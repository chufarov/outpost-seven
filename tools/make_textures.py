from pathlib import Path
from PIL import Image
import numpy as np
p=Path(__file__).resolve().parents[1]/'art_source'/'textures';p.mkdir(exist_ok=True)
rng=np.random.default_rng(77);n=512;y,x=np.indices((n,n)); noise=rng.normal(0,1,(n,n));
# Generated original maps, not photographic scans, seamless axis-aligned material study.
for name,base,grain in [('pine',(189,158,113),1),('darkwood',(32,36,39),.45),('floor',(150,117,80),.9),('cloth',(83,82,79),.3)]:
 phase=x*0.13+1.6*np.sin(y*.025)+.45*np.sin(y*.10)+.9*np.sin(x*.038-y*.013)
 d=grain*(7*np.sin(phase)+4*np.sin(phase*2.7)+3*np.sin(x*.91+y*.009)+noise*3)
 a=np.stack([np.clip(base[i]+d,0,255) for i in range(3)],axis=-1).astype('uint8'); Image.fromarray(a).save(p/(name+'.png'))
