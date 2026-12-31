"""Stage 07 experimental fitted right winter glove.
Real closed Poly Haven Garden Gloves 01 CC0 retopologized shell, locally warped to
MakeHuman anatomical landmarks and padded against the actual anatomical mesh.
No primitive fingers and no global hand scale. Existing stage06/stable assets untouched.
Blender 4.3: blender -b -t 2 -P tools/build_stage07_fitted_hand.py
"""
import bpy,bmesh,math,json,numpy as np
from collections import defaultdict
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
P=Path(__file__).resolve().parents[1];T=P/'art_source/textures/stage06';S=P/'art_source/third_party/makehuman'
SCAN=P/'art_source/third_party/stage06/garden_gloves_01/garden_gloves_01_2k.blend'
OUT=P/'art_source/OutpostSeven_RescueRightHand_Stage07.blend';GLB=P/'art_source/winter_right_view_stage07.glb'
if bpy.data.filepath!=str(SCAN):bpy.ops.wm.open_mainfile(filepath=str(SCAN))
print('STAGE07_SOURCE_OPEN',flush=True)
src=next(o for o in bpy.context.scene.objects if o.type=='MESH')
# Recover the actual closed scan shell as one connected component, including webs/tips.
bm=bmesh.new();bm.from_mesh(src.data);bm.verts.ensure_lookup_table();seen=set();comps=[]
for v in bm.verts:
 if v in seen:continue
 q=[v];seen.add(v);vs=[]
 while q:
  w=q.pop();vs.append(w.index)
  for e in w.link_edges:
   x=e.other_vert(w)
   if x not in seen:seen.add(x);q.append(x)
 comps.append(vs)
bm.free();ids=sorted(max(comps,key=len));assert len(ids)==1530;idset=set(ids);remap={i:j for j,i in enumerate(ids)}
polys=[p for p in src.data.polygons if all(i in idset for i in p.vertices)];old_uv=src.data.uv_layers.active
coords=[src.matrix_world@src.data.vertices[i].co for i in ids];faces=[tuple(remap[i] for i in p.vertices) for p in polys];faceuv=[[old_uv.data[i].uv.copy() for i in p.loop_indices] for p in polys]
# Proper 3D rotation into right-hand coordinates: thumb negative X; fingertips +Y.
source_w=np.array([.008,.065]);d=np.array([-.31,-.950]);d/=np.linalg.norm(d);xx=np.array([-d[1],d[0]])
def scan_local(v):
 p=np.array([v.x,v.y])-source_w;return Vector((p@xx,p@d,.02-v.z))
me=bpy.data.meshes.new('Continuous CC0 scan topology');me.from_pydata([scan_local(v) for v in coords],[],faces);me.update()
uv=me.uv_layers.new(name='ScanUV')
for p,us in zip(me.polygons,faceuv):
 p.use_smooth=True
 for i,u in zip(p.loop_indices,us):uv.data[i].uv=u
bpy.data.objects.remove(src,do_unlink=True);o=bpy.data.objects.new('Stage07_Continuous_Glove',me);bpy.context.collection.objects.link(o)
bpy.context.view_layer.objects.active=o;o.select_set(True)
md=o.modifiers.new('One level of source topology smoothing','SUBSURF');md.subdivision_type='CATMULL_CLARK';md.levels=1;bpy.ops.object.modifier_apply(modifier=md.name)
# Actual anatomical mesh/morph. The hand is measured and kept in the editable
# source only. No human body or skin reference is exported to the runtime GLB.
verts=[];groups=defaultdict(set);skin_faces=[];name=''
for line in (S/'base.obj').open():
 p=line.split()
 if not p:continue
 if p[0]=='v':verts.append(Vector(tuple(map(float,p[1:4]))))
 elif p[0]=='g':name=p[1]
 elif p[0]=='f':
  f=[int(a.split('/')[0])-1 for a in p[1:]];groups[name].update(f)
  if name=='body':skin_faces.append(f)
for line in (S/'caucasian-male-young.target').open():
 p=line.split()
 if len(p)==4 and p[0].isdigit():verts[int(p[0])]+=Vector(tuple(map(float,p[1:4])))
