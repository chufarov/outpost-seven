"""Original procedural hand-authored conifer brush texture.
Supersampled individual twig and needle silhouettes, no photos or web assets.
Each tile is a different branchlet with woody axis and tapering needle growth.
The bottom-right region is a white texel island for opaque trunk/snow meshes.
"""
from pathlib import Path
from PIL import Image, ImageDraw
import random, math
R=Path(__file__).resolve().parents[1]
S=2
atlas=Image.new("RGBA",(1024*S,1024*S),(180,180,180,0))
for tile in range(6):
    rng=random.Random(74187+tile*271)
    x0=tile%2*512
    y0=tile//2*256
    tile_img=Image.new("RGBA",(512*S,256*S),(180,180,180,0));d=ImageDraw.Draw(tile_img)
    def draw_line(points,fill,width):
        d.line([(round(x*S),round(y*S)) for x,y in points],fill=fill,width=max(1,int(width*S)),joint='curve')
    def needle(a,theta,length,gray):
        # A tapered dark base, satin central needle rib, fine pointed endpoint.
        x,y=a;direction=(math.cos(theta),math.sin(theta));normal=(-direction[1],direction[0])
        b=(x+direction[0]*length,y+direction[1]*length)
        c=(x+direction[0]*length*.31,y+direction[1]*length*.31)
        w=rng.uniform(1.0,2.4)
        xy=[(x+normal[0]*w*.45,y+normal[1]*w*.45),(c[0]+normal[0]*w,c[1]+normal[1]*w),b,
            (c[0]-normal[0]*w,c[1]-normal[1]*w),(x-normal[0]*w*.45,y-normal[1]*w*.45)]
        d.polygon([(round(p[0]*S),round(p[1]*S)) for p in xy],fill=(gray,gray,gray,255))
        if length>19:
            light=min(255,gray+24)
            draw_line([(x,y),(x+direction[0]*length*.72,y+direction[1]*length*.72)],(light,light,light,230),.8)
    def ctr(t):
        return (21+470*t,128+9*math.sin(t*5+tile*.8)*math.sin(t*math.pi)+4*math.sin(tile)*t)
    # Secondary twig sprays emerge alternately from the shoot; all are
    # asymmetric and needles grow radially along each twig, not a solid leaf.
    for sign in (-1,1):
        for j in range(7):
            t=.12+j*.111+rng.uniform(-.027,.023)
            a=ctr(t)
            extent=(86-62*t)*rng.uniform(.73,1.08)
            theta=sign*rng.uniform(.83,1.31)
            end=(a[0]+math.cos(theta)*extent,a[1]+math.sin(theta)*extent)
            draw_line([a,end],(133,133,133,255),rng.uniform(1.8,3.8))
            for k in range(12):
                f=.09+k*.078
                p=(a[0]+(end[0]-a[0])*f,a[1]+(end[1]-a[1])*f)
                for side in (-1,1):
                    angle=theta+side*rng.uniform(.43,1.22)
                    length=(22-10*f)*rng.uniform(.76,1.28)*(1-.32*t)
                    needle(p,angle,length,rng.randint(126,242))
            needle(end,theta+sign*.08,14,rng.randint(172,228))
    stem=[ctr(i/24) for i in range(25)]
    draw_line(stem,(131,131,131,255),3.7)
    for k in range(59):
        t=.04+k*.016
        a=ctr(t)
        for side in (-1,1):
            angle=side*rng.uniform(.72,1.62)
            length=(40-27*t)*rng.uniform(.68,1.36)
            needle(a,angle,length,rng.randint(129,245))
    for k in range(12):
        t=.90+k*.008
        needle(ctr(t),rng.uniform(-.63,.63),rng.uniform(10,25),rng.randint(160,239))
    atlas.alpha_composite(tile_img,(x0*S,y0*S))
d=ImageDraw.Draw(atlas)
d.rectangle((0,768*S,1024*S,1024*S),fill=(255,255,255,255))
atlas=atlas.resize((1024,1024),Image.Resampling.LANCZOS)
out=R/'game/graphics/textures/stage18_spruce_needles.png'
atlas.save(out,optimize=True)
print(out, out.stat().st_size)
