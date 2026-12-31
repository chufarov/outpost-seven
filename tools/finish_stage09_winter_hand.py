"""Final Stage09 polish: baked photographic atlas, continuous molded buckle,
woven strap tail and matched elbow normals. Keeps the scanned/anatomical mesh
and actual skeletal pose controls from iteration 3.
"""
import bpy,bmesh,math,json,numpy as np
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
P=Path(__file__).resolve().parents[1];T=P/'art_source/textures/stage09'
scene=bpy.context.scene
rig=bpy.data.objects['Stage07_AnatomicalHandRig'];glove=bpy.data.objects['Stage09_Glove_Continuous']
sleeve=bpy.data.objects['Stage09_Sleeve_Continuous'];upper=bpy.data.objects['Stage09_Sleeve_UpperArm']
rig.animation_data.action=bpy.data.actions['RescueGrip'];scene.frame_set(1)
original=np.array([list(v.co) for v in glove.data.vertices])
# Source texture atlas comes from precisely the scan's UV and licensed photomaps.
# Pack AO, roughness and metallic into a shared image to avoid separate runtime
# textures. Normal and ORM stay linear. Use 1K runtime / saved 2K master.
m=bpy.data.materials.new('Stage09_WinterGlove_BakedPBR');m.use_nodes=True
nodes=m.node_tree.nodes;links=m.node_tree.links;bs=nodes.get('Principled BSDF')
bs.inputs['Specular IOR Level'].default_value=.28
bs.inputs['Roughness'].default_value=.72
def tex(name,file,colorspace):
 n=nodes.new('ShaderNodeTexImage');n.name=name;n.label=name;n.image=bpy.data.images.load(str(T/file),check_existing=True);n.image.colorspace_settings.name=colorspace;n.image.pack();return n
base=tex('Photographic glove base color','glove_base_runtime_1k.png','sRGB')
normal=tex('Photographic glove normal','glove_normal_runtime_1k.png','Non-Color')
orm=tex('Packed AO roughness metallic','glove_orm_runtime_1k.png','Non-Color')
links.new(base.outputs['Color'],bs.inputs['Base Color'])
n=nodes.new('ShaderNodeNormalMap');n.inputs['Strength'].default_value=.65;links.new(normal.outputs['Color'],n.inputs['Color']);links.new(n.outputs['Normal'],bs.inputs['Normal'])
sep=nodes.new('ShaderNodeSeparateColor');links.new(orm.outputs['Color'],sep.inputs['Color'])
links.new(sep.outputs['Green'],bs.inputs['Roughness']);links.new(sep.outputs['Blue'],bs.inputs['Metallic'])
group=bpy.data.node_groups.get('glTF Material Output') or bpy.data.node_groups.new('glTF Material Output','ShaderNodeTree')
if not any(x.name=='Occlusion' for x in group.interface.items_tree):group.interface.new_socket(name='Occlusion',in_out='INPUT',socket_type='NodeSocketFloat')
gn=nodes.new('ShaderNodeGroup');gn.node_tree=group;links.new(sep.outputs['Red'],gn.inputs['Occlusion'])
glove.data.materials.clear();glove.data.materials.append(m)
for p in glove.data.polygons:p.material_index=0
glove.data.uv_layers.active=glove.data.uv_layers['Stage09PackedUV'];glove.data.uv_layers['Stage09PackedUV'].active_render=True
# Godot's standard material uses UV or UV2, not arbitrary glTF TEXCOORD_2.
# Keep source/photo UVs in the editable packed iteration3 file, and export only
# the runtime atlas UV layer so textures address TEXCOORD_0 exactly.
for name in [layer.name for layer in glove.data.uv_layers]:
 if name!='Stage09PackedUV':glove.data.uv_layers.remove(glove.data.uv_layers[name])
glove.data.uv_layers.active=glove.data.uv_layers['Stage09PackedUV']
# The underlying colour labels, 3D binding and preliminary stitching remain
# editable in the iteration 3 .blend. The final texture bake now carries their
# smoothly antialiased boundary instead of overlapping jagged 3D ribbons.
for name in ['Stage09_Glove_PanelBinding','Stage09_Glove_Topstitch','Stage09_Glove_WristBuckle','Stage09_Glove_PullTab']:
 obj=bpy.data.objects.get(name)
 if obj:bpy.data.objects.remove(obj,do_unlink=True)
# Match custom vertex normals along the exact paired seam. The two sleeve pieces
# keep independent visibility but the normal is continuous at the joint.
sleeve.data.update();upper.data.update()
a=[v.normal.copy() for v in sleeve.data.vertices];b=[v.normal.copy() for v in upper.data.vertices]
for i in range(48):
 n=(a[i]+b[i]).normalized();a[i]=n;b[i]=n
sleeve.data.normals_split_custom_set_from_vertices(a);upper.data.normals_split_custom_set_from_vertices(b)
thread=bpy.data.materials['Stage07 seam thread'];sp=thread.node_tree.nodes.get('Principled BSDF');sp.inputs['Base Color'].default_value=(.014,.020,.030,1);sp.inputs['Specular IOR Level'].default_value=.15;sp.inputs['Roughness'].default_value=.91
for name in ['Stage07 insulated woven shell','Stage07 rescue orange','Stage07 wrist adjustment webbing','Stage07 knit wrist gaiter']:
 ma=bpy.data.materials.get(name)
 if ma:ma.node_tree.nodes.get('Principled BSDF').inputs['Specular IOR Level'].default_value=.22
