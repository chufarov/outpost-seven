# Original tileable PBR study for snow and compacted route; no external photographs.
import numpy as np
from pathlib import Path
from PIL import Image
P=Path(__file__).resolve().parents[1]/'art_source/textures';P.mkdir(exist_ok=True)
rng=np.random.default_rng(2027);N=512;fy,fx=np.meshgrid(np.fft.fftfreq(N),np.fft.fftfreq(N),indexing='ij')
def smooth(sx,sy):
 a=rng.normal(size=(N,N));q=np.exp(-2*np.pi*np.pi*(sx*sx*fx*fx+sy*sy*fy*fy));z=np.fft.ifft2(np.fft.fft2(a)*q).real;return (z-z.mean())/max(1e-8,z.std())
fine=smooth(.8,.8);medium=smooth(3,3);macro=smooth(18,18);grain=smooth(.4,.4)
for name,base,field in [('snow',(213,225,236),.45*fine+.7*medium+.65*macro+.08*grain),('packed',(184,200,215),.35*fine+.62*smooth(1.6,13)+.6*macro)]:
 detail=np.clip(field,-3,3);rgb=np.stack([np.clip(base[i]+detail*5.2,0,255) for i in range(3)],axis=-1).astype('uint8');Image.fromarray(rgb).save(P/(name+'_albedo.png'))
 dx=(np.roll(detail,-1,1)-np.roll(detail,1,1))*.13;dy=(np.roll(detail,-1,0)-np.roll(detail,1,0))*.13;n=np.stack([-dx,-dy,np.ones_like(dx)],axis=-1);n/=np.linalg.norm(n,axis=-1,keepdims=True);Image.fromarray(np.int16(np.clip((n*.5+.5)*255,0,255)).astype('uint8')).save(P/(name+'_normal.png'))
