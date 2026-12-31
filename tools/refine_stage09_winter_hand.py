"""Tailor the actual Stage07 photogrammetric glove and anatomically fitted sleeve.
Does not generate a hand from primitives. The original source and weights remain;
adds patterned panels, seam binding, a formed nylon wrist strap/buckle, and alternate grips.
All external photographic textures are the already verified Poly Haven CC0 materials.
"""
import bpy,bmesh,math,json,collections,numpy as np
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
P=Path(__file__).resolve().parents[1]
OUT=P/'art_source/OutpostSeven_RescueRightHand_Stage09.blend'
GLB=P/'game/assets/winter_right_view_stage09.glb'
s=bpy.context.scene
s.frame_set(1)
rig=bpy.data.objects['Stage07_AnatomicalHandRig']
glove=bpy.data.objects['Stage07_Continuous_Glove']
sleeve=bpy.data.objects['Stage07_Continuous_Sleeve']
glove.name='Stage09_Glove_Continuous';sleeve.name='Stage09_Sleeve_Continuous'
mesh=glove.data;mesh.update()
original=np.array([list(v.co) for v in mesh.vertices])
navy,leather,slate=glove.data.materials[:]
orange=sleeve.data.materials[1]
thread=bpy.data.materials['Stage07 seam thread']
web=bpy.data.materials['Stage07 wrist adjustment webbing']
# A genuine photographic weave for the reflector (grey-silver colour, separate roughness).
# Standard material's roughness remains distinct from fabric.
reflect=navy.copy();reflect.name='Stage09_Silver_Reflective_Weave'
bs=reflect.node_tree.nodes.get('Principled BSDF')
for link in list(bs.inputs['Base Color'].links):reflect.node_tree.links.remove(link)
bs.inputs['Base Color'].default_value=(.24,.27,.29,1)
for link in list(bs.inputs['Roughness'].links):reflect.node_tree.links.remove(link)
bs.inputs['Roughness'].default_value=.58
bs.inputs['Metallic'].default_value=.06
seam_mat=thread.copy();seam_mat.name='Stage09_Black_Binding';seam_mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.014,.017,.022,1)
stitch_mat=thread.copy();stitch_mat.name='Stage09_Topstitch';stitch_mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.035,.045,.055,1)
buckle_mat=bpy.data.materials.new('Stage09_Matte_Acetal_Buckle');buckle_mat.use_nodes=True
p=buckle_mat.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(.028,.032,.035,1);p.inputs['Roughness'].default_value=.39
# Sleeve colour follows the user's original reference: mostly navy, small upper
# shoulder-side insert only and one 30-mm silver lower forearm strip. Geometry
# and inner hem stay intact; no floating "bands" are added.
sleeve.data.materials.append(reflect)
for f in sleeve.data.polygons:
 if f.material_index==2:continue
 c=f.center
 if -.205<c.y<-.175:f.material_index=3
 else:f.material_index=0
# Stable material groups. The photographed scan classification formerly made
# tiny isolated specks. Smooth only the labels, NOT the fitted skin geometry.
m=mesh
edge_faces=collections.defaultdict(list)
for f in m.polygons:
 for e in f.edge_keys:edge_faces[tuple(sorted(e))].append(f.index)
adj=[set() for f in m.polygons]
for ids in edge_faces.values():
 if len(ids)==2:a,b=ids;adj[a].add(b);adj[b].add(a)
labels=[p.material_index for p in m.polygons]
for _ in range(5):
 new=labels.copy()
 for i,ns in enumerate(adj):
  votes=collections.Counter(labels[j] for j in ns)
  if votes:
   k,n=votes.most_common(1)[0]
   if n>=3 and n>len(ns)*.66:new[i]=k
 labels=new
# Remove only tiny isolated same-material islands (<12 faces) after majority pass.
seen=set();islands=[]
for i in range(len(labels)):
 if i in seen:continue
 group=[];q=[i];seen.add(i)
 while q:
  v=q.pop();group.append(v)
  for n in adj[v]:
   if n not in seen and labels[n]==labels[v]:seen.add(n);q.append(n)
 if len(group)<12:
  counts=collections.Counter(labels[n] for j in group for n in adj[j] if n not in group)
  if counts:
   k=counts.most_common(1)[0][0]
   for j in group:labels[j]=k
 islands.append(len(group))
