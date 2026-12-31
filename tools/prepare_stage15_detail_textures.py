from pathlib import Path
import numpy as np, random, math
from PIL import Image,ImageDraw,ImageFont,ImageFilter,ImageOps
P=Path(__file__).resolve().parents[1];T=P/'art_source/textures/stage15';T.mkdir(exist_ok=True)
rng=np.random.default_rng(16);y,x=np.mgrid[:512,:512];wave=np.sin(x*1.1)*np.sin(y*.95)*2.1+np.sin(x*.313+y*.19)*1.5;grain=rng.normal(0,1.4,wave.shape);v=wave+grain
im=np.stack([23+v,36+v,56+v],axis=2);Image.fromarray(np.uint8(np.clip(im,0,255))).save(T/'hood_albedo.jpg',quality=95,subsampling=0);nx=np.gradient(wave,axis=1)*1.8+128;ny=np.gradient(wave,axis=0)*1.8+128;Image.fromarray(np.uint8(np.clip(np.stack([nx,ny,np.full_like(nx,255)],axis=2),0,255))).save(T/'hood_normal.png')
# Alpha hair atlas: grouped multilayer fine strands with root-to-tip tint and variable length.
random.seed(15);fur=Image.new('RGBA',(256,512));d=ImageDraw.Draw(fur)
for i in range(205):
 x=random.uniform(4,251);x2=x+random.uniform(-28,28);start=random.randint(400,507);end=random.randint(10,210);width=random.choice([1,1,1,2,2,3]);brown=random.uniform(.75,1.25)
 prev=(x,start)
 for k in range(1,13):
  t=k/12;p=(x+(x2-x)*t+math.sin(t*math.pi)*random.uniform(-1.3,1.3),start+(end-start)*t);c=(int((61+104*t)*brown),int((49+97*t)*brown),int((40+90*t)*brown),int((240-90*t)*(1 if k<11 else .65)));d.line((prev,p),fill=c,width=width if k<10 else 1);prev=p
fur.save(T/'fur_cards.png')
# Zipper flap authored material; adjacent tape stitches and individual metal teeth.
im=Image.new('RGB',(256,1024),(26,40,61));d=ImageDraw.Draw(im);d.rectangle((101,0,154,1024),fill=(24,26,29));d.line((95,0,95,1024),fill=(49,53,60),width=3);d.line((161,0,161,1024),fill=(49,53,60),width=3)
for yy in range(6,1024,14):
 d.rounded_rectangle((116,yy,135,yy+7),radius=2,fill=(73,75,79));d.line((120,yy,131,yy),fill=(110,113,115),width=1)
for yy in range(0,1024,20):
 d.line((27,yy,27,yy+8),fill=(76,80,89),width=2);d.line((228,yy,228,yy+8),fill=(76,80,89),width=2)
d.rounded_rectangle((106,65,146,136),radius=10,fill=(39,42,45),outline=(91,92,95),width=2);d.rounded_rectangle((117,93,135,123),radius=6,fill=(24,26,28));im.save(T/'placket_albedo.png')
font='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
for name,lines in [('patch_reed.png',[('REED',80)]),('patch_rescue.png',[('ALASKA FIELD',33),('RESCUE • 07',41)])]:
 im=Image.new('RGB',(512,160),(23,34,46));d=ImageDraw.Draw(im);d.rounded_rectangle((6,6,505,153),radius=16,outline=(166,172,174),width=3);d.rounded_rectangle((12,12,499,147),radius=12,outline=(82,92,99),width=2)
 for i,(l,size) in enumerate(lines):d.text((256,80 if len(lines)==1 else 56+i*48),l,font=ImageFont.truetype(font,size),fill=(218,222,221),anchor='mm')
 ImageOps.mirror(im).save(T/name)
print('Detail atlases complete')
