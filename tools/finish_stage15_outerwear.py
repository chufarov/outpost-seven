"""Original supplementary garment details, fit on licensed sewn jacket surface, not a primitive replacement."""
import math,random
from mathutils import Vector
from mathutils.bvhtree import BVHTree
# Executed inside rebuild_nathan_stage15.py after the principal garment/rig is built.
def custom_mesh(name,positions,faces,coords,weights,mat):
 return mesh(name,positions,coords,[('',[(v,v) for v in f]) for f in faces],weights,mat)
coat=bpy.data.objects['WinterTorso'];tree=BVHTree.FromPolygons([v.co.copy() for v in coat.data.vertices],[tuple(p.vertices) for p in coat.data.polygons]);
def surface_front(x,z):
 hit=tree.ray_cast(Vector((x,.45,z)),Vector((0,-1,0)),.7)
 return hit[0].y if hit[0] is not None else .10
hood_mat=material('Hood woven nylon',(.02,.04,.07),.79,T/'hood_albedo.jpg',T/'hood_normal.png');fur_mat=material('Hood layered fur cards',(.12,.10,.08),.86,T/'fur_cards.png',None,True)
# Flattened hood rests over back of jacket, sewn two panels with a center seam, variable thickness and curved folds.
# Coordinates are fitted to actual collar and shoulder points; opening lip is not a ring around the head.
N,M=32,18;ps=[];uvh=[];faces=[];wh=[]
def hood_p(u,t):
 x=(u*2-1);w=.17+.055*math.sin(math.pi*t)-.06*t
 z=1.575-.235*t-.043*abs(x)**1.5+.009*math.sin(5*x+8*t)*math.sin(math.pi*t)
 y=-.112-.115*math.sin(math.pi*t*.82)-.015*abs(x)+.007*math.sin(x*11+t*6)*math.sin(math.pi*t)
 return Vector((x*w,y,z))
for j0 in range(M+1):
 t=j0/M
 for k0 in range(N+1):
  u=k0/N;ps.append(hood_p(u,t));uvh.append((u,t));f=clamp=t*.75;wh.append({'hood_root':1-f,'hood_tip':f} if f>.001 else {'hood_root':1.})
for j0 in range(M):
 for k0 in range(N):
  a=j0*(N+1)+k0;faces.append((a,a+1,a+N+2,a+N+1))
h=custom_mesh('WinterTorso_FoldedHood',ps,faces,uvh,wh,hood_mat);solid=h.modifiers.new('Insulated lining thickness','SOLIDIFY');solid.thickness=.013;solid.offset=0.;solid.use_even_offset=True
# Apply mesh thickness before exporting (armature remains). Armature modifier ordering is kept.
bpy.context.view_layer.objects.active=h;bpy.ops.object.modifier_apply(modifier=solid.name)
# Natural heterogeneity of tufts, cross cards near opening edge, low fixed geometry and a shared alpha atlas.
random.seed(105);ps=[];uvh=[];faces=[];wh=[]
for k in range(168):
 u=(k+.5)/168;root=hood_p(u,.012);root.y-=.012;root.z+=.003
 spread=Vector(((u-.5)*.24,-.26,.94)).normalized()
 for layer in (0,1):
  shift=Vector((random.uniform(-.005,.005),random.uniform(-.008,.008),random.uniform(-.003,.009)));a=root+shift;length=random.uniform(.024,.052);d=(spread+Vector((random.uniform(-.45,.45),random.uniform(-.45,.25),random.uniform(-.2,.25)))).normalized();b=a+d*length;side=(Vector((1,0,.1)) if layer==0 else Vector((.1,1,.10)));side=(side-d*side.dot(d)).normalized()*random.uniform(.006,.011);i=len(ps);ps += [a-side,a+side,b+side*.58,b-side*.58];uvh += [(0,0),(1,0),(1,1),(0,1)];faces.append((i,i+1,i+2,i+3));wh.extend([{'hood_root':1.}]*4)
custom_mesh('WinterTorso_FurTrim',ps,faces,uvh,wh,fur_mat)
# A tailored storm placket and zipper tape bridge the existing panel opening. Surface height comes from actual jacket.
placketmat=material('Storm flap zipper textile',(.02,.03,.04),.73,T/'placket_albedo.png',T/'hood_normal.png')
ps=[];uvp=[];faces=[];wp=[]
for j0 in range(33):
 t=j0/32;z=.985+t*.545;outer=max(surface_front(-.067,z),surface_front(.067,z));half=.038+.004*math.sin(math.pi*t)
 for k0 in range(7):
  u=k0/6;x=(u*2-1)*half;ps.append(Vector((x,outer+.009+.004*(1-(u*2-1)**2),z)));uvp.append((u,t));f=max(0,min(1,(z-1.11)/.26));wp.append({'spine':1-f,'chest':f} if f>.001 else {'spine':1.})
for j0 in range(32):
 for k0 in range(6):
  a=j0*7+k0;faces.append((a,a+1,a+8,a+7))
custom_mesh('WinterTorso_StormFlap',ps,faces,uvp,wp,placketmat)
# Embroidered identification patches placed onto the existing chest, separate flush cloth panels.
for idx,(x,z,w,hh) in enumerate(((-.123,1.33,.105,.038),(.129,1.33,.116,.044))):
 patchmat=material('Rescue identity patch '+str(idx),(.02,.025,.03),.88,T/('patch_reed.png' if idx==0 else 'patch_rescue.png'))
 ps=[];uvp=[];faces=[];wp=[]
 for jj in range(4):
  for kk in range(7):
   u=kk/6;v=jj/3;vx=x+(u-.5)*w;vz=z+(v-.5)*hh;ps.append(Vector((vx,surface_front(vx,vz)+.004,vz)));uvp.append((u,v));wp.append({'chest':1.})
 for jj in range(3):
  for kk in range(6):a=jj*7+kk;faces.append((a,a+1,a+8,a+7))
 custom_mesh('WinterTorso_Identity_'+str(idx),ps,faces,uvp,wp,patchmat)