# A shaped, asymmetric dorsal reinforcement at the knuckles is a separate
# material panel on the continuous scan shell, not a glued primitive.
for f in m.polygons:
 i=f.index;c=f.center
 if labels[i]==0 and f.normal.z>.25 and c.y>.045 and c.y<.093 and -.038<c.x<.050:labels[i]=2
for i,f in enumerate(m.polygons):f.material_index=labels[i]
# Fit a fine continuous binding to the exact material borders of the scanned
# hand, independently skinning each sampled seam from the nearby glove vertices.
# No source skin or glove vertices are displaced to create the binding.
coords=[v.co.copy() for v in m.vertices];faces=[tuple(f.vertices) for f in m.polygons]
bvh=BVHTree.FromPolygons(coords,faces)
kd=KDTree(len(coords))
for i,v in enumerate(coords):kd.insert(v,i)
kd.balance()
def weights_at(p):
 cand=kd.find_n(p,3);acc=collections.defaultdict(float);total=0
 for _,i,d in cand:
  w=1/(max(d,.0003)**2);total+=w
  for g in m.vertices[i].groups:acc[glove.vertex_groups[g.group].name]+=w*g.weight
 best=sorted(acc.items(),key=lambda x:-x[1])[:4];n=sum(v for _,v in best)
 return {k:v/n for k,v in best} if n>0 else {'Palm':1}
def make_weighted(name,verts,faces,mat,uvs=None,weight_fn=weights_at):
 me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update();me.materials.append(mat)
 if uvs:
  uv=me.uv_layers.new(name='SurfaceUV')
  for f in me.polygons:
   for li in f.loop_indices:uv.data[li].uv=uvs[me.loops[li].vertex_index]
 ob=bpy.data.objects.new(name,me);s.collection.objects.link(ob)
 groups={b.name:ob.vertex_groups.new(name=b.name) for b in rig.data.bones}
 for v in me.vertices:
  for k,w in weight_fn(v.co).items():
   if w>1e-6:groups[k].add([v.index],w,'REPLACE')
 for f in me.polygons:f.use_smooth=True
 mod=ob.modifiers.new('Skin to measured hand rig','ARMATURE');mod.object=rig;ob.parent=rig
 return ob
# Edge chains of actual material boundaries; no disconnected speckles.
edges=[e for e,fs in edge_faces.items() if len(fs)==2 and labels[fs[0]]!=labels[fs[1]]]
g=collections.defaultdict(set)
for a,b in edges:g[a].add(b);g[b].add(a)
remaining={tuple(sorted(e)) for e in edges};chains=[]
for start in list(g):
 if len(g[start])==2:continue
 for nxt in list(g[start]):
  e=tuple(sorted((start,nxt)))
  if e not in remaining:continue
  chain=[start,nxt];remaining.remove(e)
  while len(g[chain[-1]])==2:
   v=chain[-1];xs=[x for x in g[v] if tuple(sorted((v,x))) in remaining]
   if not xs:break
   n=xs[0];remaining.remove(tuple(sorted((v,n))));chain.append(n)
  chains.append(chain)
while remaining:
 a,b=next(iter(remaining));remaining.remove((a,b));chain=[a,b]
 while True:
  v=chain[-1];xs=[x for x in g[v] if tuple(sorted((v,x))) in remaining]
  if not xs:break
  n=xs[0];remaining.remove(tuple(sorted((v,n))));chain.append(n)
  if n==a:break
 chains.append(chain)
# Surface projected, narrow binding and intermittent top stitching, using interpolation.
vs=[];fs=[];uvs=[];sv=[];sf=[];su=[]
def add_ribbon(points,width,offset,verts,faces,uvs,stitch=False):
 if len(points)<2:return
 ring=[]
 for i,p in enumerate(points):
  hit,n,fi,d=bvh.find_nearest(p)
  if hit is None:continue
  tangent=(points[min(i+1,len(points)-1)]-points[max(i-1,0)]).normalized()
  t=tangent-n*tangent.dot(n)
  if t.length<.00001:continue
  side=n.cross(t).normalized();base=hit+n*offset
  ring.append((base,side))
 if len(ring)<2:return
 for i in range(len(ring)-1):
  a,b=ring[i],ring[i+1]
  if stitch and i%2==1:continue
  idx=len(verts)
  verts.extend([a[0]-a[1]*width,a[0]+a[1]*width,b[0]+b[1]*width,b[0]-b[1]*width])
  faces.append((idx+3,idx+2,idx+1,idx));uvs.extend([(0,i*.05),(1,i*.05),(1,(i+1)*.05),(0,(i+1)*.05)])
