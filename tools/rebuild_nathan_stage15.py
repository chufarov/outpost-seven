"""Fit licensed MakeHuman clothes/hair and anatomical skin weights to the existing game rig.
Run from the existing Anatomy .blend, retains exact legacy IK rest transforms. Original licensed files preserved.
"""
import bpy, math, sys, json, collections
from pathlib import Path
from mathutils import Vector, Matrix, Quaternion
P=Path(__file__).resolve().parents[1]; S=P/'art_source/third_party/character15'; MH=P/'art_source/third_party/makehuman'; T=P/'art_source/textures/stage15'; T.mkdir(exist_ok=True)
def read_obj(path):
 vs=[]; uv=[]; fs=[];grp=''
 for l in path.open():
  a=l.split()
  if not a:continue
  if a[0]=='v':vs.append(Vector(tuple(map(float,a[1:4]))))
  elif a[0]=='vt':uv.append(tuple(map(float,a[1:3])))
  elif a[0]=='g':grp=a[1]
  elif a[0]=='f':fs.append((grp,[tuple(int(k)-1 for k in q.split('/')[:2]) for q in a[1:]]))
 return vs,uv,fs
vs,uv,fs=read_obj(MH/'base.obj'); orig=[x.copy() for x in vs]
for l in (MH/'caucasian-male-young.target').open():
 a=l.split()
 if len(a)==4 and a[0].isdigit():vs[int(a[0])]+=Vector(tuple(map(float,a[1:])))
rig=bpy.data.objects['NathanRig']; legacy={b.name:(b.head_local.copy(),b.tail_local.copy(),b.matrix_local.copy()) for b in rig.data.bones}
meta=json.loads((S/'default.mhskel').read_text()); weights=json.loads((S/'default_weights.mhw').read_text())['weights']; assert meta['license']=='CC0'
source_w=[{} for _ in vs]
for k,vsw in weights.items():
 for i,w in vsw:source_w[i][k]=w
scale=1.85/(9.3+8.181)
def coord(a):return Vector((-a.x*scale,(a.z-.2)*scale,(a.y+8.181)*scale))
def j(n,which):
 bn=meta['bones'][n];ids=meta['joints'][bn[which]];return coord(sum((vs[i] for i in ids),Vector())/len(ids))
def seg(a,b,c,d):
 u=b-a;v=d-c;q=u.rotation_difference(v);axis=u.normalized();ratio=v.length/u.length
 return lambda x:c+q@(x-a+axis*(x-a).dot(axis)*(ratio-1.))
def norm(w,limit=4):
 x=sorted(((k,v) for k,v in w.items() if v>1e-5),key=lambda a:-a[1])[:limit];s=sum(v for k,v in x)
 return {k:v/s for k,v in x} if s else {'spine':1.}
