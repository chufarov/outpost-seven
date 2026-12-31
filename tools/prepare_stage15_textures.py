"""Recolor licensed fitted garment textures while preserving source UV and normal maps."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
P=Path(__file__).resolve().parents[1]; S=P/'art_source/third_party/character15'; T=P/'art_source/textures/stage15';T.mkdir(exist_ok=True)
def rgb(p):return Image.open(p).convert('RGB')
def save_norm(p,name):rgb(p).resize((1024,1024),Image.Resampling.LANCZOS).save(T/name,optimize=True)
from character_uv_atlas import atlas
def tint(luma,hue,mid=70):
 factor=np.clip(luma/float(mid),.30,1.9);return factor[...,None]*np.array(hue)
def clothing(name,out,winter):
 folder=S/'clothes'/name;orig=rgb(folder/(name+'_diffuse.png')).resize((2048,2048)); ar=np.asarray(orig).astype(np.float32);lum=ar@np.array([.2126,.7152,.0722]);c,part=atlas(folder/(name+'.obj'),2048);x,y,z=c.transpose(2,0,1)
 if winter:
  # Actual original panels and seaming remain. Navy shell, graphite trousers, safety orange shoulder yoke, narrow reflective ribbon.
  result=tint(lum,(24,38,61),69);pants=(part==1);result[pants]=tint(lum,(31,35,41),105)[pants]
  # Under-placket: remove distracting plaid saturations but retain cloth shading.
  inner=part>=2;result[inner]=tint(lum,(47,49,55),68)[inner]
  coat=part==0;shoulder=coat&(y>5.15)&((np.abs(x)>.80)|(z<-.20));result[shoulder]=tint(lum,(188,70,19),68)[shoulder]
  torso_band=coat&(np.abs(x)<2.34)&(np.abs(y-4.53)<.12);arm_band=coat&(np.abs(x)>2.34)&(np.abs(np.abs(x)-3.30)<.12);band=torso_band|arm_band;result[band]=tint(lum,(169,177,181),69)[band]
  # Trouser stripes around calves. Keep lower material matte where boots overlay.
  stripe=pants&(np.abs(y+5.25)<.115);result[stripe]=tint(lum,(135,143,148),105)[stripe]
 else:
  result=tint(lum,(42,45,50),75);pants=part==1;result[pants]=tint(lum,(39,42,46),103)[pants]
  # Original sports logo is not the character's identity: use nearby knit grain to remove logo and piping.
  mask=((ar[:,:,0]>ar[:,:,2]*1.18)&(ar[:,:,0]>90)&(part==0)); sm=np.asarray(Image.fromarray(np.uint8(np.clip(result,0,255))).filter(ImageFilter.MedianFilter(17)));result[mask]=sm[mask]*.75+np.array([14,14,15]);
  im=Image.fromarray(np.uint8(np.clip(result,0,255))); # atlas coordinates based on original garment map
  # Copy knitted front subsection over graphics, feathered edge. Source texture remains untouched.
  sz=2048; box=(967,220,1280,480); patch=im.crop((970,530,1283,790));maskim=Image.new('L',patch.size,255);maskim=maskim.filter(ImageFilter.GaussianBlur(12));im.paste(patch,(box[0],box[1]),maskim);result=np.asarray(im)
 im=Image.fromarray(np.uint8(np.clip(result,0,255)))
 if winter:
  d=ImageDraw.Draw(im);font='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf';f=ImageFont.truetype(font,74);f2=ImageFont.truetype(font,82)
  # Back panel is the large left UV island; position in its central region.
  d.text((235,823),'RESCUE',font=f,fill=(190,197,200),anchor='mm',stroke_width=1,stroke_fill=(86,92,98));d.text((235,915),'07',font=f2,fill=(180,188,194),anchor='mm')
 im.save(T/(out+'_albedo.jpg'),quality=94,subsampling=0);save_norm(folder/(name+'_normal.png'),out+'_normal.png')
clothing('male_casualsuit05','winter',True);clothing('male_casualsuit02','home',False)
old=rgb(P/'art_source/third_party/makehuman/young_lightskinned_male_diffuse.png');mid=rgb(S/'skins/middleage_caucasian_male/middleage_lightskinned_male_diffuse.png');skin=np.asarray(Image.blend(old,mid,.52)).astype(np.float32);coords,part=atlas(P/'art_source/third_party/makehuman/base.obj',2048,True);x,y,z=coords.transpose(2,0,1);valid=part>=0
smooth=lambda a,b,v:np.clip((v-a)/(b-a),0,1)**2*(3-2*np.clip((v-a)/(b-a),0,1))
beard=smooth(6.88,7.13,y)*(1-smooth(7.68,7.94,y))*smooth(.55,1.05,z)*(1-smooth(.70,.94,np.abs(x)))*valid
# Keep lips and mid-face clean; cheek beard follows jawline rather than a uniform rectangle.
beard*=1-(1-smooth(.19,.28,np.abs(x)))*smooth(7.30,7.37,y)*(1-smooth(7.62,7.70,y));beard*=1-(1-smooth(.12,.22,np.abs(x)))*smooth(7.68,7.86,y)
rng=np.random.default_rng(16);noise=rng.random(beard.shape);dots=(noise>.93).astype(np.float32);shade=.10*beard+.24*beard*dots;skin=skin*(1-shade[...,None])+np.array([9,7,5])*beard[...,None];Image.fromarray(np.uint8(np.clip(skin,0,255))).save(T/'skin_2k.jpg',quality=95,subsampling=0)
# Fine small normal perturbation, continuous material detail rather than coarse geometric pores.
a=rng.normal(0,1,(1024,1024));ax=np.roll(a,1,1)-np.roll(a,-1,1);ay=np.roll(a,1,0)-np.roll(a,-1,0);n=np.stack([ax*.8+127.5,ay*.8+127.5,np.full_like(a,255)],axis=2);Image.fromarray(np.uint8(np.clip(n,0,255))).save(T/'skin_micro_normal.png')
h=Image.open(S/'hair/short02/short02_diffuse.png').convert('RGBA');harr=np.array(h).astype(float);harr[:,:,:3]*=np.array([.58,.53,.49]);Image.fromarray(np.uint8(np.clip(harr,0,255))).save(T/'hair_dark.png',optimize=True)
sock=S/'clothes/joepal_crude_high_socks/CrudeHighSocksDiffuse.png';a=np.asarray(rgb(sock)).astype(float);l=a@np.array([.2126,.7152,.0722]);Image.fromarray(np.uint8(np.clip(tint(l,(48,49,53),110),0,255))).resize((512,512)).save(T/'socks_albedo.jpg',quality=94)
yy,xx=np.mgrid[:256,:256];height=np.sin(xx*.65)*.3+np.sin(yy*.73)*.22;nx=np.gradient(height,axis=1)*28+128;ny=np.gradient(height,axis=0)*28+128;Image.fromarray(np.uint8(np.stack([nx,ny,np.full_like(nx,255)],axis=-1))).save(T/'socks_normal.png')
boots=S/'clothes/mindfront_shoes_biker_boots_male';ar=np.asarray(rgb(boots/'Shoes_Biker_Boots.png')).astype(np.float32);l=ar@np.array([.2126,.7152,.0722]);r=tint(l,(58,59,61),90);Image.fromarray(np.uint8(np.clip(r,0,255))).resize((1024,1024),Image.Resampling.LANCZOS).save(T/'boots_albedo.jpg',quality=94,subsampling=0);save_norm(boots/'Shoes_Biker_Boots_NRM.png','boots_normal.png')
print('Stage15 textures built')