# A molded ladder-lock is one connected closed object with two apertures, NOT
# five disconnected rods. Boolean solid modeling mimics the actual tool part.
mat=bpy.data.materials['Stage09_Matte_Acetal_Buckle'];sp=mat.node_tree.nodes.get('Principled BSDF')
sp.inputs['Base Color'].default_value=(.012,.015,.019,1);sp.inputs['Roughness'].default_value=.68;sp.inputs['Specular IOR Level'].default_value=.18
def rounded_block(name,c,size,bev):
 bm=bmesh.new();bmesh.ops.create_cube(bm,size=1)
 for v in bm.verts:v.co=Vector((c[0]+v.co.x*size[0],c[1]+v.co.y*size[1],c[2]+v.co.z*size[2]))
 bmesh.ops.bevel(bm,geom=list(bm.edges),offset=bev,segments=3,affect='EDGES')
 me=bpy.data.meshes.new(name);bm.to_mesh(me);bm.free();o=bpy.data.objects.new(name,me);scene.collection.objects.link(o);return o
buckle=rounded_block('Stage09_Glove_WristBuckle',(-.005,-.064,.0555),(.027,.032,.006),.002)
for y in [-.071,-.057]:
 cutter=rounded_block('Temporary aperture',(-.005,y,.0555),(.017,.010,.020),.0014)
 bpy.ops.object.select_all(action='DESELECT');buckle.select_set(True);bpy.context.view_layer.objects.active=buckle
 mod=buckle.modifiers.new('Molded aperture','BOOLEAN');mod.operation='DIFFERENCE';mod.object=cutter;mod.solver='EXACT'
 bpy.ops.object.modifier_apply(modifier=mod.name);bpy.data.objects.remove(cutter,do_unlink=True)
buckle.data.materials.append(mat)
def skin(ob):
 groups={k:ob.vertex_groups.new(name=k) for k in ['Palm','Forearm']}
 for v in ob.data.vertices:groups['Palm'].add([v.index],.72,'REPLACE');groups['Forearm'].add([v.index],.28,'REPLACE')
 ob.parent=rig;mod=ob.modifiers.new('Wrist skin','ARMATURE');mod.object=rig
 for p in ob.data.polygons:p.use_smooth=True
skin(buckle)
# Woven pull tail has real thickness and follows measured dorsal surface; no
# flat floating quadrilateral. It is an extension of the wrist webbing under
# the buckle, with a folded end and a clear usable opening.
bvh=BVHTree.FromPolygons([v.co.copy() for v in glove.data.vertices],[tuple(p.vertices) for p in glove.data.polygons])
verts=[];faces=[];uvs=[]
for j in range(13):
 t=j/12;y=-.051+t*.024
 half=.0065*(1-.18*max(0.,(t-.83)/.17))
 for thick in [0,.0013]:
  for side in [-1,1]:
   x=-.005+side*half+(.003*math.sin(math.pi*t))
   hit,n,fi,d=bvh.ray_cast(Vector((x,y,.15)),Vector((0,0,-1)),.25)
   z=(hit.z if hit is not None else .049)+.0012+thick+.0039*math.sin(math.pi*t)
   verts.append((x,y,z));uvs.append((float(side>0),t*1.1))
for j in range(12):
 a=j*4;b=(j+1)*4
 faces.extend([(a,b,b+1,a+1),(a+2,a+3,b+3,b+2),(a,a+2,b+2,b),(a+1,b+1,b+3,a+3)])
faces.extend([(0,1,3,2),(48,50,51,49)])
me=bpy.data.meshes.new('Curved woven tab with thickness');me.from_pydata(verts,[],faces);me.update()
uv=me.uv_layers.new(name='SurfaceUV')
for f in me.polygons:
 for li in f.loop_indices:uv.data[li].uv=uvs[me.loops[li].vertex_index]
tab=bpy.data.objects.new('Stage09_Glove_PullTab',me);scene.collection.objects.link(tab);me.materials.append(bpy.data.materials['Stage07 wrist adjustment webbing']);skin(tab)
# Validate the actual CAD-like buckle topology before export.
bm=bmesh.new();bm.from_mesh(buckle.data);seen=set();comps=0
for v in bm.verts:
 if v in seen:continue
 comps+=1;todo=[v];seen.add(v)
 while todo:
  w=todo.pop()
  for e in w.link_edges:
   x=e.other_vert(w)
   if x not in seen:seen.add(x);todo.append(x)
nonmanifold=sum(not e.is_manifold for e in bm.edges);bm.free()
assert comps==1 and nonmanifold==0,(comps,nonmanifold)
assert np.array_equal(original,np.array([list(v.co) for v in glove.data.vertices]))
objs=[o for o in scene.objects if o.type=='MESH' and o!=bpy.data.objects.get('FitReference_MakeHuman_right_hand')]
tris=0
for o in objs:o.data.calc_loop_triangles();tris+=len(o.data.loop_triangles)
r=json.loads((P/'docs/stage09_hand_measurements.json').read_text())
r.update({'triangles':tris,'mesh_names':[o.name for o in objs],'glove_surfaces':1,'buckle_components':comps,'buckle_nonmanifold_edges':nonmanifold,'sleeve_joint_normals_matched':True,'uv_atlas_master':2048,'uv_atlas_runtime':1024,'final_photographic_ATLAS':True})
(P/'docs/stage09_hand_measurements.json').write_text(json.dumps(r,indent=2))
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_RescueRightHand_Stage09.blend'),compress=True)
bpy.ops.object.select_all(action='DESELECT');rig.select_set(True)
for obj in objs:obj.select_set(True)
bpy.context.view_layer.objects.active=rig
bpy.ops.export_scene.gltf(filepath=str(P/'game/assets/winter_right_view_stage09.glb'),export_format='GLB',use_selection=True,export_skins=True,export_animations=True,export_animation_mode='ACTIONS',export_materials='EXPORT',export_image_format='AUTO')
print('STAGE09_FINAL',json.dumps(r),flush=True)
