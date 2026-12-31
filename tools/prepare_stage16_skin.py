"""Non-generative material refinement from the existing CC0 MakeHuman UV and skin maps.
All Stage15 maps remain untouched. Maps are authored in the existing UV, not a scan of Nathan.
"""
from pathlib import Path
import numpy as np
from PIL import Image,ImageFilter
from character_uv_atlas import atlas
P=Path(__file__).resolve().parents[1]
A=P/'art_source/textures/stage16'; G=P/'game/assets/character16_textures'
A.mkdir(exist_ok=True);G.mkdir(exist_ok=True)
S=P/'art_source/third_party'
old=Image.open(P/'art_source/textures/stage15/skin_2k.jpg').convert('RGB')
old_arr=np.asarray(old).astype(np.float32)
adult=np.asarray(Image.open(S/'character15/skins/middleage_caucasian_male/middleage_lightskinned_male_diffuse.png').convert('RGB')).astype(np.float32)
c,part=atlas(S/'makehuman/base.obj',2048,True);x,y,z=c.transpose(2,0,1);valid=part>=0
def smooth(a,b,v):
 t=np.clip((v-a)/(b-a),0,1);return t*t*(3-2*t)
# MakeHuman landmarks: eye centers y=7.284, nose tip y≈6.91, mouth y≈6.60,
# chin y≈6.22. The old jaw mask went above the eye line. Rebuild the head from
# the unmodified licensed textures, retain the previous material on hands.
young=np.asarray(Image.open(S/'makehuman/young_lightskinned_male_diffuse.png').convert('RGB')).astype(np.float32)
face=smooth(5.96,6.20,y)*valid
head_skin=.28*young+.72*adult
skin=old_arr*(1-face[...,None])+head_skin*face[...,None]
front=smooth(.82,1.18,z)*valid
chin=smooth(6.11,6.27,y)*(1-smooth(6.52,6.68,y))*front*(1-smooth(.57,.77,np.abs(x)))
sides=smooth(.23,.39,np.abs(x))*(1-smooth(.65,.79,np.abs(x)))*smooth(6.23,6.39,y)*(1-smooth(6.87,7.00,y))*smooth(.66,1.16,z)*valid
moustache=(1-smooth(.24,.39,np.abs(x)))*smooth(6.68,6.72,y)*(1-smooth(6.80,6.85,y))*front*.75
jaw=np.maximum(np.maximum(chin,sides),moustache)
rng=np.random.default_rng(16);dots=(rng.random(jaw.shape)>.895).astype(np.float32)
grain=np.asarray(Image.fromarray(np.uint8(dots*255)).filter(ImageFilter.GaussianBlur(.35))).astype(np.float32)/255
amount=jaw*(.075+.27*grain);skin=skin*(1-amount[...,None])
cheek=smooth(6.82,6.96,y)*(1-smooth(7.21,7.36,y))*smooth(.22,.37,np.abs(x))*(1-smooth(.58,.78,np.abs(x)))*smooth(.76,1.19,z)*valid
skin+=cheek[...,None]*np.array([3.,-1.,-2.])
def save(img,name,**kwargs):
 img.save(A/name,**kwargs);(G/name).write_bytes((A/name).read_bytes())
save(Image.fromarray(np.uint8(np.clip(skin,0,255))),'skin_albedo_2k.jpg',quality=95,subsampling=0)
# Roughness varies by facial zone; green is glTF roughness. No metal or fake AO.
nose=(1-smooth(.09,.24,np.abs(x)))*smooth(6.78,6.86,y)*(1-smooth(7.06,7.15,y))*smooth(1.33,1.55,z)*valid
forehead=(1-smooth(.25,.55,np.abs(x)))*smooth(7.47,7.58,y)*(1-smooth(7.95,8.14,y))*smooth(.8,1.35,z)*valid
rr=np.clip(.57+.11*jaw+.045*cheek-.13*nose-.055*forehead+.012*(rng.random(jaw.shape)-.5),.40,.73)
rr=Image.fromarray(np.uint8(rr*255)).resize((1024,1024),Image.Resampling.LANCZOS)
save(Image.merge('RGB',(Image.new('L',rr.size,255),rr,Image.new('L',rr.size,0))),'skin_roughness_1k.png',optimize=True)
# Fine height map based on original skin detail, not invented large bumps; unit-length tangent normal.
lum=Image.fromarray(np.uint8(np.clip(skin@np.array([.2126,.7152,.0722]),0,255))).resize((1024,1024),Image.Resampling.LANCZOS)
hi=(np.asarray(lum).astype(np.float32)-np.asarray(lum.filter(ImageFilter.GaussianBlur(1.35))).astype(np.float32))/65
h=.09*hi+.045*rng.normal(0,.35,(1024,1024))
dy,dx=np.gradient(h);n=np.stack([-dx,-dy,np.ones_like(h)],axis=-1);n/=np.linalg.norm(n,axis=2,keepdims=True)
save(Image.fromarray(np.uint8(np.clip(n*127.5+127.5,0,255))),'skin_normal_1k.png',optimize=True)
print('Stage16 skin texture set:',[(p.name,p.stat().st_size) for p in G.iterdir() if p.suffix in ('.jpg','.png')])