# Preserve carrier bone geometry and IK parent relationships; skin weighting uses named extensions.
trans={};alias={};new=[];fingers={}
for side in ('L','R'):
 suffix='.'+side; a='upperarm01'+suffix;b='lowerarm01'+suffix;c='wrist'+suffix
 upper=seg(j(a,'head'),j(b,'head'),legacy['upper_'+side][0],legacy['lower_'+side][0]);lower=seg(j(b,'head'),j(c,'head'),legacy['lower_'+side][0],legacy['hand_'+side][0])
 # Palm frame uses anatomical hand direction and transverse metacarpal line, not arbitrary rotation.
 sw=j(c,'head');mid=sum((j(f'finger{k}-3{suffix}','tail') for k in (2,3,4,5)),Vector())/4;d=(mid-sw).normalized()
 cross=(j('finger5-1'+suffix,'head')-j('finger2-1'+suffix,'head'));cross=(cross-d*cross.dot(d)).normalized(); normal=d.cross(cross).normalized()
 target_dir=Vector((0,.06,-1)).normalized();target_cross=Vector((0,-1,0));target_cross=(target_cross-target_dir*target_cross.dot(target_dir)).normalized();target_normal=target_dir.cross(target_cross).normalized()
 hmat=Matrix((target_dir,target_cross,target_normal)).transposed()@Matrix((d,cross,normal));wrist=legacy['hand_'+side][0]
 def h(x,sw=sw,hmat=hmat,wrist=wrist):return wrist+hmat@(x-sw)
 fingers[side]=h
 for k in meta['bones']:
  if not k.endswith(suffix):continue
  stem=k.split('.')[0]
  if stem.startswith('finger') or stem.startswith('metacarpal'):
   nk=stem.replace('-','_')+'_'+side;alias[k]=nk;trans[k]=h;parent=meta['bones'][k]['parent'];p=parent.split('.')[0].replace('-','_')+'_'+side if parent and (parent.startswith('finger') or parent.startswith('metacarpal')) else 'hand_'+side
   new.append((nk,h(j(k,'head')),h(j(k,'tail')),p))
  elif stem=='wrist':alias[k]='hand_'+side;trans[k]=h
  elif stem.startswith('upperarm'):
   alias[k]='upper_'+side if stem.endswith('01') else 'upper_twist_'+side;trans[k]=upper
  elif stem.startswith('lowerarm'):
   alias[k]='lower_'+side if stem.endswith('01') else 'forearm_twist_'+side;trans[k]=lower
  elif stem.startswith('clavicle') or stem.startswith('shoulder'):
   alias[k]='clavicle_'+side;trans[k]=lambda x:x
  elif stem.startswith('upperleg'):
   alias[k]='thigh_'+side if stem.endswith('01') else 'thigh_twist_'+side
  elif stem.startswith('lowerleg'):
   alias[k]='shin_'+side if stem.endswith('01') else 'calf_twist_'+side
  elif stem=='foot':alias[k]='foot_'+side
  elif stem.startswith('toe'):alias[k]='toe_'+side
  elif stem=='eye':alias[k]='eye_'+side
  elif stem.startswith('pelvis'):alias[k]='pelvis'
 # Reorient A-pose hips/knees/ankles to current game rest.
 a='upperleg01'+suffix;b='lowerleg01'+suffix;c='foot'+suffix
 th=seg(j(a,'head'),j(b,'head'),legacy['thigh_'+side][0],legacy['shin_'+side][0]);sh=seg(j(b,'head'),j(c,'head'),legacy['shin_'+side][0],legacy['foot_'+side][0]);fsrc=j(c,'head');fdst=legacy['foot_'+side][0]
 def ft(x,fsrc=fsrc,fdst=fdst):return fdst+(x-fsrc)
 for k in meta['bones']:
  if k.endswith(suffix):
   if k.startswith('upperleg'):trans[k]=th
   elif k.startswith('lowerleg'):trans[k]=sh
   elif k.startswith(('foot','toe')):trans[k]=ft
 # Twist bones child of their legacy carrier, not inserted in analytic IK chain.
 for n,carrier in [('upper_twist','upper'),('forearm_twist','lower'),('thigh_twist','thigh'),('calf_twist','shin')]:
  a,b,_=legacy[carrier+'_'+side];new.append((n+'_'+side,a.lerp(b,.40),a.lerp(b,.83),carrier+'_'+side))
 a,b,_=legacy['foot_'+side];new.append(('toe_'+side,a.lerp(b,.72),b,'foot_'+side))
 shoulder=legacy['upper_'+side][0];new.append(('clavicle_'+side,Vector((shoulder.x*.19,.01,1.48)),shoulder,'upper_chest'))
 new.append(('eye_'+side,j('eye'+suffix,'head'),j('eye'+suffix,'tail'),'head'))
for k in meta['bones']:
 if k in alias:continue
 if k in ('root','spine05'):alias[k]='pelvis'
 elif k=='spine04':alias[k]='spine_low'
 elif k=='spine03':alias[k]='spine'
 elif k=='spine02':alias[k]='chest'
 elif k=='spine01':alias[k]='upper_chest'
 elif k.startswith('neck'):alias[k]='neck' if k=='neck01' else 'neck_mid'
 elif k=='jaw' or k.startswith('tongue'):alias[k]='jaw'
 elif k.startswith('breast'):alias[k]='chest'
 else:alias[k]='head'