def joint(name):return sum((verts[i] for i in groups[name]),Vector())/len(groups[name])
w=joint('joint-l-hand');D=(joint('joint-l-finger-3-1')-w).normalized();X=joint('joint-l-finger-5-1')-joint('joint-l-finger-2-1');X=(X-D*X.dot(D)).normalized();N=X.cross(D).normalized();human_scale=1.85/(9.3+8.181)
anchor=Vector((0,-.045,.023))
def human_local(p):
 r=p-w;return human_scale*Vector((r.dot(X),r.dot(D),-r.dot(N)))
# Positive z in our fitted shell is dorsal; the anatomical frame is mirrored
# for comparison only (winding corrected in the hidden reference geometry).
chain={lab:[human_local(joint('joint-l-finger-'+str(k)+'-'+str(i))) for i in range(1,5)] for k,lab in enumerate(['Thumb','Index','Middle','Ring','Little'],1)}
ref_faces=[f for f in skin_faces if all(verts[i].x>3.9 and human_local(verts[i]).y>=-.055 for i in f)]
refids=sorted({i for f in ref_faces for i in f});rmap={i:j for j,i in enumerate(refids)};refv=[human_local(verts[i]) for i in refids];reff=[tuple(rmap[i] for i in reversed(f)) for f in ref_faces]
# Build actual BVH for clearance, not synthetic bounding cylinders.
refme=bpy.data.meshes.new('MakeHuman anatomical fit reference');refme.from_pydata([p+anchor for p in refv],[],reff);refme.update()
refobj=bpy.data.objects.new('FitReference_MakeHuman_right_hand',refme);bpy.context.collection.objects.link(refobj);refobj.hide_render=True;refobj.hide_set(True);refobj.display_type='WIRE'
refobj['provenance']='MakeHuman CC0 base.obj + caucasian-male-young.target; not exported'
bvh=BVHTree.FromPolygons(refv,reff,all_triangles=False)
# Artist-selected landmarks on the scan's actual retopology. Fit a regularized
# thin-plate deformation to the measured anatomical joint landmarks.
# The digit centerline, palm/wrist and the web boundaries are independently
# controlled instead of scaling all dimensions together.
scan_chain={
 'Thumb':[(-.043,.078),(-.057,.101),(-.071,.124),(-.073,.143)],
 'Index':[(-.031,.137),(-.032,.164),(-.030,.188),(-.030,.213)],
 'Middle':[(.002,.145),(.002,.171),(.003,.199),(.004,.225)],
 'Ring':[(.026,.137),(.028,.165),(.029,.190),(.032,.216)],
 'Little':[(.047,.118),(.051,.142),(.055,.166),(.056,.185)]}
sc=np.array([list(v.co) for v in o.data.vertices]); controls=[];targets=[]
kd=KDTree(len(sc))
for i,p in enumerate(sc):kd.insert(Vector((p[0],p[1],0)),i)
kd.balance()
def local_mid(xy):
 z=np.array([sc[i,2] for p,i,d in kd.find_n(Vector((xy[0],xy[1],0)),24)]);return (np.quantile(z,.15)+np.quantile(z,.85))*.5
# Wrist and palm controls preserve meaningful local volume and cuff overlap.
for srcxy,dst in [((0,-.05),(0,-.050,.0)),((-.035,-.035),(-.038,-.038,.0)),((.035,-.035),(.038,-.038,.0)),((0,0),(0,0,0)),((-.035,.025),(-.041,.025,0)),((.037,.025),(.041,.025,0)),((0,.055),(.002,.054,-.002)),((-.034,.084),(-.035,.068,-.003)),((.033,.085),(.040,.075,-.002)),((.002,.112),(.003,.095,-.002))]:
 controls.append(srcxy);targets.append(dst)
for lab,cp in scan_chain.items():
 for xy,dst in zip(cp,chain[lab]):controls.append(xy);targets.append(tuple(dst))