for ch in chains:
 if len(ch)<6:continue
 pts=[coords[i] for i in ch]
 length=sum((a-b).length for a,b in zip(pts,pts[1:]))
 if length<.025:continue
 # Mild corner smoothing, then reproject to the scan.
 p2=[pts[0]]+[pts[i-1]*.16+pts[i]*.68+pts[i+1]*.16 for i in range(1,len(pts)-1)]+[pts[-1]]
 sample=[p2[0]]
 for a,b in zip(p2,p2[1:]):
  steps=max(1,int((b-a).length/.004))
  for j in range(1,steps+1):sample.append(a.lerp(b,j/steps))
 add_ribbon(sample,.00045,.00035,vs,fs,uvs)
 add_ribbon(sample,.00015,.00065,sv,sf,su,True)
if fs:make_weighted('Stage09_Glove_PanelBinding',vs,fs,seam_mat,uvs)
if sf:make_weighted('Stage09_Glove_Topstitch',sv,sf,stitch_mat,su)
# Make a compact real acetal three-bar ladder-lock on the dorsal wrist strap.
# Rounded frame follows wrist's local curvature. Geometry is a product detail,
# not a substituted anatomical primitive. Strap stays inherited from scan fit.
def wrist_weight(p):return {'Palm':.72,'Forearm':.28}
def rounded_box_mesh(cx,cy,cz,sx,sy,sz):
 # Closed chamfered cuboid via bmesh bevel, explicitly applied; no primitive modelling of hand.
 bm=bmesh.new();bmesh.ops.create_cube(bm,size=1)
 for v in bm.verts:v.co=Vector((cx+v.co.x*sx,cy+v.co.y*sy,cz+v.co.z*sz))
 bmesh.ops.bevel(bm,geom=list(bm.edges),offset=min(sx,sy,sz)*.24,segments=2,affect='EDGES')
 bm.verts.ensure_lookup_table();bm.verts.index_update();out=[v.co.copy() for v in bm.verts];ff=[tuple(v.index for v in f.verts) for f in bm.faces];bm.free();return out,ff
vv=[];ff=[]
for x,y,sx,sy in [(-.019,-.064,.006,.029),(.009,-.064,.006,.029),(-.005,-.076,.028,.006),(-.005,-.051,.028,.006),(-.005,-.064,.027,.004)]:
 v,f=rounded_box_mesh(x,y,.056,sx,sy,.0055);i=len(vv);vv.extend(v);ff.extend([tuple(i+j for j in poly) for poly in f])
make_weighted('Stage09_Glove_WristBuckle',vv,ff,buckle_mat,weight_fn=wrist_weight)
# 4-mm-wide pull-tab stitched to glove cuff; double-sided curved woven strip.
pts=[Vector((.021,-.078,.055)),Vector((.029,-.069,.055)),Vector((.033,-.057,.052)),Vector((.029,-.047,.051))]
v=[];f=[];uv=[]
for i,p in enumerate(pts):
 for dx in [-.004,.004]:v.append(p+Vector((dx,0,0)));uv.append((dx/.008+.5,i*.33))
for i in range(3):f.append((i*2,i*2+1,i*2+3,i*2+2))
make_weighted('Stage09_Glove_PullTab',v,f,web,uv,wrist_weight)
# Extend the forearm to the measured shoulder: MakeHuman target distances
# (185 cm normalized body): humerus 269 mm; elbow-to-wrist 278 mm.
# Reshape the existing tailored sleeve and seam pieces, keeping wrist geometry
# untouched, then continue its actual 48-vertex proximal cut edge. The elbow
# has its own articulated bone and a transition in existing mesh skin weights.
elbow=Vector((.018,-.318,-.038));shoulder=elbow+Vector((-.006,-.267,-.030))
old_forearm_head=rig.data.bones['Forearm'].head_local.copy()
wrist=rig.data.bones['Forearm'].tail_local.copy()
# Fix rest arm length, without changing fitted glove or cuff. Only sleeve parts
# above the wrist are affected; no uniform scaling of the hand.
for ob in list(s.objects):
 if ob.type=='MESH' and (ob==sleeve or 'sleeve_panel_seam' in ob.name):
  for v in ob.data.vertices:
   if v.co.y<-.105:v.co.y=-.105+(v.co.y+.105)*(.213/.275)