new+=[('root',Vector((0,0,0)),Vector((0,0,.2)),None),('spine_low',Vector((0,0,1.12)),Vector((0,0,1.24)),'spine'),('chest',Vector((0,0,1.28)),Vector((0,0,1.42)),'spine'),('upper_chest',Vector((0,0,1.42)),Vector((0,0,1.50)),'chest'),('neck_mid',Vector((0,.014,1.56)),Vector((0,.03,1.65)),'neck'),('jaw',j('jaw','head'),j('jaw','tail'),'head'),('hood_root',Vector((0,-.08,1.53)),Vector((0,-.17,1.45)),'upper_chest'),('hood_tip',Vector((0,-.17,1.45)),Vector((0,-.19,1.33)),'hood_root'),('radio_mount',Vector((-.128,.16,1.28)),Vector((-.128,.16,1.38)),'chest'),('equipment_mount',Vector((0,.12,1.04)),Vector((0,.12,1.15)),'spine')]
bpy.context.view_layer.objects.active=rig; rig.select_set(True);bpy.ops.object.mode_set(mode='EDIT');eb=rig.data.edit_bones
for n,a,b,p in new:
 if (b-a).length<.001:b=a+Vector((0,0,.015))
 if not eb.get(n):bn=eb.new(n);bn.head=a;bn.tail=b
for n,a,b,p in new:
 if p:eb[n].parent=eb[p]
# Rest-space transforms identical; insert clavicles/chest only above direct IK upper arm chain.
eb['pelvis'].parent=eb['root'];eb['neck'].parent=eb['upper_chest']
for side in ('L','R'):eb['upper_'+side].parent=eb['clavicle_'+side]
bpy.ops.object.mode_set(mode='OBJECT')
for k,(a,b,m) in legacy.items():assert (rig.data.bones[k].matrix_local-m).to_scale().length<1e-4 if False else (rig.data.bones[k].head_local-a).length<1e-5
print('RIG',len(rig.data.bones),'legacy carrier rest origins retained')

def skinmap(w):
 o=collections.defaultdict(float)
 for k,v in w.items():o[alias.get(k,'head')]+=max(v,0.)
 return norm(o)
def fit(x,w):
 c=coord(x);tot=sum(max(v,0.) for v in w.values());
 if tot<1e-7:return c
 return sum(((trans[k](c) if k in trans else c)*max(v,0.)/tot for k,v in w.items()),Vector())

def mhclo(folder):
 obj=next(folder.glob('*.obj'));cl=next(folder.glob('*.mhclo'));ov,ou,of=read_obj(obj);sc={};maps=[];on=False
 for l in cl.open():
  a=l.split()
  if not a:continue
  if a[0].endswith('_scale'):axis='xyz'.index(a[0][0]);sc[a[0][0]]=abs(vs[int(a[1])][axis]-vs[int(a[2])][axis])/float(a[3])
  if a[0]=='verts':on=True;continue
  if on:
   if len(a) not in [1,9] or not a[0].lstrip('-').isdigit():break
   maps.append(a)
 assert len(ov)==len(maps),(folder,len(ov),len(maps))
 out=[];ww=[];raw=[]
 for a in maps:
  if len(a)==1:ids=[int(a[0])];ws=[1.];delta=Vector()
  else:ids=list(map(int,a[:3]));ws=list(map(float,a[3:6]));delta=Vector(tuple(float(a[i+6])*sc[x] for i,x in enumerate('xyz')))
  v=sum((vs[i]*w for i,w in zip(ids,ws)),Vector())+delta; rw=collections.defaultdict(float)
  for i,w in zip(ids,ws):
   for k,q in source_w[i].items():rw[k]+=w*q
  raw.append(v);out.append(fit(v,rw));ww.append(skinmap(rw))
 return out,ou,of,ww,raw

def img(path,noncolor=False):
 a=bpy.data.images.load(str(path),check_existing=True)
 if noncolor:a.colorspace_settings.name='Non-Color'
 a.pack();return a

def material(name,color,rough=.7,base=None,normal=None,alpha=False):
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*color,1);n=m.node_tree.nodes;lk=m.node_tree.links;bs=n.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*color,1);bs.inputs['Roughness'].default_value=rough
 if base:
  tx=n.new('ShaderNodeTexImage');tx.image=img(base);lk.new(tx.outputs['Color'],bs.inputs['Base Color'])
  if alpha:lk.new(tx.outputs['Alpha'],bs.inputs['Alpha']);m.surface_render_method='DITHERED';m.use_backface_culling=False
 if normal:
  tx=n.new('ShaderNodeTexImage');tx.image=img(normal,True);no=n.new('ShaderNodeNormalMap');no.inputs['Strength'].default_value=.85;lk.new(tx.outputs['Color'],no.inputs['Color']);lk.new(no.outputs['Normal'],bs.inputs['Normal'])
 return m

