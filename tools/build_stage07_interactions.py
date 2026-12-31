"""Small interaction assets: modelled wall switch and irregular dashboard snow patch."""
import bpy, math, random
from pathlib import Path
P=Path(__file__).resolve().parents[1]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(name,c,rough,metal=0):
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*c,1);p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal;return m
plastic=mat('Warm ivory switch plate',(.64,.62,.56),.42);rocker=mat('Satin rocker polymer',(.8,.78,.70),.36);line=mat('Recessed perimeter',(.05,.06,.06),.65);steel=mat('Recessed slotted screws',(.28,.29,.28),.38,.75)
def box(n,pos,size,m,r):
 bpy.ops.mesh.primitive_cube_add(size=1,location=pos);o=bpy.context.object;o.name=n;o.dimensions=size;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m);mod=o.modifiers.new('Mold edge radius','BEVEL');mod.width=r;mod.segments=4;bpy.ops.object.modifier_apply(modifier=mod.name);bpy.ops.object.shade_smooth_by_angle();return o
# Godot wall faces +Z; Blender front is -Y.
box('Molded faceplate',(0,-.006,0),(.085,.012,.124),plastic,.006)
box('Recess',(0,-.013,0),(.059,.004,.079),line,.004)
o=box('Rocker',(0,-.016,0),(.054,.009,.075),rocker,.004);o.rotation_euler.x=.065
for z in [-.049,.049]:
 bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=.0036,depth=.0015,location=(0,-.013,z),rotation=(math.pi/2,0,0));o=bpy.context.object;o.name='Countersunk screw';o.data.materials.append(steel)
 box('Screw slot',(0,-.014,z),(.0045,.001,.0008),line,.0002)
bpy.ops.object.select_all(action='SELECT');bpy.ops.export_scene.gltf(filepath=str(P/'game/assets/stage07_switch.glb'),export_format='GLB',use_selection=True)
switch=list(bpy.context.selected_objects)
bpy.ops.object.select_all(action='DESELECT')
# Uneven shallow coat on dashboard lens, compact torn shape, mapped granular snow.
m=mat('Windblown snow crust',(.78,.85,.9),.91)
tex=m.node_tree.nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(P/'game/assets/terrain_near_snow_albedo.png'));tex.image.pack();m.node_tree.links.new(tex.outputs['Color'],m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
r=random.Random(44);v=[];f=[];uv=[];rings=9;n=48
for i in range(rings+1):
 t=i/rings
 for j in range(n):
  a=j/n*math.tau;s=1+.09*math.sin(5*a)+.035*math.cos(11*a)
  x=.116*t*math.cos(a)*s;y=.061*t*math.sin(a)*s;z=.002+.020*(1-t*t)+r.uniform(0,.004)*t
  v.append((x,y,z));uv.append((.5+x/.24,.5+y/.13))
for i in range(rings):
 for j in range(n):
  a=i*n+j;b=i*n+(j+1)%n;c=(i+1)*n+(j+1)%n;d=(i+1)*n+j;f.append((a,b,c,d))
me=bpy.data.meshes.new('Irregular snow skin');me.from_pydata(v,[],f);me.update();me.materials.append(m);u=me.uv_layers.new(name='Snow grain');o=bpy.data.objects.new('Dash snow crust',me);bpy.context.collection.objects.link(o)
for poly in me.polygons:
 poly.use_smooth=True
 for li in poly.loop_indices:u.data[li].uv=uv[me.loops[li].vertex_index]
o.select_set(True);bpy.context.view_layer.objects.active=o;bpy.ops.export_scene.gltf(filepath=str(P/'game/assets/stage07_dash_snow.glb'),export_format='GLB',use_selection=True)
for obj in switch:obj.location.x+=.6
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_Stage07_Interactions.blend'),compress=True)