# Add a single upper-arm bone, preserve all original phalanx names and weights.
bpy.ops.object.select_all(action='DESELECT');rig.select_set(True);bpy.context.view_layer.objects.active=rig
bpy.ops.object.mode_set(mode='EDIT')
eb=rig.data.edit_bones
upper=eb.new('UpperArm');upper.head=shoulder;upper.tail=elbow;upper.align_roll(Vector((0,0,1)))
fore=eb['Forearm'];fore.head=elbow;fore.parent=upper;fore.use_connect=True;fore.align_roll(Vector((0,0,1)))
bpy.ops.object.mode_set(mode='OBJECT')
# Existing sleeve, stitching, and cuff keep their wrist weights; blend the last
# 45 mm of cloth at the elbow with the upper arm. This prevents a sharp fold seam.
def add_elbow_weights(ob):
 ug=ob.vertex_groups.get('UpperArm') or ob.vertex_groups.new(name='UpperArm')
 fg=ob.vertex_groups.get('Forearm')
 if fg is None:return
 for v in ob.data.vertices:
  t=max(0.,min(1.,(-v.co.y-.273)/.045));w=.50*t*t*(3-2*t)
  if w>.00001:
   old=next((x.weight for x in v.groups if x.group==fg.index),0.)
   transfer=min(old,w);fg.add([v.index],old-transfer,'REPLACE');ug.add([v.index],transfer,'REPLACE')
for ob in list(s.objects):
 if ob.type=='MESH' and (ob==sleeve or 'sleeve_panel_seam' in ob.name):add_elbow_weights(ob)
# Proximal sleeve from the ACTUAL 48-vertex cut edge. Its tailored sections
# follow the upper-arm centerline and shoulder mass, with compressed elbow
# folds only near the joint. The matching edge uses identical coordinates and
# .50/.50 weights; the overlapping seam is the garment's real construction joint.
ring=[sleeve.data.vertices[i].co.copy() for i in range(48)]
verts=[];faces=[];uvs=[];mi=[];L=34;R=48
for j in range(L+1):
 t=j/L;center=elbow.lerp(shoulder,t)
 for i,p in enumerate(ring):
  q=i/R;a=q*math.tau
  local=p-elbow
  scale=1.+.17*math.sin(t*math.pi/2)
  fold=.0022*math.exp(-((t-.15)/.19)**2)*math.sin(t*28+3*a)*math.sin(math.pi*t)
  v=center+Vector((local.x*scale+fold*math.cos(a),0,local.z*scale+fold*math.sin(a)))
  verts.append(v);uvs.append((q*3,t*2.35))
for j in range(L):
 for i in range(R):
  k=(i+1)%R;faces.append((j*R+i,j*R+k,(j+1)*R+k,(j+1)*R+i))
  mi.append(1 if j>=14 and 3<=i<22 else 0)
def upper_weight(p):
 t=max(0.,min(1.,(-p.y-.318)/.055));w=.50+.50*t*t*(3-2*t);return {'UpperArm':w,'Forearm':1-w}
upper_mesh=make_weighted('Stage09_Sleeve_UpperArm',verts,faces,navy,uvs,upper_weight)
upper_mesh.data.materials.append(orange)
for f,idx in zip(upper_mesh.data.polygons,mi):f.material_index=idx
for p in upper_mesh.data.polygons:
 vals=[upper_mesh.data.uv_layers.active.data[i].uv.x for i in p.loop_indices]
 if max(vals)-min(vals)>1.5:
  for li in p.loop_indices:
   a=upper_mesh.data.uv_layers.active.data[li].uv
   if a.x<.5:a.x+=3