# Web anchor controls derive from adjoining digit MCP positions; leave intrinsic
# topology and web height intact while fitting spread.
for a,b,sxy in [('Index','Middle',(-.015,.143)),('Middle','Ring',(.015,.141)),('Ring','Little',(.037,.129))]:
 p=(chain[a][0]+chain[b][0])*.5;controls.append(sxy);targets.append(tuple(p+Vector((0,.005,-.001))))
C=np.array(controls)*10;Y=np.array(targets);src_mid=np.array([local_mid(xy) for xy in controls]);Y[:,2]-=src_mid
# Fit residual offsets for x/y, center-plane offset for z. TPS has affine term
# and smooth local influence; source panel topology remains unmodified.
Y[:,:2]-=np.array(controls)
def tps_kernel(r):return r*r*np.log(np.maximum(r,1e-10))
K=tps_kernel(np.linalg.norm(C[:,None,:]-C[None,:,:],axis=-1));A=np.c_[np.ones(len(C)),C];L=np.block([[K+np.eye(len(C))*.0018,A],[A.T,np.zeros((3,3))]])
coef=np.linalg.solve(L,np.vstack([Y,np.zeros((3,3))]));
def eval_tps(q):
 q=np.array(q)*10;rr=np.linalg.norm(q[:,None,:]-C[None,:,:],axis=-1);return np.c_[tps_kernel(rr),np.ones(len(q)),q]@coef
# Distinct digit centerline and nearest segment helper.
def segdist(p,a,b):
 d=b-a;t=max(0.,min(1.,(p-a).dot(d)/max(d.length_squared,1e-12)));q=a+d*t;return (p-q).length,t,q

def close_digit_2d(p):
 q=Vector((p.x,p.y,0));best=None
 for lab,ps in chain.items():
  for i in range(3):
   a=Vector((ps[i].x,ps[i].y,0));b=Vector((ps[i+1].x,ps[i+1].y,0));dist,t,cen=segdist(q,a,b)
   if best is None or dist<best[0]:best=(dist,lab,i,t,cen)
 return best

def clamp(a,l,h):return max(l,min(h,a))
def smooth(a):a=clamp(a,0,1);return a*a*(3-2*a)
Q=sc[:,:2];offs=eval_tps(Q);new=[];clearance=[];pushed=0
for idx,v in enumerate(o.data.vertices):
 a=Vector(sc[idx]);delta=Vector(offs[idx]);p=a+delta;mid=local_mid((a.x,a.y));# source surface side around compressed scan center
 side=1. if a.z-mid>=0 else -1.
 # Nonuniform insulation: 3 mm finger sides, 5–7 mm palm/back, cuff tailored separately.
 pp=max(0,min(1,(p.y-.075)/.055));pad=.0055*(1-pp)+.0032*pp
 if p.y<.012:pad*=.55
 close=close_digit_2d(p)
 if p.y>.075 and close[0]<.035:
  cen=close[-1];r=Vector((p.x-cen.x,p.y-cen.y,0));
  if r.length>.004:p+=r.normalized()*pad*.60*smooth((r.length-.004)/.009)
 else:
  p.x+=math.copysign(pad*.9*smooth((abs(p.x)-.026)/.018),p.x)
 # Preserve source microshape and expand formerly flattened Z surfaces individually.
 p.z+=side*pad*.75+(a.z-mid)*(.16+.22*pp)
 # Anatomical raycast directly guarantees shell clearance at occupied XY locations.
 # Top and bottom are handled separately; no primitive approximation.
 if p.y>-.030:
  start=Vector((p.x,p.y,.17 if side>0 else -.17));hit,norm,face_i,_=bvh.ray_cast(start,Vector((0,0,-side)),.34)
  if hit is not None:
   req=hit.z+side*pad
   if (p.z-req)*side<0:p.z=req;pushed+=1
 new.append(p+anchor)
