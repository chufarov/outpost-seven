"""Original tileable PBR companion maps. No reference photo or source texture overwritten."""
from pathlib import Path
import numpy as np
from PIL import Image
P=Path(__file__).resolve().parents[1]
A=P/'game/graphics/textures';A.mkdir(parents=True,exist_ok=True)
S=P/'art_source/textures'
rng=np.random.default_rng(413)
n=512;y,x=np.mgrid[:n,:n];tau=2*np.pi
def normal(h,strength):
 dx=(np.roll(h,-1,1)-np.roll(h,1,1))*strength
 dy=(np.roll(h,-1,0)-np.roll(h,1,0))*strength
 v=np.stack([-dx,-dy,np.ones(h.shape)],axis=-1);v/=np.linalg.norm(v,axis=-1,keepdims=True)
 return ((v*.5+.5)*255).astype('uint8')
def save(nm,a):
 Image.fromarray(a).save(A/nm)
 # Editable, identical source maps.
 Image.fromarray(a).save(S/nm)
for name,base,amp in [('pine',.65,.85),('floor',.53,.65),('darkwood',.76,1.0)]:
 # Periodic wood fibres with grain knots and slight pore disorder.
 phase=tau*(x*13/n+0.13*np.sin(tau*y*2/n)+0.06*np.sin(tau*y*5/n+x*tau/n))
 fibres=np.sin(phase)+.36*np.sin(phase*3)+.18*np.sin(phase*7)
 pores=rng.normal(0,.15,(n,n))
 h=(fibres*.043+pores*.02)*amp
 save('stage04_'+name+'_normal.png',normal(h,5))
 rough=np.clip(base+.055*np.sin(phase)+.035*np.sin(phase*3)+pores*.035,0,1)
 save('stage04_'+name+'_rough.png',(rough*255).astype('uint8'))
# Frozen lake: shallow frost cells and hairline white veins, not blue glass.
pts=rng.uniform(0,n,(36,2));d1=np.full((n,n),1e8);d2=d1.copy()
for px,pz in pts:
 dx=np.minimum(abs(x-px),n-abs(x-px));dy=np.minimum(abs(y-pz),n-abs(y-pz));d=dx*dx+dy*dy
 near=d<d1;d2=np.where(near,d1,np.minimum(d2,d));d1=np.minimum(d1,d)
cracks=np.exp(-((np.sqrt(d2)-np.sqrt(d1))/1.0)**2)
macro=.5*np.sin(tau*x*3/n+tau*y/n)+.3*np.sin(tau*y*4/n)
base=np.array([151,173,183])[None,None,:]+macro[:,:,None]*12+cracks[:,:,None]*37
base+=rng.normal(0,1.8,(n,n))[:,:,None]
save('stage04_ice_albedo.png',np.clip(base,0,255).astype('uint8'))
save('stage04_ice_normal.png',normal(-cracks*.018+macro*.008,3))
save('stage04_ice_rough.png',np.clip((.38+.25*cracks+.13*macro)*255,0,255).astype('uint8'))
# Seamless multi-scale cloud optical-density map, baked once, one filtered sample at runtime.
freq=np.fft.fftfreq(n);fy,fx=np.meshgrid(freq,freq,indexing='ij')
field=np.zeros((n,n))
for sigma,weight in [(22.,.53),(8.,.29),(3.,.13),(1.2,.05)]:
 white=rng.normal(size=(n,n));f=np.fft.ifft2(np.fft.fft2(white)*np.exp(-2*np.pi**2*sigma**2*(fx*fx+fy*fy))).real
 field+=weight*f/max(f.std(),1e-8)
cloud=np.clip(.53+field*.18,0,1)
save('stage04_cloud_density.png',(cloud*255).astype('uint8'))
# Slate strata and weathered rock palette for distant smooth slope blending.
u=tau*(x*5/n+y*3/n+.26*np.sin(tau*x/n*2))
rfield=.48*np.sin(u)+.20*np.sin(2.4*u)+.18*np.sin(tau*y*13/n)+.12*rng.normal(size=(n,n))
rock=np.array([88,93,95])[None,None,:]+rfield[:,:,None]*29
save('stage04_rock_albedo.png',np.clip(rock,0,255).astype('uint8'))
