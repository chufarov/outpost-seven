import bpy, math, random
from pathlib import Path
from mathutils import Vector
from mathutils.noise import fractal
P=Path(__file__).resolve().parents[1]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def B(p):return (p[0],-p[2],p[1])
def mat(n,c,rough,metal=0,emit=0):
 m=bpy.data.materials.new(n);m.use_nodes=True;m.diffuse_color=(*c,1);p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
 if emit:p.inputs['Emission Color'].default_value=(*c,1);p.inputs['Emission Strength'].default_value=emit
 return m
stone=mat('Weathered slate',(.22,.25,.27),.95);snow=mat('Alpine snow',(.76,.79,.80),.93);mix=mat('Windblown ridge',(.48,.52,.54),.93)
def export(name,objects):
 bpy.ops.object.select_all(action='DESELECT')
 for o in objects:o.select_set(True)
 bpy.context.view_layer.objects.active=objects[0]
 bpy.ops.export_scene.gltf(filepath=str(P/'game/assets'/f'{name}.glb'),export_format='GLB',use_selection=True,export_apply=True)
# A distant non-colliding ring of mountains, entirely outside the traversable valley.
# Width 1260 m, length 1420 m; undulating peaks and snow gullies.
verts=[];faces=[];mids=[]
N=192;R=32
for i in range(N+1):
 a=i/N*math.tau
 nx=math.cos(a);nz=math.sin(a)
 # Elliptical border encloses the 0–825m route.
 for j in range(R+1):
  u=j/R
  x=nx*(340+u*520);z=350+nz*(520+u*470)
  # Broad foothills at inside, craggy alpine ridges around centre, lower outside.
  envelope=math.sin(math.pi*u)**1.15
  noise=fractal(Vector((x*.009,z*.009,1.23)),1.0,2.1,4)
  jag=fractal(Vector((x*.035,z*.035,3.8)),1.0,2.0,3)
  ridges=(.52+.22*math.sin(5*a+2)+.18*math.sin(11*a+.7)+.09*math.sin(19*a))
  h=-43+envelope*(100+140*ridges+55*noise+22*jag)
  verts.append(B((x,h,z)))
for i in range(N):
 for j in range(R):
  a=i*(R+1)+j;b=a+R+1;faces.extend([(a,b,b+1),(a,b+1,a+1)])
m=bpy.data.meshes.new('Alpine skyline mesh');m.from_pydata(verts,[],faces);m.update()
for matl in [stone,mix,snow]:m.materials.append(matl)
o=bpy.data.objects.new('Valley Skyline',m);bpy.context.collection.objects.link(o)
for p in m.polygons:
 h=sum(m.vertices[k].co.z for k in p.vertices)/len(p.vertices)
 # Godot up equals Blender Z.
 slope=abs(p.normal.z)
 p.material_index=2 if h>30 and slope>.83 else 1 if h>-5 and slope>.48 else 0
 p.use_smooth=True
export('alpine_backdrop',[o])
# Modelled suspended steel pendant + frosted diffuser and ceiling mount, all relative to shade.
metal=mat('Pendant brushed steel',(.075,.085,.09),.40,.75);diff=mat('Warm opal diffuser',(.89,.71,.47),.55,0,1.8)
def lathe(n,profile,ma):
 v=[];f=[];S=48
 for y,r in profile:
  for i in range(S):
   a=i/S*math.tau;v.append(B((r*math.cos(a),y,r*math.sin(a))))
 for j in range(len(profile)-1):
  for i in range(S):f.append((j*S+i,j*S+(i+1)%S,(j+1)*S+(i+1)%S,(j+1)*S+i))
 mesh=bpy.data.meshes.new(n);mesh.from_pydata(v,[],f);mesh.update();mesh.materials.append(ma)
 q=bpy.data.objects.new(n,mesh);bpy.context.collection.objects.link(q)
 for p in mesh.polygons:p.use_smooth=True
 return q
parts=[lathe('Pendant spun metal shade',[(.02,.16),(.03,.18),(.065,.19),(.115,.185),(.17,.13),(.19,.035),(.20,.022)],metal),
lathe('Opal glass underside',[(.017,0),(.017,.15),(.025,.16),(.04,.16)],diff),
lathe('Suspension tube',[(.18,.012),(.58,.012)],metal),
lathe('Ceiling canopy',[(.56,.04),(.58,.075),(.62,.075),(.625,0)],metal)]
export('warm_pendant',parts)
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source'/'OutpostSeven_Lighting_Stage04.blend'))
print('STAGE04_GEOMETRY_OK',len(verts),len(faces))