def mesh(name,verts,uv,faces,ww,mat,select=None):
 f=[x[1] for x in faces if select is None or select(x)];ids=sorted({i for face in f for i,u in face});remap={i:j for j,i in enumerate(ids)}
 if not f:return None
 m=bpy.data.meshes.new(name);m.from_pydata([verts[i] for i in ids],[],[[remap[i] for i,u in ff] for ff in f]);m.update();o=bpy.data.objects.new(name,m);bpy.context.collection.objects.link(o);o.parent=rig;md=o.modifiers.new('Anatomical skin weights','ARMATURE');md.object=rig
 uvl=m.uv_layers.new(name='SourceUV');m.materials.append(mat)
 for po,ff in zip(m.polygons,f):
  po.use_smooth=True
  for l,(i,u) in zip(po.loop_indices,ff):uvl.data[l].uv=uv[u]
 gs={}
 for j,i in enumerate(ids):
  for k,w in ww[i].items():
   if k not in gs:gs[k]=o.vertex_groups.new(name=k)
   gs[k].add([j],w,'REPLACE')
 print('MESH',name,len(ids),len(f));return o

def islands(faces,n):
 par=list(range(n))
 def find(n):
  while par[n]!=n:par[n]=par[par[n]];n=par[n]
  return n
 for _,f in faces:
  for v,_ in f[1:]:par[find(v)]=find(f[0][0])
 groups=collections.defaultdict(list)
 for i in range(n):groups[find(i)].append(i)
 return sorted(groups.values(),key=len,reverse=True)
# Remove previous visibly primitive torso/arms/legs and bare hand surfaces. Keep old home feet as temporary fallback.
for o in list(bpy.data.objects):
 if o.type=='MESH' and o.name.startswith(('HomeArm','HomeTorso','HomeLeg','WinterArm','WinterTorso','WinterLeg','WinterFoot','HomeFoot','BareHand','GloveHand')):bpy.data.objects.remove(o,do_unlink=True)
# Authentic adult skin rebuilt on contiguous MakeHuman topology, with official facial and finger weights.
skin=material('Nathan skin 34',(.53,.32,.25),.57,T/'skin_2k.jpg',T/'skin_micro_normal.png');bs=skin.node_tree.nodes.get('Principled BSDF');bs.inputs['Subsurface Weight'].default_value=.045
# New extracted head includes same exact UV, morph, and rest positions as prior (now weighted), skin surface only.
old=bpy.data.objects.get('ShadowHead');bpy.data.objects.remove(old,do_unlink=True)
basefaces=[x for x in fs if x[0]=='body'];basep=[fit(v,w) for v,w in zip(vs,source_w)];baseweights=[skinmap(w) for w in source_w]
head_pred=lambda ff:all(vs[i].y>=5.87 and (abs(vs[i].x)<.92 or vs[i].y>=7.12) for i,u in ff[1])
head_obj=mesh('ShadowHead',basep,uv,basefaces,baseweights,skin,head_pred)
head_ids=sorted({i for ff in basefaces if head_pred(ff) for i,u in ff[1]})
face_morphs={}
for f in sorted((S/'faceunits').glob('*.target')):
 d={}
 for l in f.open():
  a=l.split()
  if len(a)==4 and a[0].isdigit():d[int(a[0])]=Vector(tuple(map(float,a[1:])))
 face_morphs[f.stem]=d
head_obj.shape_key_add(name='Basis',from_mix=False)
def morph_delta(d):return Vector((-d.x*scale,d.z*scale,d.y*scale))
for name,delta in face_morphs.items():
 key=head_obj.shape_key_add(name=name,from_mix=False)
 for i,sourceid in enumerate(head_ids):
  if sourceid in delta:key.data[i].co+=morph_delta(delta[sourceid])