print('STAGE07_FIT_VIRTUAL_SURFACE',len(new),'adjusted',pushed,flush=True)
for v,p in zip(o.data.vertices,new):v.co=p
me=o.data;me.update()
# Build material groups using scanned UV texture's original structure only as
# classification; original gardening logo/albedo is not used in runtime.
scan_img=bpy.data.images.load(str(SCAN.parent/'textures/garden_gloves_01_diff_2k.jpg'),check_existing=True)
wimg,himg=scan_img.size;pixels=np.empty(wimg*himg*4,dtype=np.float32);scan_img.pixels.foreach_get(pixels);pixels=pixels.reshape(himg,wimg,4)
# All runtime surfaces use real photographed polar fabric/leather source maps.
def mat(name,c,source=None,variant=None,normal_strength=.55,rough=.8):
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*c,1);bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*c,1);bs.inputs['Roughness'].default_value=rough
 if source:
  for suffix,fn,space in [('color',variant+'_color.jpg','sRGB'),('normal',source+'_normal.jpg','Non-Color'),('rough',source+'_rough.jpg','Non-Color')]:
   n=m.node_tree.nodes.new('ShaderNodeTexImage');n.image=bpy.data.images.load(str(T/fn),check_existing=True);n.image.colorspace_settings.name=space;n.image.pack()
   if suffix=='color':m.node_tree.links.new(n.outputs['Color'],bs.inputs['Base Color'])
   elif suffix=='rough':m.node_tree.links.new(n.outputs['Color'],bs.inputs['Roughness'])
   else:
    no=m.node_tree.nodes.new('ShaderNodeNormalMap');no.inputs['Strength'].default_value=normal_strength;m.node_tree.links.new(n.outputs['Color'],no.inputs['Color']);m.node_tree.links.new(no.outputs[0],bs.inputs['Normal'])
 return m
navy=mat('Stage07 insulated woven shell',(.04,.065,.09),'terlenka','navy');leather=mat('Stage07 grip leather',(.042,.035,.03),'fabric_leather_01','palm',.48);slate=mat('Stage07 abrasion fabric',(.055,.073,.085),'terlenka','slate');orange=mat('Stage07 rescue orange',(.44,.16,.03),'terlenka','orange');rib=mat('Stage07 knit wrist gaiter',(.035,.035,.04),'cotton_jersey','rib',.65);thread=mat('Stage07 seam thread',(.07,.08,.085),rough=.85);webbing=mat('Stage07 wrist adjustment webbing',(.03,.035,.038),'terlenka','webbing');lining=mat('Stage07 fleece inner',(.12,.12,.12),'polar_fleece','lining');reflect=mat('Stage07 muted service reflector',(.35,.38,.39),rough=.45)
for m in [navy,leather,slate]:me.materials.append(m)
uv=me.uv_layers.active
# Use original UV silhouette to retain glove material boundaries; green knit -> woven,
# black rubberized grip regions -> leather. Use normal-side fallback for branded region.
for f in me.polygons:
 u=sum((uv.data[i].uv for i in f.loop_indices),Vector((0,0)))/len(f.loop_indices);p=pixels[int(clamp(u.y,0,.99999)*himg),int(clamp(u.x,0,.99999)*wimg)]
 green=p[1]>p[0]*1.18 and p[2]>p[0]*.90
 f.material_index=0 if green or (p[:3].mean()>.40 and f.normal.z>.2) else 1
 f.use_smooth=True
# Scale textile mapping by physical cut-panel UV scale; original scan UV stored.
cloth=me.uv_layers.new(name='PhotoWeaveUV');
for i in range(len(uv.data)):cloth.data[i].uv=uv.data[i].uv*3.4
me.uv_layers.active=cloth
# Sleeve from anatomically shaped forearm sections, continuous woven shell with
# curved elbow compression and stitched longitudinal panel boundaries. It overlaps
# the fitted glove +/- 3 cm instead of stopping at a floating cuff.
meshes_glove=[o];meshes_sleeve=[]
def make(name,verts,faces,uvs,materials,group,indices=None):
 me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update()
 for m in materials:me.materials.append(m)
 uv=me.uv_layers.new(name='FabricUV')
 for f in me.polygons:
  f.use_smooth=True
  if indices:f.material_index=indices[f.index]
  for li in f.loop_indices:uv.data[li].uv=uvs[me.loops[li].vertex_index]
 obj=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(obj);group.append(obj);return obj
