"""Original equirectangular polar twilight panoramas from procedural sky radiance.
No photo or generated screenshot: these are game sky textures at three cloud levels."""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image
P=Path(__file__).resolve().parents[1]
A=P/'game/graphics/textures/sky05';S=P/'art_source/textures/sky05';A.mkdir(parents=True,exist_ok=True);S.mkdir(parents=True,exist_ok=True)
W,H=1024,512
u,v=np.meshgrid(np.linspace(0,1,W,endpoint=False),np.linspace(0,1,H))
az=(u-.5)*2*np.pi; elevation=(.5-v)*np.pi;y=np.sin(elevation);x=np.cos(elevation)*np.sin(az);z=np.cos(elevation)*np.cos(az)
density=np.asarray(Image.open(P/'game/graphics/textures/stage04_cloud_density.png').convert('L'),dtype=np.float32)/255
N=density.shape[0]
def sample(x,y):
 xx=np.mod(x*N,N);yy=np.mod(y*N,N);xf=np.floor(xx);yf=np.floor(yy);x0=xf.astype(int)%N;y0=yf.astype(int)%N;fx=xx-xf;fy=yy-yf
 return (density[y0,x0]*(1-fx)+density[y0,(x0+1)%N]*fx)*(1-fy)+(density[(y0+1)%N,x0]*(1-fx)+density[(y0+1)%N,(x0+1)%N]*fx)*fy
def rgb(v):return np.array([int(v[i:i+2],16) for i in [0,2,4]],dtype=float)/255
def smooth(a,b,z):q=np.clip((z-a)/(b-a),0,1);return q*q*(3-2*q)
top=["0b1528","0c192c","101e30","15283d","1a2e43","223a50","07111c"];rim=["28394d","2a3c50","2c4155","334a60","3d566d","50657a","172938"];cloud=["172333","1b2939","1d2c3b","233345","2a3c4d","3a4b5c","101d29"]
def linear_srgb(c):
 return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)

def display_srgb(c):
 return np.where(c<=.0031308,12.92*c,1.055*np.maximum(c,0)**(1/2.4)-.055)

def northern_curtains(az,y):
 # Same curtain geometry and radiance as winter_sky.gdshader at drift=0.
 sheet=az+.16*np.sin(2.4*az)+.025*np.sin(9*az)
 lower=.32+.095*np.sin(2.1*sheet+.4)+.048*np.sin(5.3*sheet-.2)+.016*np.sin(11*sheet)
 h=y-lower
 arc=1-smooth(.65,1.85,np.abs(az+.12))
 patch=sample(sheet*.16+.35,np.full_like(y,.42))
 fine=sample((sheet+.21*h)*.95,.75+.05*h)
 rays=.20+.8*smooth(.33,.70,fine)
 edge=np.exp(-48*np.abs(h))
 veil=smooth(-.02,.028,h)*np.exp(-np.maximum(h,0)*(8.5-4*rays))
 near=arc*(.25+.75*smooth(.28,.72,patch))*(.32*edge+rays*veil)
 h_far=y-(.25+.046*np.sin(3*az-.9))
 far=(1-smooth(.4,1.45,np.abs(az-.65)))*smooth(-.025,.025,h_far)*np.exp(-np.maximum(h_far,0)*13)*(.4+.6*rays)
 grad=smooth(.035,.24,h)[...,None]
 near_color=(1-grad)*np.array([.013,.219,.080])+grad*np.array([.008,.109,.118])
 return (near[...,None]*near_color+far[...,None]*np.array([.005,.038,.042]))*(smooth(.065,.14,y)*(1-smooth(.70,.92,y)))[...,None]

# --evening-only preserves the previous six checked-in sets byte for byte.
cli=argparse.ArgumentParser(description=__doc__)
cli.add_argument("--evening-only",action="store_true")
evening_only=cli.parse_args().evening_only
for p in ([6] if evening_only else range(7)):
 t=np.clip(y,0,1)**.60
 c=rgb(rim[p])*(1-t[...,None])+rgb(top[p])*t[...,None]
 ground=rgb("192430" if p<5 else "273849" if p==5 else "101922")
 w=smooth(0,.42,-y);c=c*(1-w[...,None])+ground*w[...,None]
 den=sample(x/(np.maximum(y,0)+.29)*.72+p*.03,z/(np.maximum(y,0)+.29)*.72+p*.011)
 for level,cover in enumerate([.25,.56,.87]):
  k=smooth(.60-cover*.25,.81-cover*.25,den)*smooth(.015,.16,y)
  shade=rgb(cloud[p])*(.80+.20*smooth(.35,.88,den))[...,None]
  sky=c*(1-k[...,None]*.82)+shade*k[...,None]*.82
  if p==6:
   # The final night has no sun. Composite the two emission layers in linear
   # radiance behind a foreground cloud deck, then encode for the sRGB texture.
   # Godot panorama U: -Z (mission north)=seam, +X=.25, +Z=.5, -X=.75.
   # Keep both sides of the wrap continuous, not a southern arc at U=.5.
   a=np.arctan2(np.sin(u*2*np.pi),np.cos(u*2*np.pi))
   curtains=northern_curtains(a,y)*.90
   lit=linear_srgb(c)+curtains
   sky=display_srgb(lit*(1-k[...,None]*.82)+linear_srgb(shade)*k[...,None]*.82)
  img=Image.fromarray(np.uint8(np.clip(sky,0,1)*255),'RGB');n=f'phase{p}_cloud{level}.jpg'
  img.save(A/n,quality=91,subsampling=0);img.save(S/n,quality=91,subsampling=0)
print("sky panoramas",len(list(A.glob("*.jpg"))))