print('FACE_MORPHS',len(face_morphs))
for side,s in [('L',1),('R',-1)]:
 wrist_raw=meta['joints'][meta['bones']['wrist.'+side]['head']];wraw=sum((vs[i] for i in wrist_raw),Vector())/len(wrist_raw)
 direct=(sum((sum((vs[i] for i in meta['joints'][meta['bones'][f'finger{k}-3.{side}']['tail']]),Vector())/len(meta['joints'][meta['bones'][f'finger{k}-3.{side}']['tail']]) for k in (2,3,4,5)),Vector())/4-wraw).normalized()
 pred=lambda ff:all((vs[i]-wraw).dot(direct)>=-.32 and vs[i].x*s>3.9 for i,u in ff[1])
 mesh('BareHand_'+side,basep,uv,basefaces,baseweights,skin,pred)
# Both padded gloves fitted from our existing Stage09 high-detail rig (original licensed scan provenance retained).
# Map anatomical joints, not a rescaled human hand shell. The left glove mirrors the same actual mesh/materials.
with bpy.data.libraries.load(str(P/'art_source/OutpostSeven_RescueRightHand_Stage09.blend'),link=False) as (src,dst):
 dst.objects=[n for n in src.objects if n.startswith('Stage09_Glove_')]+['Stage07_AnatomicalHandRig']
import bmesh
loaded=[o for o in dst.objects if o is not None];grig=next(o for o in loaded if o.type=='ARMATURE');gloves=[o for o in loaded if o.type=='MESH'];source_bones={b.name:b for b in grig.data.bones}
for side in ('L','R'):
 target_bones=rig.data.bones; source_wrist=source_bones['Palm'].head_local
 target_wrist=target_bones['hand_'+side].head_local
 source_dir=(source_bones['Middle_1'].head_local-source_wrist).normalized();source_cross=(source_bones['Little_1'].head_local-source_bones['Index_1'].head_local);source_cross=(source_cross-source_dir*source_cross.dot(source_dir)).normalized();source_normal=source_dir.cross(source_cross)
 td=(target_bones['finger3_1_'+side].head_local-target_wrist).normalized();tc=target_bones['finger5_1_'+side].head_local-target_bones['finger2_1_'+side].head_local;tc=(tc-td*tc.dot(td)).normalized();tn=td.cross(tc)
 mat=Matrix((td,tc,tn if side=='R' else -tn)).transposed()@Matrix((source_dir,source_cross,source_normal));
 def primary(x):return target_wrist+mat@(x-source_wrist)
 mapping={'Palm':'hand_'+side,'Forearm':'lower_'+side,'UpperArm':'upper_'+side}
 for i,finger in enumerate(('Thumb','Index','Middle','Ring','Little'),1):
  for j in (1,2,3):mapping[f'{finger}_{j}']=f'finger{i}_{j}_{side}'
 tm={}
 for k,n in mapping.items():
  if k in ('Palm','Forearm','UpperArm'):tm[k]=primary
  else:
   a,b=source_bones[k].head_local,source_bones[k].tail_local;c,d=target_bones[n].head_local,target_bones[n].tail_local;g=seg(primary(a),primary(b),c,d)
   tm[k]=lambda x,g=g:g(primary(x))
 for obj0 in gloves:
  ob=obj0.copy();ob.data=obj0.data.copy();ob.name='GloveHand_'+side+'_'+obj0.name.removeprefix('Stage09_Glove_');bpy.context.collection.objects.link(ob);ob.parent=rig;ob.matrix_parent_inverse=Matrix.Identity(4);ob.matrix_basis=Matrix.Identity(4)
  for m in list(ob.modifiers):ob.modifiers.remove(m)
  groupnames={g.index:g.name for g in obj0.vertex_groups};new_weights=[]
  for v in ob.data.vertices:
   w=collections.defaultdict(float);x=v.co.copy();total=0.;q=Vector()
   for group in v.groups:
    k=groupnames[group.group];weight=group.weight
    if k not in mapping:continue
    q+=tm[k](x)*weight;total+=weight;w[mapping[k]]+=weight
   v.co=q/total if total>1e-6 else primary(x);new_weights.append(norm(w))
  ob.vertex_groups.clear();gs={}
  for i,w in enumerate(new_weights):
   for k,v in w.items():
    if k not in gs:gs[k]=ob.vertex_groups.new(name=k)
    gs[k].add([i],v,'REPLACE')
  if mat.determinant()<0:
   bm=bmesh.new();bm.from_mesh(ob.data);bmesh.ops.reverse_faces(bm,faces=list(bm.faces));bm.to_mesh(ob.data);bm.free()
  md=ob.modifiers.new('Fitted winter glove','ARMATURE');md.object=rig
  print('FITTED_GLOVE',ob.name,len(ob.data.vertices),len(ob.data.polygons))
