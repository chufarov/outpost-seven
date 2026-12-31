"""Local enclosed-surface fit refinement of the scan-derived glove.
Runs over editable Stage07 .blend; keeps one connected topology and all weights.
Writes separate refined .blend and GLB; only accepted when true parity coverage improves.
"""
import bpy,bmesh,json,math,numpy as np
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
P=Path(__file__).resolve().parents[1];scene=bpy.context.scene;scene.frame_set(1)
o=bpy.data.objects['Stage07_Continuous_Glove'];rv=bpy.data.objects['FitReference_MakeHuman_right_hand'];rig=bpy.data.objects['Stage07_AnatomicalHandRig']
points=[v.co.copy() for v in rv.data.vertices if v.co.y>=-.030];faces=[tuple(p.vertices) for p in o.data.polygons];orig=[v.co.copy() for v in o.data.vertices];edges=[tuple(e.vertices) for e in o.data.edges]
# Three deterministic ray directions: majority vote avoids counting grazing hits
# at shared edges twice. Actual closed-mesh inside/outside test, not AABB estimate.
raydirs=[Vector((.29,.17,.94)).normalized(),Vector((-.38,.21,.9)).normalized(),Vector((.19,-.38,.9)).normalized()]
def bit(bvh,p,d):
 c=0;q=p.copy()
 for i in range(24):
  x,n,fi,dist=bvh.ray_cast(q,d,.65)
  if x is None:break
  c+=1;q=x+d*.000012
 return c%2

def measure(data):
 bvh=BVHTree.FromPolygons(data,faces,all_triangles=False);bad=[];near=[];vray=0
 for p in points:
  hit,n,fi,dist=bvh.find_nearest(p);ins=sum(bit(bvh,p,d) for d in raydirs)>=2
  if ins:near.append(float(dist))
  else:bad.append((p,hit,dist,fi))
  a=bvh.ray_cast(Vector((p.x,p.y,.20)),Vector((0,0,-1)),.40)[0];b=bvh.ray_cast(Vector((p.x,p.y,-.20)),Vector((0,0,1)),.40)[0]
  if a is not None and b is not None and b.z<=p.z<=a.z:vray+=1
 return bvh,bad,{'total':len(points),'parity_inside':len(points)-len(bad),'parity_fraction':(len(points)-len(bad))/len(points),'vertical_inside':vray,'vertical_fraction':vray/len(points),'median_nearest_clearance_m':float(np.median(near)) if near else None,'max_outside_distance_m':max([float(i[2]) for i in bad],default=0.)}
coords=[v.copy() for v in orig];bvh,bad,first=measure(coords);history=[first];best=coords;bestinfo=first
# Edge-neighbor relaxation can remove sharp contour kinks introduced by clipping
# to the skin ray surface; keep the best fit after each local outward correction.
neighbors=[[] for _ in coords]
for a,b in edges:neighbors[a].append(b);neighbors[b].append(a)
print('STAGE07_REFINE_BASE',json.dumps(first),flush=True)
# Smooth localized scan deformations. For each actual skin protrusion, push the
# nearest shell area by a compact Gaussian. Larger penetration receives a
# larger outward displacement, bounded to 3.2 mm each iteration. No uniform scale.
for iteration in range(7):
 if len(bad)==0:break
 tree=KDTree(len(coords))
 for i,v in enumerate(coords):tree.insert(v,i)
 tree.balance();acc=np.zeros((len(coords),3));sums=np.zeros(len(coords));peak=np.zeros(len(coords))
 for p,hit,dist,fi in bad:
  if hit is None or dist is None or dist>.035:continue
  d=p-hit
  if d.length<1e-8:continue
  d.normalize();amount=min(.0037,dist+.0018);rad=.015 if dist<.010 else .021
  for q,i,r in tree.find_range(hit,rad):
   fall=(1-r/rad)**2;acc[i]+=np.array(d)*amount*fall;sums[i]+=fall;peak[i]=max(peak[i],fall)
 changed=0
 for i in range(len(coords)):
  if sums[i]>1e-7:
   delta=Vector(acc[i]/sums[i]*peak[i]);coords[i]+=delta;changed+=1
 # slight neighbor relaxation on touched vertices reduces isolated scan spikes.
 old=[v.copy() for v in coords]
 for i in range(len(coords)):
  if sums[i]>1e-7 and neighbors[i]:
   avg=sum((old[j] for j in neighbors[i]),Vector())/len(neighbors[i]);coords[i]=old[i].lerp(avg,.15)
 bvh,bad,m=measure(coords);m['iteration']=iteration+1;m['vertices_displaced']=changed;history.append(m);print('STAGE07_REFINE',json.dumps(m),flush=True)
 if m['parity_inside']>bestinfo['parity_inside'] and m['vertical_inside']>=bestinfo['vertical_inside']-8:best=[v.copy() for v in coords];bestinfo=m
