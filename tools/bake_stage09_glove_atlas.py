"""Bake the actual fitted scan's material islands to a shared PBR atlas.
Inputs: panel labels from the real scanned mesh, original photographic PBR maps.
This is UV baking, not an AI image or random noise substitute for garment structure.
"""
import json,numpy as np
from pathlib import Path
from PIL import Image,ImageDraw
from scipy import ndimage
P=Path(__file__).resolve().parents[1]
src=P/'art_source/textures/stage06';original=P/'art_source/third_party/stage06';out=P/'art_source/textures/stage09';out.mkdir(parents=True,exist_ok=True)
faces=json.loads((P/'art_source/iterations09/glove_uv_triangles.json').read_text())
N=2048
a=np.full((N,N),255,np.uint8);photo_u=np.zeros((N,N),np.float32);photo_v=np.zeros_like(photo_u);hits=np.zeros((N,N),np.uint8)
# Barycentric transfer from repacked UV to original scan UV. This keeps actual
# photographic weave direction and increases texel usage without upscaling.
for f in faces:
 dst=np.array([(u*N,(1-v)*N) for u,v in f['uv']],np.float32)
 lo=np.maximum((dst.min(0)-.5).astype(int),0);hi=np.minimum(np.ceil(dst.max(0)+.5).astype(int),N-1)
 xx,yy=np.meshgrid(np.arange(lo[0],hi[0]+1,dtype=np.float32)+.5,np.arange(lo[1],hi[1]+1,dtype=np.float32)+.5)
 d=dst[1]-dst[0];e=dst[2]-dst[0];det=d[0]*e[1]-d[1]*e[0]
 if abs(det)<1e-8:continue
 dx=xx-dst[0,0];dy=yy-dst[0,1];b1=(dx*e[1]-dy*e[0])/det;b2=(d[0]*dy-d[1]*dx)/det;b0=1-b1-b2
 valid=(b0>=-.00001)&(b1>=-.00001)&(b2>=-.00001)
 sl=np.s_[lo[1]:hi[1]+1,lo[0]:hi[0]+1]
 uv=np.array(f['photo_uv'],np.float32)
 bu=b0*uv[0,0]+b1*uv[1,0]+b2*uv[2,0];bv=b0*uv[0,1]+b1*uv[1,1]+b2*uv[2,1]
 a[sl][valid]=f['material'];photo_u[sl][valid]=bu[valid];photo_v[sl][valid]=bv[valid];hits[sl][valid]+=1
valid=a!=255
assert valid.sum()>N*N*.25
# Extend UV material values into padding to prevent mip bleed. Then smooth the
# label boundaries to remove staircase edges that were visible on rendered fingers.
_,indices=ndimage.distance_transform_edt(~valid,return_indices=True)
photo_u=photo_u[tuple(indices)];photo_v=photo_v[tuple(indices)]
a=a[tuple(indices)]
weights=np.stack([ndimage.gaussian_filter((a==i).astype(np.float32),sigma=3.0) for i in range(3)],axis=-1)
weights/=np.maximum(weights.sum(axis=-1,keepdims=True),1e-8)
soft=np.argmax(weights,axis=-1)
boundary=(soft!=np.roll(soft,1,axis=0))|(soft!=np.roll(soft,1,axis=1))
distance=ndimage.distance_transform_edt(~boundary).astype(np.float32)
seam=np.exp(-(distance/1.35)**2)
stitch=np.exp(-((distance-3.4)/.85)**2)
# Tile the real photographic maps in physical scale, exactly corresponding to
# the prior PhotoWeaveUV=ScanUV*3.4. No procedural material noise.
ix=(photo_u*3.4)%1.;iy=(1-photo_v*3.4)%1.
def sample(p,gray=False):
 im=Image.open(p).convert('L' if gray else 'RGB')
 raw=np.array(im,dtype=np.float32)/255
 h,w=raw.shape[:2];x=ix*(w-1);y=iy*(h-1)
 xx,yy=x,y
 if gray:return ndimage.map_coordinates(raw,[yy,xx],order=1,mode='wrap')
 return np.stack([ndimage.map_coordinates(raw[:,:,i],[yy,xx],order=1,mode='wrap') for i in range(3)],axis=-1)
def color(v):return sample(src/(v+'_color.jpg'))
def map2(f,name,gray=False):return sample(original/f/name,gray)
materials=[('navy','terlenka'),('palm','fabric_leather_01'),('slate','terlenka')]
col=np.zeros((N,N,3),np.float32);normal=np.zeros_like(col);rough=np.zeros((N,N),np.float32);ao=np.zeros_like(rough)
for i,(name,tex) in enumerate(materials):
 w=weights[:,:,i];wc=w[:,:,None]
 col+=color(name)*wc
 normal+=(map2(tex,'nor_gl.jpg')*2-1)*wc
 rough+=map2(tex,'Rough.jpg',True)*w
 ao+=map2(tex,'AO.jpg',True)*w
# Dark sewn boundary and restrained twin seam ridges: low contrast, not neon.
col*=1-.19*seam[:,:,None]
col+=.018*stitch[:,:,None]
rough=np.clip(.07+.93*rough+.09*seam,0,1)
ao=np.clip(ao*(1-.18*seam),0,1)
height=.045*stitch-.065*seam
gy,gx=np.gradient(height)
normal[:,:,0]-=gx;normal[:,:,1]+=gy
normal/=np.maximum(np.linalg.norm(normal,axis=-1,keepdims=True),.001)
norm=(normal*.5+.5)
orm=np.stack([ao,rough,np.zeros_like(ao)],axis=-1)
def save(a,name):
 im=Image.fromarray(np.uint8(np.clip(a,0,1)*255+.5),'RGB')
 im.save(out/(name+'_master_2k.png'),compress_level=7)
 im.resize((1024,1024),Image.Resampling.LANCZOS).save(out/(name+'_runtime_1k.png'),compress_level=7)
save(col,'glove_base');save(norm,'glove_normal');save(orm,'glove_orm')
Image.fromarray(np.uint8(weights*255+.5),'RGB').save(out/'glove_panel_mask_2k.png',compress_level=7)
report={'master_size':N,'runtime_size':1024,'source_uv_triangles':len(faces),'uv_coverage':float(valid.mean()),'overlap_fraction':float((hits[valid]>1).mean()),'packed_without_rotation':True,'source_photographic_textures':[x[1] for x in materials],'maps':['BaseColor','Normal','ORM (AO,Roughness,Metallic)'],'seam_smoothing_sigma_px_at_2k':3.0}
(P/'docs/stage09_atlas_report.json').write_text(json.dumps(report,indent=2))
print('STAGE09_UV_ATLAS',json.dumps(report))