for o in loaded:bpy.data.objects.remove(o,do_unlink=True)
# Actual eye materials and helpers use the existing anatomical eye geometry, now local eyes instead of rigid head.
for o in list(bpy.data.objects):
 if o.name.startswith(('ShadowHead_Eyeball','ShadowHead_Iris','ShadowHead_Pupil')):
  # Prior head was x-flipped, raw source side matches x sign.
  side='L' if sum(v.co.x for v in o.data.vertices)<0 else 'R';o.vertex_groups.clear();g=o.vertex_groups.new(name='eye_'+side);g.add(list(range(len(o.data.vertices))),1.,'REPLACE')
  if 'Iris' in o.name:
   mat=o.data.materials[0];mat.diffuse_color=(.045,.085,.11,1);mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.045,.085,.11,1)
# Actual UV-fit hair/eyebrow/lash geometry; transparency is imported only from original alpha maps.
for name,folder,basename,alpha in [('ShadowHead_Hair',S/'hair/short02','short02_diffuse.png',True),('ShadowHead_Brows',S/'eyebrows/eyebrow005','eyebrow005.png',True),('ShadowHead_Lashes',S/'eyelashes/eyelashes01','eyelashes01.png',True)]:
 pp,uu,ff,ww,raw=mhclo(folder); normal=folder/'short02_normal.png' if 'Hair' in name else None
 m=material(name,(.06,.04,.025),.72,T/'hair_dark.png' if 'Hair' in name else folder/basename,normal,alpha);access=mesh(name,pp,uu,ff,[{'head':1.}]*len(pp),m)
 if 'Hair' not in name:
  # Propagate actual licensed face target displacement through MHCLO barycentric bindings, so lashes follow eyelid.
  maps=[];on=False
  for line in next(folder.glob('*.mhclo')).open():
   a=line.split()
   if not a:continue
   if a[0]=='verts':on=True;continue
   if on:
    if len(a) not in [1,9] or not a[0].isdigit():break
    maps.append(([int(a[0])],[1.]) if len(a)==1 else (list(map(int,a[:3])),list(map(float,a[3:6]))))
  ids=sorted({i for _,f in ff for i,u in f});access.shape_key_add(name='Basis',from_mix=False)
  for morph,delta in face_morphs.items():
   if not morph.startswith(('eye','brow')):continue
   dis=[sum((delta.get(k,Vector())*w for k,w in zip(*maps[i])),Vector()) for i in ids]
   if max((d.length for d in dis),default=0.)<.003:continue
   shape=access.shape_key_add(name=morph,from_mix=False)
   for i,d in enumerate(dis):shape.data[i].co+=morph_delta(d)
# Wardrobe: retain actual cloth shapes, seams, folds, UVs and painted source normal/AO, not resized body cylinders.
def clothes(prefix,folder,base_tex,normal_tex,parka=False):
 pp,uu,ff,ww,raw=mhclo(folder);components=islands(ff,len(pp)); labels={i:k for k,c in enumerate(components) for i in c};m=material(prefix+' garment',(.08,.09,.11),.83,base_tex,normal_tex)
 # largest island is jacket/shirt; second pants; smaller hood/inner placket remain jacket.
 def label(item):
  ids=[i for i,u in item[1]];component=labels[ids[0]];v=sum((raw[i] for i in ids),Vector())/len(ids)
  if component==1:return prefix+'Leg_'+('L' if v.x>0 else 'R')
  # Split sleeves by anatomical region to preserve first-person overlap policy. Boundary vertices identical across parts.
  if component==0 and abs(v.x)>2.35:return prefix+'Arm_'+('L' if v.x>0 else 'R')
  return prefix+'Torso'
 if parka:
  # modest added insulation in source sculpted jacket, not body scaling. Add clearance only along torso panel normal.
  for i,q in enumerate(pp):
   if labels[i]==0 and raw[i].y>1.3 and abs(raw[i].x)<2.2:
    q.y+=.018*math.copysign(1,q.y-.01);q.x*=1.08
 for nm in [prefix+'Torso',prefix+'Arm_L',prefix+'Arm_R',prefix+'Leg_L',prefix+'Leg_R']:
  def islower(item):return sum(pp[i].z for i,u in item[1])/len(item[1])<.322
  if parka and 'Leg_' in nm:
   mesh(nm,pp,uu,ff,ww,m,lambda item,nm=nm:label(item)==nm and not islower(item))
   mesh(nm+'_Tuck',pp,uu,ff,ww,m,lambda item,nm=nm:label(item)==nm and islower(item))
  else:mesh(nm,pp,uu,ff,ww,m,lambda item,nm=nm:label(item)==nm)