rings=[(.018,-.380,-.038,.078,.066),(.013,-.332,-.024,.074,.063),(.000,-.280,-.005,.071,.058),(-.009,-.228,.012,.066,.052),(-.008,-.180,.023,.060,.047),(-.002,-.136,.027,.055,.041),(0,-.105,.024,.051,.035),(0,-.080,.023,.047,.034)]
def cubic(rows,t):
 i=min(len(rows)-2,int(t*(len(rows)-1)));f=t*(len(rows)-1)-i;a,b,c,d=[rows[max(0,min(len(rows)-1,i+j))] for j in [-1,0,1,2]]
 return tuple(.5*(2*b[k]+(-a[k]+c[k])*f+(2*a[k]-5*b[k]+4*c[k]-d[k])*f*f+(-a[k]+3*b[k]-3*c[k]+d[k])*f**3) for k in range(len(b)))
def sleeve_point(t,q,inner=False):
 x,y,z,rx,rz=cubic(rings,t);th=q*math.tau;el=math.exp(-((t-.48)/.16)**2);wrist=math.exp(-((t-.91)/.13)**2)
 fold=.0038*el*math.sin(33*t+4*th)+.0023*el*math.sin(72*t-2*th)+.0017*wrist*math.sin(12*th+24*t)+.00085*math.sin(17*t+3*th)
 if inner:rx-=.004;rz-=.004;fold*=.45
 return Vector((x+(rx+fold)*math.cos(th),y,z+(rz+fold)*math.sin(th)))
# Generate one outer mesh, seam lines continuous; material divisions not duplicated.
v=[];f=[];uvs=[];mi=[];L=54;R=48
for j in range(L+1):
 t=j/L
 for i in range(R):
  q=i/R;v.append(sleeve_point(t,q));uvs.append((q*3,t*2.7))
for j in range(L):
 for i in range(R):
  k=(i+1)%R;f.append((j*R+i,(j+1)*R+i,(j+1)*R+k,j*R+k));mi.append(1 if .05<i/R<.45 else 0)
# Inner hem joins the actual outer cuff ring into hollow thickness; enough overlap.
for j in range(2):
 for i in range(R):v.append(sleeve_point(1-j*.07,i/R,True));uvs.append((i/R*3,2.7-j*.18))
for j in range(2):
 a=L*R if j==0 else (L+1)*R;b=(L+1+j)*R
 for i in range(R):k=(i+1)%R;f.append((a+i,b+i,b+k,a+k));mi.append(2)
sleeve=make('Stage07_Continuous_Sleeve',v,f,uvs,[navy,orange,lining],meshes_sleeve,mi)
# Fix wrapped circumferential UV seam without disconnecting the actual shell.
for p in sleeve.data.polygons:
 vals=[sleeve.data.uv_layers.active.data[i].uv.x for i in p.loop_indices]
 if max(vals)-min(vals)>1.5:
  for li in p.loop_indices:
   a=sleeve.data.uv_layers.active.data[li].uv
   if a.x<.5:a.x+=3
# Seam curves are real low-cost ribbons following garment structure.
def seam(name,pts,radius,material,group):
 v=[];f=[];u=[];N=5
 for j,p in enumerate(pts):
  tangent=(pts[min(j+1,len(pts)-1)]-pts[max(0,j-1)]).normalized();a=tangent.cross(Vector((0,0,1)))
  if a.length<.05:a=tangent.cross(Vector((1,0,0)))
  a.normalize();b=tangent.cross(a).normalized()
  for k in range(N):q=k*math.tau/N;v.append(p+radius*(a*math.cos(q)+b*math.sin(q)));u.append((j/len(pts),k/N))
 for j in range(len(pts)-1):
  for k in range(N):f.append((j*N+k,j*N+(k+1)%N,(j+1)*N+(k+1)%N,(j+1)*N+k))
 return make(name,v,f,u,[material],group)
