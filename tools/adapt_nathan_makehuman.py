"""Adapt pinned CC0 MakeHuman anatomy into Nathan's existing clothed rig.
Run: blender -b art_source/OutpostSeven_Nathan_Body.blend -t 2 -P tools/adapt_nathan_makehuman.py
The original body/clothing construction remains in build_nathan_body.py. No nude mesh is exported.
"""
import bpy, math, sys
from pathlib import Path
from mathutils import Vector
P=Path(__file__).resolve().parents[1]
S=P/'art_source/third_party/makehuman'
verts=[];uvs=[];faces=[];group='';groups={}
for line in (S/'base.obj').open():
 p=line.split()
 if not p:continue
 if p[0]=='v':verts.append(Vector(tuple(map(float,p[1:4]))))
 elif p[0]=='vt':uvs.append(tuple(map(float,p[1:3])))
 elif p[0]=='g':group=p[1]
 elif p[0]=='f':
  f=[tuple(int(k)-1 for k in a.split('/')[:2]) for a in p[1:]]
  groups.setdefault(group,set()).update(a[0] for a in f)
  if group=='body':faces.append(f)
for line in (S/'caucasian-male-young.target').open():
 p=line.split()
 if len(p)==4 and p[0].isdigit():verts[int(p[0])]+=Vector(tuple(map(float,p[1:4])))
def joint(name):
 return sum((verts[i] for i in groups[name]),Vector())/len(groups[name])
rig=bpy.data.objects['NathanRig'];skin=bpy.data.materials.new('Nathan anatomy skin');skin.use_nodes=True
bs=skin.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(.48,.29,.21,1);bs.inputs['Roughness'].default_value=.55;bs.inputs['Subsurface Weight'].default_value=.07
skin.diffuse_color=(.48,.29,.21,1)
# Authentic UV-matched CC0 MakeHuman diffuse map (original preserved; 2K high-quality JPEG runtime copy).
tex=skin.node_tree.nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(P/'art_source/textures/nathan_makehuman_diffuse_2k.jpg'),check_existing=True);tex.image.pack();skin.node_tree.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
navy=bpy.data.materials.get('winter nylon');home=bpy.data.materials.get(' charcoal wool');dark=bpy.data.materials.get('knit cuffs and zipper')
def make(name,predicate,transform,mat,bone=None):
 selected=[f for f in faces if all(predicate(verts[i]) for i,u in f)]
 ids=sorted({i for f in selected for i,u in f});imap={i:j for j,i in enumerate(ids)}
 mesh=bpy.data.meshes.new(name);mesh.from_pydata([transform(verts[i]) for i in ids],[],[[imap[i] for i,u in f] for f in selected]);mesh.update()
 uv=mesh.uv_layers.new(name='MakeHumanUV')
 for poly,f in zip(mesh.polygons,selected):
  poly.use_smooth=True
  for l,(i,u) in zip(poly.loop_indices,f):uv.data[l].uv=uvs[u]
 mesh.materials.append(mat);obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj)
 if bone:
  obj.parent=rig;g=obj.vertex_groups.new(name=bone);g.add(list(range(len(ids))),1.0,'REPLACE');md=obj.modifiers.new('Skin to Nathan','ARMATURE');md.object=rig
 print('MAKEHUMAN_COMPONENT',name,len(ids),len(selected));return obj
# Use positive-determinant transformation; forward is Blender +Y / Godot -Z.
scale=1.85/(9.3+8.181)
for o in list(bpy.data.objects):
 if o.name.startswith(('ShadowHead','BareHand_L','BareHand_R','GloveHand_L','GloveHand_R')):
  bpy.data.objects.remove(o,do_unlink=True)
def head_transform(p):return Vector((-p.x*scale,(p.z-.2)*scale,(p.y+8.181)*scale))
make('ShadowHead',lambda p:p.y>=6.48 and (abs(p.x)<.77 or p.y>=7.12),head_transform,skin,'head')
# Anatomical eyes are small real spherical geometry with separate iris/pupil caps.
# These are original material shells intended to avoid black eye holes, not scanned eyes.
def simplemat(name,c,rough):
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*c,1);pr=m.node_tree.nodes.get('Principled BSDF');pr.inputs['Base Color'].default_value=(*c,1);pr.inputs['Roughness'].default_value=rough;return m
sclera=simplemat('Warm sclera',(.73,.67,.61),.3);iris=simplemat('Hazel iris',(.10,.063,.032),.31);pupil=simplemat('Pupil',(.008,.006,.004),.2)
def eye_part(name,loc,dimensions,material):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=16,location=loc);o=bpy.context.object;o.name=name;o.scale=dimensions;bpy.ops.object.transform_apply(location=True,rotation=False,scale=True);o.data.materials.append(material)
 for p in o.data.polygons:p.use_smooth=True
 o.parent=rig;g=o.vertex_groups.new(name='head');g.add(list(range(len(o.data.vertices))),1.0,'REPLACE');md=o.modifiers.new('Skin to Nathan','ARMATURE');md.object=rig
