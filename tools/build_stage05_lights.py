"""Original modelled LED headlamp and bedside lamp. All dimensions in metres."""
import bpy,math
from mathutils import Vector
from pathlib import Path
P=Path(__file__).resolve().parents[1]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def B(v):return (v[0],-v[2],v[1])
def mat(n,c,rough=.6,metal=0,emit=0):
 m=bpy.data.materials.new(n);m.use_nodes=True;m.diffuse_color=(*c,1);p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
 if emit:p.inputs['Emission Color'].default_value=(*c,1);p.inputs['Emission Strength'].default_value=emit
 return m
rubber=mat('Weather sealed rubber',(.045,.05,.052),.86);metal=mat('Dark anodized aluminium',(.09,.105,.115),.34,.72);lens=mat('Optical reflector',(.64,.72,.76),.18,.74);led=mat('LED phosphor',(.86,.85,.66),.48);strap=mat('Woven elastic strap',(.070,.075,.08),.94);amber=mat('Warm linen diffuser',(.84,.59,.31),.65,0,1.35);brass=mat('Bedside brushed brass',(.31,.20,.09),.38,.6);base=mat('Matte ceramic base',(.28,.22,.17),.7)
def mesh(n,v,f,m):
 d=bpy.data.meshes.new(n);d.from_pydata([B(q) for q in v],[],f);d.update();o=bpy.data.objects.new(n,d);bpy.context.collection.objects.link(o);d.materials.append(m)
 for p in d.polygons:p.use_smooth=True
 return o
def lathe_y(n,profile,m,center=(0,0,0),steps=48):
 v=[];f=[]
 for y,r in profile:
  for i in range(steps):
   a=i*math.tau/steps;v.append((center[0]+r*math.cos(a),center[1]+y,center[2]+r*math.sin(a)))
 for j in range(len(profile)-1):
  for i in range(steps):f.append((j*steps+i,j*steps+(i+1)%steps,(j+1)*steps+(i+1)%steps,(j+1)*steps+i))
 return mesh(n,v,f,m)
def lathe_z(n,profile,m,cx=0,cy=0,steps=40):
 v=[];f=[]
 for z,r in profile:
  for i in range(steps):
   a=i*math.tau/steps;v.append((cx+r*math.cos(a),cy+r*math.sin(a),z))
 for j in range(len(profile)-1):
  for i in range(steps):f.append((j*steps+i,j*steps+(i+1)%steps,(j+1)*steps+(i+1)%steps,(j+1)*steps+i))
 return mesh(n,v,f,m)
def bevel_box(n,p,size,m,r=.006):
 bpy.ops.mesh.primitive_cube_add(size=1,location=B(p));o=bpy.context.object;o.name=n;o.dimensions=(size[0],size[2],size[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m);mod=o.modifiers.new('Moulded radius','BEVEL');mod.width=r;mod.segments=3;return o
def export(n,objects):
 bpy.ops.object.select_all(action='DESELECT')
 for o in objects:o.select_set(True)
 bpy.context.view_layer.objects.active=objects[0]
 bpy.ops.export_scene.gltf(filepath=str(P/'game/assets'/f'{n}.glb'),export_format='GLB',use_selection=True,export_apply=True)
# Compact twin optic weather-sealed headlamp; local -Z is forward.
h=[bevel_box('Moulded headlamp housing',(0,0,0),(.103,.051,.041),rubber,.009),
   bevel_box('Adjustment hinge',(0,-.033,.013),(.062,.020,.023),metal,.004),
   bevel_box('Low profile button',(0,.028,.002),(.024,.006,.020),metal,.003)]
for x,r in [(-.024,.016),(.025,.013)]:
 h.append(lathe_z('Machined fluted bezel',[(-.012,r+.003),(-.025,r+.003),(-.027,r+.001),(-.027,r),(-.020,r)],metal,x))
 h.append(lathe_z('Reflector bowl',[(-.028,r),(-.019,r*.65),(-.012,r*.15),(-.010,0)],lens,x))
 h.append(lathe_z('LED emitter',[(-.012,0),(-.012,.003),(-.010,.003)],led,x))
# Curved elastic strap, smooth ribbon rather than primitive ring.
v=[];f=[];N=72
for i in range(N+1):
 a=i/N*math.tau
 for y in [-.014,.014]:v.append((.105*math.sin(a),y,.115*(1-math.cos(a))+.015))
for i in range(N):f.append((2*i,2*i+1,2*(i+1)+1,2*(i+1)))
h.append(mesh('Elastic helmet strap',v,f,strap));export('gear_headlamp',h)
for o in h:o.location.x+=1.0
# Bedside lamp with separately modelled stand and tapered textile shade.
parts=[lathe_y('Ceramic footprint',[(0,0),(0,.078),(.007,.082),(.022,.082),(.04,.06),(.041,0)],base),
lathe_y('Brass stem',[(.034,.012),(.22,.012),(.225,.025)],brass),
lathe_y('Warm linen shade',[(.19,.105),(.22,.105),(.335,.068),(.35,.065)],amber),
lathe_y('Shade top retaining rim',[(.34,.065),(.35,.065),(.355,.059)],brass)]
export('bedside_lamp',parts)
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source'/'OutpostSeven_NightLighting_Stage05.blend'))
print('STAGE05_LIGHT_ASSETS_OK',len(h),len(parts))