# Keep best measured fit, preserve source if no improvement.
if bestinfo['parity_inside']<=first['parity_inside']:raise RuntimeError('No verified fit improvement')
for v,co in zip(o.data.vertices,best):v.co=co
o.data.update()
# Remove tiny scanned-color islands and prevent jagged cloth/leather wrist panels.
me=o.data;adj=[set() for _ in me.polygons];owners={}
for p in me.polygons:
 for edge in p.edge_keys:
  if edge in owners:adj[p.index].add(owners[edge]);adj[owners[edge]].add(p.index)
  else:owners[edge]=p.index
for p in me.polygons:
 if p.center.y<-.020:p.material_index=0
for it in range(3):
 labels=[p.material_index for p in me.polygons]
 for p in me.polygons:
  if p.center.y<-.020:continue
  a=adj[p.index];vote=sum(labels[i]==1 for i in a)
  if len(a)>1 and vote==0:p.material_index=0
  elif len(a)>1 and vote==len(a):p.material_index=1
# Collapse connected material islands under 10 faces (dirt specks/brand color).
labels=[p.material_index for p in me.polygons];seen=set()
for start in range(len(labels)):
 if start in seen:continue
 q=[start];seen.add(start);comp=[];lab=labels[start]
 while q:
  i=q.pop();comp.append(i)
  for j in adj[i]:
   if j not in seen and labels[j]==lab:seen.add(j);q.append(j)
 if len(comp)<10:
  for i in comp:me.polygons[i].material_index=1-lab
initial=np.array([list(v) for v in orig]);final=np.array([list(v) for v in best]);edgeids=np.array(edges);l0=np.linalg.norm(initial[edgeids[:,0]]-initial[edgeids[:,1]],axis=1);l1=np.linalg.norm(final[edgeids[:,0]]-final[edgeids[:,1]],axis=1);ratio=l1/np.maximum(l0,1e-7)
result={'initial':first,'best':bestinfo,'history':history,'max_displacement_m':float(np.max(np.linalg.norm(final-initial,axis=1))),'p99_rest_edge_stretch':float(np.percentile(ratio,99)),'max_rest_edge_stretch':float(np.max(ratio))}
(P/'docs/stage07_hand_refinement.json').write_text(json.dumps(result,indent=2));print('STAGE07_REFINE_REPORT',json.dumps(result),flush=True)
# Never replace stable or initial model here. Separate file is inspected first.
bpy.context.preferences.filepaths.save_version=0;bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_RescueRightHand_Stage07_refined.blend'),compress=True)
bpy.ops.object.select_all(action='DESELECT');rig.select_set(True)
for ob in scene.objects:
 if ob.type=='MESH' and ob.parent==rig:ob.select_set(True)
bpy.context.view_layer.objects.active=rig
bpy.ops.export_scene.gltf(filepath=str(P/'art_source/winter_right_view_stage07_refined.glb'),export_format='GLB',use_selection=True,export_skins=True,export_animations=True,export_materials='EXPORT',export_image_format='AUTO')
print('STAGE07_REFINE_EXPORT_OK',flush=True)
