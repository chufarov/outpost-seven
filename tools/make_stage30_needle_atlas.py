"""Reproducible six winter-spruce branchlets: original painted needle geometry.
Existing atlas layout and solid UV island remain fixed. B-R encodes powder snow
separately from leaf brightness. No external images and no new draw surfaces.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
import math, random, numpy as np
ROOT=Path(__file__).resolve().parents[1]
S=2
atlas=Image.new("RGBA",(1024*S,1024*S),(150,150,150,0))
for tile in range(6):
    rng=random.Random(30137+tile*1291)
    im=Image.new("RGBA",(512*S,256*S),(150,150,150,0))
    draw=ImageDraw.Draw(im)
    def line(pts, gray,w):
        draw.line([(round(x*S),round(y*S)) for x,y in pts], fill=(gray,gray,gray,255),width=max(1,round(w*S)),joint="curve")
    def needle(a,theta,length,gray,w):
        x,y=a; dx,dy=math.cos(theta),math.sin(theta);nx,ny=-dy,dx
        t=.30; b=(x+dx*length,y+dy*length); c=(x+dx*length*t,y+dy*length*t)
        p=[(x+nx*w*.28,y+ny*w*.28),(c[0]+nx*w,c[1]+ny*w),b,(c[0]-nx*w,c[1]-ny*w),(x-nx*w*.28,y-ny*w*.28)]
        draw.polygon([(round(x*S),round(y*S)) for x,y in p],fill=(gray,gray,gray,255))
        if length>19 and rng.random()<.48:
            line([a,(x+dx*length*.72,y+dy*length*.72)],min(255,gray+22),.7)
    def point(t):
        return 17+474*t,128+9*math.sin(5.2*t+tile*.8)*math.sin(math.pi*t)
    # Multiple irregular sprays grow from a woody axis. Long upper and lower
    # secondary stems overlap but end in separate pointed needles.
    for sign in (-1,1):
        for j in range(11):
            t=.055+j*.079+rng.uniform(-.019,.019)
            a=point(t); theta=sign*rng.uniform(.72,1.30)
            L=(94-58*t)*rng.uniform(.83,1.14)
            end=(a[0]+math.cos(theta)*L,a[1]+math.sin(theta)*L)
            line([a,end],rng.randint(111,145),rng.uniform(2.6,4.0))
            count=max(12,round(L*.32))
            for k in range(count):
                f=.045+.91*k/(count-1)
                p=(a[0]+(end[0]-a[0])*f,a[1]+(end[1]-a[1])*f)
                for side in (-1,1):
                    ang=theta+side*rng.uniform(.55,1.28)
                    length=(27-14*f)*rng.uniform(.78,1.27)*(1-.24*t)
                    needle(p,ang,length,rng.randint(129,221),rng.uniform(1.15,2.50))
            # Several short terminal twigs break up the texture silhouette.
            for f in (.35,.62,.86):
                p=(a[0]+(end[0]-a[0])*f,a[1]+(end[1]-a[1])*f)
                ang=theta+rng.choice((-1,1))*rng.uniform(.40,.82)
                ll=15+rng.random()*13
                e=(p[0]+math.cos(ang)*ll,p[1]+math.sin(ang)*ll)
                line([p,e],143,1.7)
                for q in range(7):
                    c=q/7; loc=(p[0]+(e[0]-p[0])*c,p[1]+(e[1]-p[1])*c)
                    for side in (-1,1):needle(loc,ang+side*rng.uniform(.65,1.3),rng.uniform(8,15),rng.randint(139,228),rng.uniform(1.0,2.1))
            needle(end,theta,17,rng.randint(174,227),2.7)
    line([point(i/35) for i in range(36)],139,4.8)
    for k in range(111):
        t=.012+k*.0087
        a=point(t)
        for side in (-1,1):
            needle(a,side*rng.uniform(.58,1.52),(42-29*t)*rng.uniform(.80,1.35),rng.randint(130,229),rng.uniform(1.15,2.5))
    # Snow powder follows the sprays: 6 individually distributed collections
    # of frost clumps, masked strictly to opaque needles. Gray base still
    # controls green/wood shading; blue-red is the separate snow mask.
    frost=Image.new("L",im.size,0); fd=ImageDraw.Draw(frost)
    for j in range(26+tile*2):
        t=rng.uniform(.07,.88); x,y=point(t)
        y+=rng.uniform(-1,1)*(69-39*t)
        rx=rng.uniform(8,29); ry=rng.uniform(4.5,15)
        fd.ellipse(tuple(round(v*S) for v in (x-rx,y-ry,x+rx,y+ry)),fill=rng.randint(155,255))
    frost=frost.filter(ImageFilter.GaussianBlur(2.1*S))
    arr=np.array(im); mask=np.asarray(frost,dtype=np.float32)/255
    # Warm green twigs have B=R; powder is carried by B-R and mipmapped.
    tone=arr[:,:,0].astype(np.float32)
    arr[:,:,2]=np.minimum(255,tone+(255-tone)*mask*.96).astype(np.uint8)
    arr[:,:,0]=np.maximum(0,tone-mask*35).astype(np.uint8)
    arr[:,:,1]=tone.astype(np.uint8)
    tile_im=Image.fromarray(arr,"RGBA")
    atlas.alpha_composite(tile_im,(tile%2*512*S,tile//2*256*S))
draw=ImageDraw.Draw(atlas);draw.rectangle((0,768*S,1024*S,1024*S),fill=(255,255,255,255))
atlas=atlas.resize((1024,1024),Image.Resampling.LANCZOS)
out=ROOT/"game/graphics/textures/stage18_spruce_needles.png"
atlas.save(out,optimize=True)
a=np.asarray(atlas)[:768,:,3]
print(out,out.stat().st_size,"alpha coverage",float((a>=59).mean()))