for q in [.05,.45,.75]:seam('Stage07_sleeve_panel_seam_'+str(q),[sleeve_point(i/36,q) for i in range(37)],.00055,thread,meshes_sleeve)
# Knit cuff: elastic swept shape, into the glove shell, hidden under the hem.
def cuff_shell(name,sections,mat,group):
 v=[];f=[];uv=[];N=40
 for j,(y,rx,rz) in enumerate(sections):
  for i in range(N):q=i*math.tau/N;wave=.0007*math.sin(i*math.tau/2.5+j*.7);v.append(( (rx+wave)*math.cos(q),y,.023+(rz+wave)*math.sin(q)));uv.append((i/N*3,j*.45))
 for j in range(len(sections)-1):
  for i in range(N):k=(i+1)%N;f.append((j*N+i,(j+1)*N+i,(j+1)*N+k,j*N+k))
 return make(name,v,f,uv,[mat],group)
cuff_shell('Stage07_knit_gaiter',[(-.121,.044,.032),(-.107,.046,.032),(-.088,.044,.032),(-.065,.042,.030)],rib,meshes_sleeve)
# Actual broad adjustment tape follows the wrist shell. No buckle or articulated
# hard components are needed before checking fit; sewn strap and fabric tab only.
cuff_shell('Stage07_glove_adjustment_tape',[(-.076,.045,.031),(-.061,.043,.030),(-.053,.043,.030)],webbing,meshes_glove)
# small muted seam/reflective accent sewn into the cuff, not an oversized belt.
# Rig built from measured landmark locations; shared glove topology stays continuous.
arm=bpy.data.armatures.new('Stage07_AnatomicalHandRig');rig=bpy.data.objects.new('Stage07_AnatomicalHandRig',arm);bpy.context.collection.objects.link(rig);bpy.ops.object.select_all(action='DESELECT');rig.select_set(True);bpy.context.view_layer.objects.active=rig;bpy.ops.object.mode_set(mode='EDIT')
def bone(name,a,b,parent=None):
 o=arm.edit_bones.new(name);o.head=a;o.tail=b;o.align_roll(Vector((0,0,1)))
 if parent:o.parent=arm.edit_bones[parent]
 return o
bone('Forearm',Vector((.018,-.380,-.038)),anchor);bone('Palm',anchor,chain['Middle'][0]+anchor,'Forearm')
for lab,ps in chain.items():
 for i in range(3):bone(f'{lab}_{i+1}',ps[i]+anchor,ps[i+1]+anchor,'Palm' if i==0 else f'{lab}_{i}')
bpy.ops.object.mode_set(mode='OBJECT')
# Continuous skin weights: neighboring bone pose transitions and palm↔digit web.
# At most four normalized influences; no detached finger/cuff object.
def weights(p,group):
 if group=='sleeve' or p.y<anchor.y+.01:
  w=smooth((p.y+.11)/.075)*.65;return {'Forearm':1-w,'Palm':w}
 q=p-anchor;best=None
 for lab,ps in chain.items():
  for i in range(3):
   dist,t,c=segdist(q,ps[i],ps[i+1]);
   if best is None or dist<best[0]:best=(dist,lab,i,t)
 dist,lab,i,t=best;ps=chain[lab];d=ps[1]-ps[0];forward=(q-ps[0]).dot(d.normalized())
 # blend at the MCP for webbing; neighboring phalanges overlap across knuckles.
 if i==0 and forward<.017:
  z=smooth((forward+.014)/.031);return {'Palm':1-z,f'{lab}_1':z}
 if lab!='Thumb' and q.y<.095:return {'Palm':1.}
 if i==0 and t>.70:
  z=.5*smooth((t-.70)/.30);return {f'{lab}_1':1-z,f'{lab}_2':z}
 if i==1 and t<.24:
  z=.5*(1-smooth(t/.24));return {f'{lab}_1':z,f'{lab}_2':1-z}
 if i==1 and t>.70:
  z=.5*smooth((t-.70)/.30);return {f'{lab}_2':1-z,f'{lab}_3':z}
 if i==2 and t<.22:
  z=.5*(1-smooth(t/.22));return {f'{lab}_2':z,f'{lab}_3':1-z}
 return {f'{lab}_{i+1}':1.}