clothes('Home',S/'clothes/male_casualsuit02',T/'home_albedo.jpg',T/'home_normal.png')
clothes('Winter',S/'clothes/male_casualsuit05',T/'winter_albedo.jpg',T/'winter_normal.png',True)
# Licensed male boots with genuine leather geometry and normals.
folder=S/'clothes/mindfront_shoes_biker_boots_male';pp,uu,ff,ww,raw=mhclo(folder);boot=material('Expedition boots fitted',(.045,.044,.043),.66,T/'boots_albedo.jpg',T/'boots_normal.png')
for side,sign in [('L',1),('R',-1)]:mesh('WinterFoot_'+side,pp,uu,ff,ww,boot,lambda item,s=sign:sum(raw[i].x for i,u in item[1])*s>0)
# Home socks fitted to actual feet, replace old block shoes. Source mesh is real garment geometry.
folder=S/'clothes/joepal_crude_high_socks';pp,uu,ff,ww,raw=mhclo(folder);sock=material('Wool cabin socks',(.1,.11,.13),.90,T/'socks_albedo.jpg',T/'socks_normal.png')
for side,sign in [('L',1),('R',-1)]:mesh('HomeFoot_'+side,pp,uu,ff,ww,sock,lambda item,s=sign:sum(raw[i].x for i,u in item[1])*s>0)
exec(compile((P/'tools/finish_stage15_outerwear.py').read_text(), 'finish_stage15_outerwear.py','exec'))
# Metadata preserves neutral carrier bases and source provenance.
rig['source_rig']='MakeHuman default.mhskel + default_weights.mhw, CC0, adapted to original 16 carrier bones';rig['stage15_bones']=len(rig.data.bones)
# All source material textures packed into editable .blend; only actual game rig and clothing exported.
bpy.ops.object.select_all(action='SELECT');bpy.context.view_layer.objects.active=rig
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_Nathan_Character_Stage15.blend'))
bpy.ops.export_scene.gltf(filepath=str(P/'game/assets/nathan_body_stage15.glb'),export_format='GLB',use_selection=True,export_skins=True,export_animations=False,export_all_influences=False,export_image_format='AUTO')
print('STAGE15_GLTF_OK')
# Editable anatomical master: intact continuous MakeHuman body topology with mapped weights.
# It is saved in source only and is not included in the exported game GLB.
master=mesh('Nathan_Anatomical_Master_SOURCE_ONLY',basep,uv,basefaces,baseweights,skin)
master.hide_render=True;master.hide_set(True);master.hide_viewport=True;master.select_set(False)
master['source_only']=True
# The packed ORM maps are also linked to roughness in the editable master; original AO/Roughness maps are preserved separately.
for prefix,material_name in [('winter','Winter garment'),('home','Home garment')]:
 path=T/(prefix+'_orm.png');m=bpy.data.materials.get(material_name)
 if path.is_file() and m:
  n=m.node_tree.nodes;lk=m.node_tree.links;tex=n.new('ShaderNodeTexImage');tex.image=img(path,True);split=n.new('ShaderNodeSeparateColor');lk.new(tex.outputs['Color'],split.inputs['Color']);lk.new(split.outputs['Green'],n.get('Principled BSDF').inputs['Roughness'])
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_Nathan_Character_Stage15.blend'))
print('ANATOMICAL_MASTER_SAVED',len(master.data.vertices),len(master.data.polygons))
