import bpy,bmesh,json,math,numpy as np
from pathlib import Path
P=Path(__file__).resolve().parents[1]
g=bpy.data.objects['Stage09_Glove_Continuous'];sleeve=bpy.data.objects['Stage09_Sleeve_Continuous'];upper=bpy.data.objects['Stage09_Sleeve_UpperArm'];rig=bpy.data.objects['Stage07_AnatomicalHandRig'];scene=bpy.context.scene
checks={};errors=[]
bm=bmesh.new();bm.from_mesh(g.data);seen=set();count=0
for v in bm.verts:
 if v in seen:continue
 count+=1;q=[v];seen.add(v)
 while q:
  x=q.pop()
  for e in x.link_edges:
   t=e.other_vert(x)
   if t not in seen:seen.add(t);q.append(t)
checks['components']=count;checks['boundary_edges']=sum(e.is_boundary for e in bm.edges);checks['nonmanifold_edges']=sum(not e.is_manifold for e in bm.edges);bm.free()
parts=[o for o in scene.objects if o.type=='MESH' and o.parent==rig]
checks['all_weights_normalized']=all(abs(sum(x.weight for x in v.groups)-1)<1e-4 for m in parts for v in m.data.vertices)
checks['maximum_influences']=max(sum(x.weight>1e-6 for x in v.groups) for m in parts for v in m.data.vertices)
checks['bone_count']=len(rig.data.bones)
def evaluate(obj):
 dep=bpy.context.evaluated_depsgraph_get();ev=obj.evaluated_get(dep);m=ev.to_mesh();a=np.array([list(v.co) for v in m.vertices]);ev.to_mesh_clear();return a
edges=np.array([list(e.vertices) for e in g.data.edges]);result={}
for name in ['RescueGrip','HandlebarGrip','MugGrip','RadioGrip','ElbowFlex']:
 rig.animation_data.action=bpy.data.actions[name];scene.frame_set(1);bpy.context.view_layer.update()
 v0=evaluate(g);l0=np.linalg.norm(v0[edges[:,0]]-v0[edges[:,1]],axis=1)
 max_p99=0;max_gap=0;max_disp=0;min_ratio=1
 for frame in [1,9,18,27,36]:
  scene.frame_set(frame);bpy.context.view_layer.update();v=evaluate(g);a=evaluate(sleeve);b=evaluate(upper)
  disp=np.linalg.norm(v-v0,axis=1);max_disp=max(max_disp,float(disp.max()))
  l=np.linalg.norm(v[edges[:,0]]-v[edges[:,1]],axis=1);rat=l/np.maximum(l0,1e-7)
  max_p99=max(max_p99,float(np.percentile(rat,99)));min_ratio=min(min_ratio,float(np.percentile(rat,1)))
  gap=np.linalg.norm(a[:48]-b[:48],axis=1);max_gap=max(max_gap,float(gap.max()))
 result[name]={'p99_edge_stretch_max':max_p99,'p01_edge_ratio_min':min_ratio,'max_moved_vertex_m':max_disp,'max_elbow_join_gap_m':max_gap}
checks['poses']=result
for cond,label in [(count==1,'one joined shell'),(checks['boundary_edges']==0,'no open glove edges'),(checks['nonmanifold_edges']==0,'manifold glove'),(checks['all_weights_normalized'],'normalized weights'),(checks['maximum_influences']<=4,'max 4 weights'),(checks['bone_count']==18,'18 anatomy bones'),(all(x['max_moved_vertex_m']>.03 for x in result.values()),'actual mesh motion in all five actions'),(all(x['max_elbow_join_gap_m']<.002 for x in result.values()),'elbow joint matched at 25 measured poses')]:
 if not cond:errors.append(label)
checks['technical_failures']=errors
(P/'docs/stage09_hand_rig_qa.json').write_text(json.dumps(checks,indent=2));print('STAGE09_RIG_QA',json.dumps(checks),flush=True)
if errors:raise RuntimeError(', '.join(errors))