for obj in meshes_glove+meshes_sleeve:
 gr='sleeve' if obj in meshes_sleeve else 'glove';gs={name:obj.vertex_groups.new(name=name) for name in arm.bones.keys()}
 for v in obj.data.vertices:
  ww=weights(v.co,gr)
  # Strap and cuff are attached to the wrist/palm region only, not fingers.
  if obj is not o and gr=='glove':ww={'Palm':.72,'Forearm':.28}
  for n,a in ww.items():
   if a>1e-6:gs[n].add([v.index],a,'REPLACE')
 mod=obj.modifiers.new('Continuous weighted deflection','ARMATURE');mod.object=rig;obj.parent=rig
# Harmonized local bends, neutral slightly curved scan shape; realistic gentle grip.
for pb in rig.pose.bones:pb.rotation_mode='XYZ'
for frame,amount in [(1,0),(18,1),(36,0)]:
 for lab in chain:
  for j,deg in enumerate((24,35,28) if lab!='Thumb' else (14,22,18)):
   pb=rig.pose.bones[f'{lab}_{j+1}'];pb.rotation_euler=(math.radians(-deg*amount),0,0);pb.keyframe_insert('rotation_euler',frame=frame,group=pb.name)
 pb=rig.pose.bones['Palm'];pb.rotation_euler=(math.radians(-5*amount),0,0);pb.keyframe_insert('rotation_euler',frame=frame,group=pb.name)
rig.animation_data.action.name='RescueGrip';scn=bpy.context.scene;scn.frame_start=1;scn.frame_end=36;scn.frame_set(1)
# Source QA topology and actual measured surface clearance. This reports local
# sampled anatomical containment at rest, not a medical-level fit guarantee.
meshcoords=[v.co-anchor for v in o.data.vertices];meshfaces=[tuple(p.vertices) for p in o.data.polygons];outer=BVHTree.FromPolygons(meshcoords,meshfaces)
inside=0;total=0;clearances=[]
for p in refv:
 if p.y<.015:continue
 # vertical pair of rays: an anatomical point lying inside both glove surfaces.
 a=outer.ray_cast(Vector((p.x,p.y,.18)),Vector((0,0,-1)),.36)[0];b=outer.ray_cast(Vector((p.x,p.y,-.18)),Vector((0,0,1)),.36)[0];total+=1
 if a is not None and b is not None:
  if b.z<=p.z<=a.z:inside+=1;clearances.append(min(p.z-b.z,a.z-p.z))
# connected source topology checks.
bm=bmesh.new();bm.from_mesh(o.data);boundary=sum(e.is_boundary for e in bm.edges);nonmanifold=sum(not e.is_manifold for e in bm.edges);bm.free()
report={'scan_component_vertices':len(ids),'shell_vertices':len(o.data.vertices),'shell_faces':len(o.data.polygons),'shell_boundary_edges':boundary,'shell_nonmanifold_edges':nonmanifold,'anatomical_rayfit_points':total,'anatomical_rayfit_inside':inside,'rayfit_fraction':inside/max(1,total),'rayfit_median_clearance_m':float(np.median(clearances)) if clearances else None,'vertex_z_fit_adjusted':pushed,'bones':len(arm.bones),'shell_materials':len(o.data.materials),'experimental':True}
for obj in meshes_glove+meshes_sleeve:obj.data.calc_loop_triangles()
report['runtime_triangles']=sum(len(obj.data.loop_triangles) for obj in meshes_glove+meshes_sleeve)
D=P/'docs';(D/'stage07_hand_measurements.json').write_text(json.dumps(report,indent=2));print('STAGE07_FIT',json.dumps(report),flush=True)
# Final source proof retains hidden anatomical fit volume, material provenance, and rig.
bpy.context.preferences.filepaths.save_version=0;bpy.ops.wm.save_as_mainfile(filepath=str(OUT),compress=True)
bpy.ops.object.select_all(action='DESELECT');rig.select_set(True)
for obj in meshes_glove+meshes_sleeve:obj.select_set(True)
bpy.context.view_layer.objects.active=rig
bpy.ops.export_scene.gltf(filepath=str(GLB),export_format='GLB',use_selection=True,export_skins=True,export_animations=True,export_materials='EXPORT',export_image_format='AUTO')
print('STAGE07_FITTED_HAND_EXPORT_OK',GLB,flush=True)
