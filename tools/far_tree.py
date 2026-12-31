import bpy,math,random
from pathlib import Path
P=Path(__file__).resolve().parents[1];bpy.ops.wm.open_mainfile(filepath=str(P/'art_source/OutpostSeven_Exterior_Study.blend'));c=bpy.data.collections.new('ENV_far_spruce_LOD');bpy.context.scene.collection.children.link(c);random.seed(141)
v=[];f=[];ids=[]
for j in range(8):
 h=1+j*.74;r=1.52*(1-j/9.0);n=11;at=len(v)
 for i in range(n):a=i*math.tau/n+j*.31;k=r*random.uniform(.75,1.12);v.append((k*math.cos(a),k*math.sin(a),h+random.uniform(-.2,.09)))
 v.append((0,0,h+1.25));v.append((0,0,h-.19))
 for i in range(n):q=(i+1)%n;f.append((at+i,at+q,at+n));ids.append(1 if i%3 else 0);f.append((at+q,at+i,at+n+1));ids.append(0)
d=bpy.data.meshes.new('Silhouette and snow patches');d.from_pydata(v,[],f);d.update();o=bpy.data.objects.new('Spruce distant LOD',d);c.objects.link(o)
for name in ['Needles 1','Snow cover']:d.materials.append(bpy.data.materials[name])
for q,i in zip(d.polygons,ids):q.material_index=i
bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o;bpy.ops.export_scene.gltf(filepath=str(P/'game/assets/spruce_far.glb'),export_format='GLB',use_selection=True);o.location=(20,0,0);bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_Exterior_Study.blend'));print('FAR_LOD_OK',len(f))