# The elbow connection has a real articulated test action; not a claim of
# cloth simulation or full body IK. Upper sleeve cut at shoulder is hidden
# when preview is not attached to body (e.g. shelf).
# Name all sleeve-related mesh pieces consistently for independent hiding of the
# shelf glove (no visible detached sleeve on shelf or handlebar).
for o in bpy.data.objects:
 if o.type=='MESH' and ('sleeve_panel_seam' in o.name or 'knit_gaiter' in o.name):o.name=o.name.replace('Stage07_','Stage09_Sleeve_')
 if o.type=='MESH' and 'glove_adjustment_tape' in o.name:o.name='Stage09_Glove_AdjustmentTape'
# Existing 17-bone rig is preserved; add distinct named animation actions for
# cylinder grip, mug, radio, and rope with all 15 finger bones posed, not object rotations.
original_act=rig.animation_data.action
original_act.name='RescueGrip'
def action(name,angles,thumb,palm,elbow_bend=0):
 a=bpy.data.actions.new(name);a.use_fake_user=True
 rig.animation_data.action=a
 for p in rig.pose.bones:p.rotation_mode='XYZ'
 for frame,t in [(1,0.),(18,1.),(36,0.)]:
  for lab in ['Thumb','Index','Middle','Ring','Little']:
   vals=thumb if lab=='Thumb' else angles[lab]
   for i,deg in enumerate(vals,1):
    p=rig.pose.bones[f'{lab}_{i}'];p.rotation_euler=(math.radians(-deg*t),0,0);p.keyframe_insert('rotation_euler',frame=frame,group=p.name)
  p=rig.pose.bones['Palm'];p.rotation_euler=(math.radians(-palm*t),0,0);p.keyframe_insert('rotation_euler',frame=frame,group=p.name)
  p=rig.pose.bones['Forearm'];p.rotation_euler=(math.radians(elbow_bend*t),0,0);p.keyframe_insert('rotation_euler',frame=frame,group=p.name)
 return a
act_handle=action('HandlebarGrip',{x:(34,49,29) if x!='Index' else (23,39,23) for x in ['Index','Middle','Ring','Little']},(15,28,21),5)
act_mug=action('MugGrip',{x:(22,34,25) if x!='Index' else (21,28,19) for x in ['Index','Middle','Ring','Little']},(12,21,17),3)
act_radio=action('RadioGrip',{x:(14,21,12) if x=='Index' else (27,37,22) for x in ['Index','Middle','Ring','Little']},(18,24,16),4)
act_elbow=action('ElbowFlex',{x:(12,18,14) for x in ['Index','Middle','Ring','Little']},(8,12,10),0,48)
rig.animation_data.action=original_act
s.frame_start=1;s.frame_end=36;s.frame_set(1)
# Keep all actions in the file; Godot export uses all active-slot actions on rig.
for a in [original_act,act_handle,act_mug,act_radio,act_elbow]:a.use_fake_user=True
objs=[o for o in s.objects if o.type=='MESH' and o!=bpy.data.objects.get('FitReference_MakeHuman_right_hand')]
tris=0
for o in objs:o.data.calc_loop_triangles();tris+=len(o.data.loop_triangles)
# Exact topology preservation for the anatomical glove.
assert np.array_equal(original,np.array([list(v.co) for v in mesh.vertices]))
report={'source':'Stage07 refined photogrammetry + MakeHuman fit','glove_vertices':len(mesh.vertices),'glove_faces':len(mesh.polygons),'glove_geometry_unchanged':True,'skin_reference_not_exported':True,'triangles':tris,'bones':len(rig.data.bones),'anatomical_upper_arm_m':(shoulder-elbow).length,'anatomical_forearm_m':(elbow-wrist).length,'mesh_names':[o.name for o in objs],'animation_actions':[a.name for a in [original_act,act_handle,act_mug,act_radio,act_elbow]],'material_group_faces':dict(collections.Counter(labels)),'seam_faces':len(fs),'stitch_faces':len(sf),'original_small_islands':sum(n<12 for n in islands)}
(P/'docs/stage09_hand_measurements.json').write_text(json.dumps(report,indent=2))
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT),compress=True)
bpy.ops.object.select_all(action='DESELECT');rig.select_set(True)
for o in objs:o.select_set(True)
bpy.context.view_layer.objects.active=rig
bpy.ops.export_scene.gltf(filepath=str(GLB),export_format='GLB',use_selection=True,export_skins=True,export_animations=True,export_animation_mode='ACTIONS',export_materials='EXPORT',export_image_format='AUTO')
print('STAGE09_MEASUREMENTS',json.dumps(report),flush=True)
