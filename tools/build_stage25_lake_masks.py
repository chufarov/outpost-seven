"""Bake original, fixed on-location lake snow/scour and fracture masks. Game doesn't need Python.
R: bank accumulations/wind drifts over full lake; G: buried/milky ice; B/A: local cracks and frost.
Coordinate spaces documented in lake_surface_25.gdshader. No source photography.
"""
from pathlib import Path
import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter
from PIL import Image,ImageDraw
rng=np.random.default_rng(725)
n=512
y,x=np.mgrid[0:n,0:n]/(n-1)
def field(nx,ny,xx=x,yy=y):
 a=rng.uniform(-1,1,(ny+5,nx+5));return map_coordinates(a,[2+yy*ny,2+xx*nx],order=3,mode='reflect')
def smooth(lo,hi,t):
 t=np.clip((t-lo)/(hi-lo),0,1);return t*t*(3-2*t)
# Distances in metres on original 290 x 198 m surface. Turbulent banding is
# strongest downwind, not equal perlin bumps everywhere. Warp cells once on disk.
xm=(x-.5)*290;zm=y*198
n1=field(8,7); n2=field(33,30);n3=field(90,85)
flow=(xm*.7+zm*.5)/26.;cross=(-xm*.26+zm*.85+3.*n1+.8*n2)/9.
streak=field(20,50,(flow+5.)/12.,cross/22.)
broad=field(8,8)+(field(30,26)*.20)
cover=smooth(-.21,.65,.51*streak+.40*broad+n2*.13+n3*.04)
# Windward banks at all four edges are buried by a continuous snow shelf with
# irregular broken fingers running out onto the transparent sheet.
edge=np.minimum.reduce([zm,198-zm,145-xm,145+xm]); reach=5.1+3.4*n1+2.6*n2+1.6*streak
bank=1.-smooth(reach,reach+5.4,edge);cover=1.-(1.-cover)*(1.-bank)
cloud=np.clip(.53+.25*n1+.11*n2+.04*n3,0,1)
# Local system: radius 8 m from rescue opening, fixed named central break and
# branching stress cracks. Use a dark hairline with uneven white under-ice scatter.
scale=3;N=n*scale;im=Image.new('L',(N,N));pen=ImageDraw.Draw(im)
def coord(p):return tuple((np.asarray(p)/16.+.5)*(N-1))
def crack(points,width=.023,branch=False):
 p=np.array(points[0],float);q=[coord(p)]
 for b in points[1:]:
  b=np.asarray(b);v=b-p;le=np.linalg.norm(v);nor=np.array([-v[1],v[0]])/max(le,.001)
  for t in np.linspace(0,1,max(2,int(le/.084)))[1:]:q.append(coord(p+v*t+nor*rng.normal(0,.018)*np.sin(np.pi*t)))
  p=b
 pen.line(q,fill=int(205 if branch else 245),width=max(1,int(N*width/16.)))
for points,width in [([[-1.45,-.58],[-2.15,-.9],[-2.48,-1.28],[-3.4,-1.55],[-3.82,-2.14],[-4.67,-2.53]],.039),([[-2.48,-1.28],[-2.47,-1.83],[-3.05,-2.42]],.023),([[.71,-1.10],[1.02,-1.89],[.86,-2.3],[1.26,-3.07],[1.14,-3.79]],.036),([[1.02,-1.89],[1.60,-2.05],[1.92,-2.47]],.016),([[1.48,.57],[2.25,.78],[2.64,.65],[3.25,.94],[3.78,.85]],.028),([[-.5,1.14],[-.26,1.85],[-.57,2.38],[-.45,3.33]],.035),([[-2.82,-2.69],[-2.5,-2.89],[-2.04,-3.06],[-1.53,-3.48]],.017)]:crack(points,width)
core=np.asarray(im.resize((n,n),Image.Resampling.LANCZOS))/255.
halo=np.maximum(0,(gaussian_filter(core,1.2)*1.8-core*.55));halo+=np.roll(core,1,1)*.52
# Scattered sub-surface air clusters: concentrated around fissures, sparse and
# irregular outside them, never a repeated overlay on all of the lake.
seeds=np.zeros((n,n));
for u,v,sz in rng.uniform([.1,.1,.35],[.9,.9,1.15],(125,3)):
 for _ in range(rng.integers(3,10)):
  px=int(u*n+rng.normal(0,2.8));py=int(v*n+rng.normal(0,2.8));seeds[py,px]=rng.uniform(.2,.8)*sz
halo=np.clip(halo+gaussian_filter(seeds,.68)*1.5,0,1)
# 28: Broad, bright drifts viewed at grazing incidence formerly became bars.
# Break each long fetch into short, irregular oblique islands at 2-9 m scales.
# Evaluate only while baking. The B/A fracture fields above remain unchanged.
coarse=field(17,14)
phase=field(9,8)
curl=field(29,20)
u=x+.019*phase+.009*curl; v=y+.025*coarse+.012*curl
islands=field(54,44,u,v)
scour=field(105,83,u,v)
# Keep sheltered bank drifts, but expose a clouded rough ice substrate rather
# than jumping between saturated white and pure black in the trodden expanse.
# Fine, discontinuous tongues interrupted along and across the wind. Near a bank
# the first-person camera sees only a few metres of crosswind span.
ridges=field(162,125,u+.005*scour,v+.003*curl)
finest=field(309,216,u+.003*islands,v+.002*scour)
new_cover=smooth(-.75,.92,.17*coarse+.20*islands+.31*scour+.32*ridges+.14*finest+.04*(2.*cover-1.))
cover=bank+(1.-bank)*new_cover
cloud=np.clip(.39+.28*cloud+.12*curl+.15*islands+.055*scour,0,1)
out=np.uint8(np.round(255*np.stack((cover,cloud,core,halo),axis=-1)).clip(0,255));path=Path(__file__).resolve().parents[1]/'game/graphics/textures/stage25_lake_masks.png';Image.fromarray(out).save(path,optimize=True)
