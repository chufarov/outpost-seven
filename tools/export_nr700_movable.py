import bpy,math
from pathlib import Path
from mathutils import Vector
P=Path(__file__).resolve().parents[1];bpy.ops.wm.open_mainfile(filepath=str(P/'art_source/OutpostSeven_Exterior_Study.blend'));c=bpy.data.collections['VEH_NR700_static_art'];offset=Vector((10,-7,0));dg=bpy.context.evaluated_depsgraph_get()
# Original geometry stays in editable source. Split independent moving pieces using their actual pivot.
def center_x(o):
 return sum((o.matrix_world@Vector(v))[0] for v in o.bound_box)/8-offset.x

def export_group(name,objects,pivot):
 bpy.ops.object.select_all(action='DESELECT');items=[];pivot=Vector((pivot[0],-pivot[2],pivot[1]))
 for o in objects:
  m=bpy.data.meshes.new_from_object(o.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg);n=bpy.data.objects.new(o.name,m);bpy.context.scene.collection.objects.link(n);n.matrix_world=o.matrix_world.copy();n.location-=offset+pivot;n.select_set(True);items.append(n)
 assert items,name
 bpy.context.view_layer.objects.active=items[0];bpy.ops.object.join();o=bpy.context.object;o.name=name
 bpy.ops.export_scene.gltf(filepath=str(P/'game/assets'/f'{name}.glb'),export_format='GLB',use_selection=True,export_apply=True,export_materials='EXPORT');bpy.data.objects.remove(o,do_unlink=True);print('NR700',name,len(objects),'pivot',tuple(pivot))
parts={k:[] for k in ['body','ski_l','ski_r','bar','tread']}
for o in c.objects:
 n=o.name
 if n.startswith(('Ski ','Yellow ski loop')):parts['ski_l' if center_x(o)<0 else 'ski_r'].append(o)
 elif n.startswith(('Handlebar','Rubber grip')):parts['bar'].append(o)
 elif n.startswith(('Lower tread','Upper tread')):parts['tread'].append(o)
 else:parts['body'].append(o)
export_group('nr700_body',parts['body'],(0,0,0));export_group('nr700_ski_l',parts['ski_l'],(-.42,.20,.73));export_group('nr700_ski_r',parts['ski_r'],(.42,.20,.73));export_group('nr700_bar',parts['bar'],(0,1.04,.33));
tread=next(o for o in parts['tread'] if o.name=='Lower tread');p=tread.location-offset;export_group('nr700_tread',[tread],(p.x,p.z,-p.y))
print('MOVABLE_EXPORT_OK')
