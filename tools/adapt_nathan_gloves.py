"""Export anatomical left/right expedition gloves, CC0-derived, preserving shelf/hand anchors."""
from pathlib import Path
# Load the shared anatomical parser/helpers only. Existing rig and materials are read from source .blend.
source=Path(__file__).with_name('adapt_nathan_makehuman.py').read_text()
exec(compile(source.split('# Use positive-determinant transformation')[0],str(Path(__file__).with_name('adapt_nathan_makehuman.py')),'exec'))
# Preserve original gear shelf/hand dimensions in GLB meters (Blender front +Y).
# The old mesh has hand extents [-.0805,.048] X, [-.004,.051] up,
# and [-.1004,.0625] depth prior to cuff. The left glove mirrors the thumb silhouette.
def cuff_shell(name,rings,material):
 N=32;v=[];f=[]
 for y,rx,rz in rings:
  for i in range(N):
   t=i*math.tau/N;v.append((rx*math.cos(t),y,.026+rz*math.sin(t)))
 for j in range(len(rings)-1):
  for i in range(N):f.append((j*N+i,j*N+(i+1)%N,(j+1)*N+(i+1)%N,(j+1)*N+i))
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(v,[],f);mesh.update();mesh.materials.append(material)
 uv=mesh.uv_layers.new(name='ClothUV')
 for p in mesh.polygons:
  p.use_smooth=True
  for l in p.loop_indices:
   idx=mesh.loops[l].vertex_index;j,i=divmod(idx,N);uv.data[l].uv=(i/N,j/(len(rings)-1))
 o=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(o);return o
# Clear the scene's old rig and geometry after retaining original fabric materials.
for o in list(bpy.context.scene.objects):bpy.data.objects.remove(o,do_unlink=True)
scale=1.85/(9.3+8.181)
# hand_piece definition also used for body/interaction mesh, with no skeleton attached.
exec(compile(source[source.index('def handframe('):source.index('for label,s in')],str(Path(__file__).with_name('adapt_nathan_makehuman.py')),'exec'))
source_meshes=[]
for i,s in [(0,-1),(1,1)]:
 bpy.ops.object.select_all(action='DESELECT')
 o=hand_piece('ExpeditionGlove_'+('L' if i==0 else 'R'),s,Vector(),Vector((0,1,0)),Vector((1,0,0)),navy,None,1.10,.15)
 # Fit hand to legacy dimensions; y points forward in Blender; thumb mirrored.
 bounds=[(min(v.co[k] for v in o.data.vertices),max(v.co[k] for v in o.data.vertices)) for k in range(3)]
 goal=[(-.048,.0805) if i==0 else (-.0805,.048),(-.072,.111),(-.005,.057)]
 for v in o.data.vertices:
  for k in range(3):
   a,b=bounds[k];c,d=goal[k];v.co[k]=c+(v.co[k]-a)*(d-c)/(b-a)
 # Padded ribbed wrist and reflective stripe: hollow cuff with nested surfaces, not a cube.
 cuff=cuff_shell('InsulatedCuff_'+str(i),[(-.109,.049,.028),(-.102,.052,.030),(-.068,.048,.029),(-.041,.039,.025)],navy)
 reflective=bpy.data.materials.get('reflective tape')
 ring=cuff_shell('ReflectiveCuffBand_'+str(i),[(-.085,.050,.0305),(-.067,.049,.0305)],reflective)
 for a in [o,cuff,ring]:a.select_set(True)
 bpy.context.view_layer.objects.active=o
 bpy.ops.export_scene.gltf(filepath=str(P/'game/assets'/f'gear_glove_{i}.glb'),export_format='GLB',use_selection=True,export_animations=False)
 for a in [o,cuff,ring]:a.location.x+=(-.12 if i==0 else .12)
 source_meshes.extend([o,cuff,ring])
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_Nathan_Gloves.blend'))
print('NATHAN_GLOVES_OK')
