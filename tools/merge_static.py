import bpy
from pathlib import Path
from mathutils import Vector
P=Path(__file__).resolve().parents[1];bpy.ops.wm.open_mainfile(filepath=str(P/'art_source/OutpostSeven_Stage01.blend')); dg=bpy.context.evaluated_depsgraph_get()
for name,coll,offset in [('cabin_shell','ARC_01_cabin_shell',(0,0,0)),('cabin_glass','ARC_01_cabin_shell',(0,0,0)),('cabin_furniture','INT_01_static_furniture',(0,0,0)),('spruce','spruce',(10,-8,0))]:
 bpy.ops.object.select_all(action='DESELECT');items=[];c=bpy.data.collections[coll]
 for o in c.objects:
  if o.type not in {'MESH','CURVE','FONT'}:continue
  glass=any(m and m.name=='Single glass pane' for m in o.data.materials)
  if name=='cabin_shell' and glass:continue
  if name=='cabin_glass' and not glass:continue
  e=o.evaluated_get(dg);m=bpy.data.meshes.new_from_object(e,preserve_all_data_layers=True,depsgraph=dg);n=bpy.data.objects.new('_merge_'+o.name,m);bpy.context.scene.collection.objects.link(n);n.matrix_world=o.matrix_world.copy();n.location-=Vector(offset);n.select_set(True);items.append(n)
 bpy.context.view_layer.objects.active=items[0];bpy.ops.object.join();o=bpy.context.object;o.name=name; print('MERGED',name,len(items),len(o.data.vertices),len(o.data.polygons),len(o.data.materials));bpy.ops.export_scene.gltf(filepath=str(P/'game/assets'/f'{name}.glb'),export_format='GLB',use_selection=True,export_apply=True,export_materials='EXPORT');bpy.data.objects.remove(o,do_unlink=True)
print('STATIC_EXPORT_OK')