for lab in ['l','r']:
 c=head_transform(joint('joint-'+lab+'-eye'));r=.0132
 eye_part('ShadowHead_Eyeball_'+lab,c,(r,r,r),sclera)
 eye_part('ShadowHead_Iris_'+lab,c+Vector((0,.0122,0)),(.0057,.0013,.0057),iris)
 eye_part('ShadowHead_Pupil_'+lab,c+Vector((0,.0134,0)),(.00265,.00065,.00265),pupil)
# Round sleeve shoulder silhouettes and model subtle compression folds in existing cloth.
# Operates on existing weights, topology, materials and UVs, no animation API changes.
for o in bpy.context.scene.objects:
 if o.type!='MESH':continue
 n=o.name
 if n.startswith(('HomeArm_','WinterArm_')):
  sign=-1 if '_L' in n else 1
  for v in o.data.vertices:
   x,y,z=v.co; t=max(0.,min(1.,(z-1.37)/.12));inner=max(-1.,min(1.,(abs(x)-.24)/.072))
   v.co.z-=t*t*(.011+.028*max(inner,0.))
   if z<1.38:
    fold=.0035*math.sin(48*z+4*y)*math.exp(-((z-1.17)/.14)**2)
    v.co.x+=sign*fold;v.co.y+=fold*math.sin(16*y)
 elif n.startswith(('HomeLeg_','WinterLeg_')) and not n.endswith('Pelvis'):
  for v in o.data.vertices:
   x,y,z=v.co;fold=.004*math.sin(53*z+5*x)*math.exp(-((z-.53)/.12)**2);v.co.y+=fold

def handframe(s):
 lab='l' if s>0 else 'r';w=joint('joint-'+lab+'-hand');tip=sum((joint('joint-'+lab+'-finger-'+str(k)+'-4') for k in (2,3,4,5)),Vector())/4
 d=(tip-w).normalized();x=(Vector((1,0,0))-d*d.x).normalized();n=x.cross(d).normalized();return w,d,x,n

def hand_piece(name,s,origin,dest_d,dest_x,mat,bone=None,factor=1.,cuff=0.15):
 w,d,x,n=handframe(s); dest_n=dest_x.cross(dest_d).normalized()
 def pred(p):return (p-w).dot(d)>=-cuff and p.x*s>3.9
 def trans(p):
  r=p-w;return origin+factor*scale*(dest_x*r.dot(x)+dest_d*r.dot(d)+dest_n*r.dot(n))
 return make(name,pred,trans,mat,bone)
for label,s in [('L',-1),('R',1)]:
 for prefix,mat,k in [('Bare',skin,1.),('Glove',navy,1.10)]:
  hand_piece(prefix+'Hand_'+label,s,Vector((s*.30,.025,.92)),Vector((0,0,-1)),Vector((1,0,0)),mat,'hand_'+label,k,.30)
# Keep old rig and all modular layers exactly named, export binary only from rig scene.
bpy.ops.object.select_all(action='SELECT');bpy.context.view_layer.objects.active=rig
bpy.ops.export_scene.gltf(filepath=str(P/'game/assets/nathan_body.glb'),export_format='GLB',use_selection=True,export_skins=True,export_animations=False)
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_Nathan_Anatomy.blend'))
# First-person interaction mesh: true joined five-finger topology, scaled in metre units.
# Retain logical palm origin and sleeve position from previous asset.
bpy.ops.object.select_all(action='DESELECT')
fp=hand_piece('NathanRightHand',1,Vector((0,-.055,0)),Vector((0,1,0)),Vector((1,0,0)),skin,None,1.,.45)
def sleeve(name,rings,mat):
 v=[];f=[];N=32
 for y,rx,rz in rings:
  for i in range(N):
   t=i*math.tau/N;v.append((rx*math.cos(t),y,rz*math.sin(t)))
 for j in range(len(rings)-1):
  for i in range(N):f.append((j*N+i,j*N+(i+1)%N,(j+1)*N+(i+1)%N,(j+1)*N+i))
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(v,[],f);mesh.update();mesh.materials.append(mat)
 uv=mesh.uv_layers.new(name='ClothUV')
 for p in mesh.polygons:
  p.use_smooth=True
  for l in p.loop_indices:
   idx=mesh.loops[l].vertex_index;j,i=divmod(idx,N);uv.data[l].uv=(i/N,j/(len(rings)-1))
 obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj);return obj
cuff=sleeve('Knitted wrist cuff',[(-.11,.041,.034),(-.082,.04,.031),(-.056,.039,.030)],dark)
arm=sleeve('Winter fabric sleeve',[(-.38,.059,.048),(-.28,.059,.044),(-.18,.05,.041),(-.10,.044,.035)],navy)
for o in [fp,cuff,arm]:o.select_set(True)
bpy.context.view_layer.objects.active=fp
bpy.ops.export_scene.gltf(filepath=str(P/'game/assets/hand_right.glb'),export_format='GLB',use_selection=True,export_animations=False)
for o in list(bpy.context.scene.objects):
 if o not in [fp,cuff,arm]:bpy.data.objects.remove(o,do_unlink=True)
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_Nathan_InteractionHand.blend'))
print('NATHAN_ANATOMY_EXPORT_OK')
