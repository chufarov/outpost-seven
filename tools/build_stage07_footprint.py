"""Small geometric boot imprint, not a flat opaque square. Blender original included."""
import bpy, math
from pathlib import Path
P=Path(__file__).resolve().parents[1]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(name,c):
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*c,1);p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=.92;m.diffuse_color=(*c,1);return m
compressed=mat('Compressed snow',(.36,.44,.53));lip=mat('Raised granular snow',(.64,.74,.84));lug=mat('Packed tread recesses',(.25,.33,.41))
v=[];faces=[];mi=[]
# sole outline follows a typical expedition boot: broad toe, narrow arch and heel.
outline=[(-.044,-.145),(-.057,-.105),(-.058,-.064),(-.045,-.025),(-.038,.015),(-.047,.06),(-.050,.111),(-.035,.145),(.035,.145),(.050,.111),(.047,.06),(.038,.015),(.045,-.025),(.058,-.064),(.057,-.105),(.044,-.145),(.020,-.159),(-.020,-.159)]
# v coordinates are Blender local x/y and z vertical; Godot import maps the plane.
v=[(0,0,.001)]
for x,y in outline:v.append((x,y,.001))
for i in range(len(outline)):faces.append((0,i+1,(i+1)%len(outline)+1));mi.append(0)
start=len(v)
for x,y in outline:v.extend([(x,y,.001),(x*1.10,y*1.035,.004)])
for i in range(len(outline)):
 j=(i+1)%len(outline);faces.append((start+2*i,start+2*j,start+2*j+1,start+2*i+1));mi.append(1)
def patch(coords):
 k=len(v);v.extend([(x,y,.0028) for x,y in coords]);faces.append(tuple(range(k,k+len(coords))));mi.append(2)
for y in [-.125,-.099,-.073,-.047,.051,.080,.110]:
 for sign in [-1,1]:
  patch([(sign*.012,y-.009),(sign*.041,y+.001),(sign*.041,y+.010),(sign*.012,y+.004)])
for y in [-.02,.007,.029]:patch([(-.021,y-.006),(.021,y-.006),(.021,y+.006),(-.021,y+.006)])
m=bpy.data.meshes.new('Tread imprint geometry');m.from_pydata(v,[],faces);m.update()
for x in [compressed,lip,lug]:m.materials.append(x)
for f,idx in zip(m.polygons,mi):f.material_index=idx
o=bpy.data.objects.new('NR rescue boot footprint',m);bpy.context.collection.objects.link(o);o.select_set(True);bpy.context.view_layer.objects.active=o
bpy.ops.export_scene.gltf(filepath=str(P/'game/assets/stage07_footprint.glb'),export_format='GLB',use_selection=True)
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_Stage07_Footprint.blend'),compress=True)
