"""Static rack/hand item forms from the same fitted Stage15 garment geometry and materials."""
import bpy,math
from pathlib import Path
from mathutils import Vector,Matrix
P=Path(__file__).resolve().parents[1]
objs=list(bpy.data.objects)
def export(name,selected,fn):
 out=[]
 for src in selected:
  o=bpy.data.objects.new(name+'_'+src.name,src.data.copy());bpy.context.collection.objects.link(o)
  for v in o.data.vertices:v.co=fn(src.matrix_world@v.co)
  for p in o.data.polygons:p.use_smooth=True
  out.append(o)
 bpy.ops.object.select_all(action='DESELECT')
 for o in out:o.select_set(True)
 bpy.context.view_layer.objects.active=out[0];bpy.ops.export_scene.gltf(filepath=str(P/'game/assets'/f'{name}.glb'),export_format='GLB',use_selection=True,export_skins=False,export_animations=False,export_materials='EXPORT')
 for o in out:bpy.data.objects.remove(o,do_unlink=True)
coat=[o for o in objs if o.type=='MESH' and o.name.startswith(('WinterTorso','WinterArm'))]
export('gear_parka_stage15',coat,lambda v:Vector((-v.x,-v.y,v.z-.88)))
for i,side in enumerate(('L','R')):
 boots=[o for o in objs if o.type=='MESH' and o.name=='WinterFoot_'+side];sgn=-1 if side=='L' else 1
 export('gear_boot_stage15_'+str(i),boots,lambda v,s=sgn:Vector((v.x-s*.115,v.y-.055,v.z)))
# Fold actual garment panels at knee; the original textured sewn topology is retained. The item is placed flat on bench.
legs=[o for o in objs if o.type=='MESH' and o.name.startswith('WinterLeg_')]
def fold(v):
 x=v.x*.82;d=v.z-.55;row=abs(d)*.62-.14;layer=.035 if d>=0 else .094;return Vector((x,row,layer+(v.y+.02)*.33))
export('gear_trousers_stage15',legs,fold)
print('STAGE15_GEAR_EXPORT_OK')
