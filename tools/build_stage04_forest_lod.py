"""Original mid/far spruce LODs: tapered trunk and individual staggered branch fans.
The authored high-detail trees are left unchanged."""
import bpy,math,random
from pathlib import Path
P=Path(__file__).resolve().parents[1]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(n,c):
 m=bpy.data.materials.new(n);m.use_nodes=True;m.diffuse_color=(*c,1);p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=.94;return m
bark=mat('Spruce bark',(.10,.065,.037));needles=mat('Spruce needles',(.035,.087,.058));tip=mat('Spruce tips',(.052,.126,.078));snow=mat('Spruce snow cover',(.80,.82,.81))
def make(name,whorls,branches,seed):
 rng=random.Random(seed);verts=[];faces=[];ids=[]
 def poly(coords,idx):
  offset=len(verts);verts.extend(coords);faces.append(tuple(range(offset,offset+len(coords))));ids.append(idx)
 # taper an actual trunk rather than relying on foliage geometry.
 sides=8
 for j,(z,r) in enumerate([(0,.13),(1.35,.105),(3.1,.07),(4.9,.038),(6.7,.009)]):
  for i in range(sides):
   a=math.tau*i/sides;verts.append((math.cos(a)*r,math.sin(a)*r,z))
  if j:
   for i in range(sides):faces.append(((j-1)*sides+i,(j-1)*sides+(i+1)%sides,j*sides+(i+1)%sides,j*sides+i));ids.append(0)
 for j in range(whorls):
  h=.8+j*5.7/whorls
  lim=1.48*(1-(h-.6)/6.7)**.86
  for i in range(branches+(j%2)):
   a=math.tau*i/(branches+j%2)+j*.66+rng.uniform(-.17,.17)
   radial=(math.cos(a),math.sin(a));side=(-radial[1],radial[0])
   r=lim*rng.uniform(.78,1.22);w=r*rng.uniform(.23,.36);z=h+rng.uniform(-.15,.12);drop=r*rng.uniform(.11,.24)
   def q(t,sideways,dz):return (radial[0]*t*r+side[0]*sideways*w,radial[1]*t*r+side[1]*sideways*w,z+dz)
   # Layered needle fan: root, jagged fan edge, long hanging tip.
   pts=[q(.05,0,.06),q(.30,-.72,.035),q(.48,-1.,-.01),q(.64,-.56,-drop*.28),q(.82,-.37,-drop*.62),q(1.,0,-drop),q(.78,.45,-drop*.57),q(.56,.92,-drop*.28),q(.33,.65,.015)]
   ridge=q(.45,0,r*.145)
   for k in range(len(pts)):
    poly([pts[k],pts[(k+1)%len(pts)],ridge],1 if k%3 else 2)
   # Thin snowy patches follow exposed upper part of bough, irregular coverage.
   if rng.random()>.19:
    a0=q(.15,0,.073);b=q(.39,-.55,r*.08);c=q(.72,-.16,-drop*.35+r*.07);d=q(.73,.18,-drop*.36+r*.065);e=q(.37,.52,r*.09);peak=q(.46,0,r*.16)
    for k,v in enumerate([a0,b,c,d,e]):poly([v,[a0,b,c,d,e][(k+1)%5],peak],3)
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
 for m in [bark,needles,tip,snow]:mesh.materials.append(m)
 o=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(o)
 for f,i in zip(mesh.polygons,ids):f.material_index=i;f.use_smooth=True
 bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o;bpy.ops.export_scene.gltf(filepath=str(P/'game/assets'/f'{name}.glb'),export_format='GLB',use_selection=True)
 print(name,len(faces))
 return o
a=make('spruce_mid_natural',11,7,609);b=make('spruce_far_natural',7,5,913);b.location.x=4
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source'/'OutpostSeven_ForestLOD_Stage04.blend'))
