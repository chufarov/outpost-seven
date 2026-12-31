import bpy,bmesh,json,math,numpy as np
from pathlib import Path
from mathutils import Vector
P=Path(__file__).resolve().parents[1]
o=bpy.data.objects['Stage07_Continuous_Glove'];rig=bpy.data.objects['Stage07_AnatomicalHandRig'];scene=bpy.context.scene
errors=[];checks={}
# connected shell remains one manifold mesh; weighted vertices and pose deform actual geometry.
bm=bmesh.new();bm.from_mesh(o.data);seen=set();count=0
for v in bm.verts:
 if v in seen:continue
 count+=1;q=[v];seen.add(v)
 while q:
  x=q.pop()
  for e in x.link_edges:
   t=e.other_vert(x)
   if t not in seen:seen.add(t);q.append(t)
checks['connected_components']=count;checks['boundary_edges']=sum(e.is_boundary for e in bm.edges);checks['nonmanifold_edges']=sum(not e.is_manifold for e in bm.edges);bm.free()
allparts=[x for x in scene.objects if x.type=='MESH' and x.parent==rig]
checks['all_weights_normalized']=all(abs(sum(x.weight for x in v.groups)-1)<1e-4 for m in allparts for v in m.data.vertices);checks['maximum_influences']=max(len(v.groups) for m in allparts for v in m.data.vertices)
checks['bone_count']=len(rig.data.bones);checks['animation']=rig.animation_data.action.name
# actual evaluated vertex coordinates in both poses.
def evaluate(frame):
 scene.frame_set(frame);bpy.context.view_layer.update();dep=bpy.context.evaluated_depsgraph_get();ev=o.evaluated_get(dep);m=ev.to_mesh();a=np.array([list(v.co) for v in m.vertices]);ev.to_mesh_clear();return a
v0=evaluate(1);v1=evaluate(18);disp=np.linalg.norm(v1-v0,axis=1);edges=np.array([list(e.vertices) for e in o.data.edges]);l0=np.linalg.norm(v0[edges[:,0]]-v0[edges[:,1]],axis=1);l1=np.linalg.norm(v1[edges[:,0]]-v1[edges[:,1]],axis=1);rat=l1/np.maximum(l0,1e-7)
checks['max_vertex_deflection_m']=float(np.max(disp));checks['mean_vertex_deflection_m']=float(np.mean(disp));checks['p99_edge_stretch_ratio']=float(np.percentile(rat,99));checks['max_edge_stretch_ratio']=float(np.max(rat));checks['changed_vertices']=int(np.sum(disp>.002));checks['rig_index_middle_rotation_deg']=float(math.degrees(rig.pose.bones['Index_2'].rotation_euler.x))
for cond,label in [(count==1,'one joined hand'),(checks['boundary_edges']==0,'no open seams'),(checks['nonmanifold_edges']==0,'manifold'),(checks['all_weights_normalized'],'normalized weights'),(checks['maximum_influences']<=4,'max 4 weights'),(checks['bone_count']==17,'17 bones'),(checks['max_vertex_deflection_m']>.03,'real mesh deflection'),(checks['changed_vertices']>500,'many geometry vertices deflect')]:
 if not cond:errors.append(label)
checks['technical_failures']=errors
(P/'docs/stage07_hand_rig_qa.json').write_text(json.dumps(checks,indent=2));print('STAGE07_RIG_QA',json.dumps(checks),flush=True)
if errors:raise RuntimeError(', '.join(errors))
