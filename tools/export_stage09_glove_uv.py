import bpy,json
from pathlib import Path
P=Path(__file__).resolve().parents[1]
o=bpy.data.objects['Stage09_Glove_Continuous'];m=o.data;source=m.uv_layers['ScanUV']
target=m.uv_layers.new(name='Stage09PackedUV')
for i in range(len(source.data)):target.data[i].uv=source.data[i].uv
m.uv_layers.active=target
bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o;bpy.ops.object.mode_set(mode='EDIT')
bpy.ops.mesh.select_all(action='SELECT');bpy.ops.uv.select_all(action='SELECT')
# No island rotation, so tangent directions of the reused photo normal map
# remain consistent. Pack one glove rather than wasting other-hand atlas space.
bpy.ops.uv.pack_islands(rotate=False,scale=True,margin=.008)
bpy.ops.object.mode_set(mode='OBJECT')
source=m.uv_layers['ScanUV'];target=m.uv_layers['Stage09PackedUV'];target.active_render=True;m.calc_loop_triangles()
faces=[{'uv':[[float(x) for x in target.data[i].uv] for i in t.loops],'photo_uv':[[float(x) for x in source.data[i].uv] for i in t.loops],'material':m.polygons[t.polygon_index].material_index} for t in m.loop_triangles]
(P/'art_source/iterations09/glove_uv_triangles.json').write_text(json.dumps(faces,separators=(',',':')))
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/iterations09/Stage09_iteration3_packed.blend'),compress=True)
print('UV triangles',len(faces))
