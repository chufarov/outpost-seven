"""Original metre-scale body rig and modular winter/home apparel for first person.
Not a scanned human. Source meshes, seam geometry and weights remain editable."""
import bpy, math, random, bmesh
from pathlib import Path
from mathutils import Vector
P=Path(__file__).resolve().parents[1]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def B(v):return (v[0],-v[2],v[1])
def mat(n,c,rough=.85):
 m=bpy.data.materials.new(n);m.use_nodes=True;m.diffuse_color=(*c,1);p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough;return m
def texture(m,key,normal=True):
 nt=m.node_tree;bs=nt.nodes.get('Principled BSDF');im=bpy.data.images.load(str(P/'art_source/textures'/('nathan_'+key+'_albedo.png')),check_existing=True);im.pack();tex=nt.nodes.new('ShaderNodeTexImage');tex.image=im;nt.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
 if normal:
  nimg=bpy.data.images.load(str(P/'art_source/textures/nathan_weave_normal.png'),check_existing=True);nimg.colorspace_settings.name='Non-Color';nimg.pack();t=nt.nodes.new('ShaderNodeTexImage');t.image=nimg;n=nt.nodes.new('ShaderNodeNormalMap');n.inputs['Strength'].default_value=.35;nt.links.new(t.outputs['Color'],n.inputs['Color']);nt.links.new(n.outputs['Normal'],bs.inputs['Normal'])
home=mat(' charcoal wool',(.12,.14,.15));pant=mat('flannel trousers',(.065,.086,.10));navy=mat('winter nylon',(.025,.045,.086));orange=mat('expedition orange',(.83,.27,.034));silver=mat('reflective tape',(.56,.60,.63),.45);rubber=mat('boot rubber',(.027,.030,.034));skin=mat('skin',(.42,.27,.19));dark=mat('knit cuffs and zipper',(.032,.036,.038));lace=mat('lace',(.15,.16,.18))
for m,k in [(home,'home'),(pant,'pants'),(navy,'navy'),(orange,'orange'),(silver,'reflect'),(rubber,'rubber'),(skin,'skin'),(dark,'dark'),(lace,'lace')]:texture(m,k,k not in ['skin','reflect'])
bones={'pelvis':((0,.94,0),(0,1.08,0),None),'spine':((0,1.08,0),(0,1.45,0),'pelvis'),'neck':((0,1.45,0),(0,1.66,0),'spine'),'head':((0,1.66,0),(0,1.84,0),'neck')}
for side,x in [('L',-.115),('R',.115)]:
 bones['thigh_'+side]=((x,.96,0),(x,.54,0),'pelvis');bones['shin_'+side]=((x,.54,0),(x,.105,0),'thigh_'+side);bones['foot_'+side]=((x,.105,0),(x,.08,-.21),'shin_'+side)
 sx=-.24 if side=='L' else .24;ex=-.29 if side=='L' else .29;wx=-.30 if side=='L' else .30
 bones['upper_'+side]=((sx,1.48,0),(ex,1.17,0),'spine');bones['lower_'+side]=((ex,1.17,0),(wx,.91,-.025),'upper_'+side);bones['hand_'+side]=((wx,.91,-.025),(wx,.79,-.025),'lower_'+side)
arm=bpy.data.armatures.new('Nathan 185cm skeleton');rig=bpy.data.objects.new('NathanRig',arm);bpy.context.collection.objects.link(rig);bpy.context.view_layer.objects.active=rig;rig.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
for name,(a,b,parent) in bones.items():
 o=arm.edit_bones.new(name);o.head=B(a);o.tail=B(b)
 if parent:o.parent=arm.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT');rig.hide_render=False;rig.show_in_front=True
def attach(o,weights):
 for n,ids in weights.items():
  g=o.vertex_groups.new(name=n)
  for i,w in ids:
   if w>0:g.add([i],w,'REPLACE')
 md=o.modifiers.new('Skin to Nathan','ARMATURE');md.object=rig;o.parent=rig
 return o
def loft(n,rings,mats,ids,weight,steps=32):
 # cx,y,cz,rx,rz; stable, subtle folds modelled in silhouette.
 verts=[];faces=[];w={}
 for j,(cx,y,cz,rx,rz) in enumerate(rings):
  for i in range(steps):
   t=i*math.tau/steps;k=1+.027*math.sin(5*t+j*1.35)+.015*math.cos(9*t-j*.6)
   idx=len(verts);verts.append(B((cx+rx*k*math.cos(t),y,cz+rz*k*math.sin(t))))
   for name,f in weight(y).items():w.setdefault(name,[]).append((idx,f))
 for j in range(len(rings)-1):
  for i in range(steps):faces.append((j*steps+i,j*steps+(i+1)%steps,(j+1)*steps+(i+1)%steps,(j+1)*steps+i))
 faces.extend([tuple(reversed(range(steps))),tuple(range((len(rings)-1)*steps,len(rings)*steps))])
 mesh=bpy.data.meshes.new(n);mesh.from_pydata(verts,[],faces);mesh.update()
 uv=mesh.uv_layers.new(name='ClothUV')
 for poly in mesh.polygons:
  segs=[mesh.loops[i].vertex_index%steps for i in poly.loop_indices];seam=0 in segs and steps-1 in segs
  for i in poly.loop_indices:
   j,k=divmod(mesh.loops[i].vertex_index,steps);u=(k+steps if seam and k==0 else k)/steps;v=(rings[j][1]-rings[0][1])*3.5;uv.data[i].uv=(u*3.,v)
 bm=bmesh.new();bm.from_mesh(mesh);bmesh.ops.recalc_face_normals(bm,faces=bm.faces);bm.to_mesh(mesh);bm.free()
 o=bpy.data.objects.new(n,mesh);bpy.context.collection.objects.link(o)
 for m in mats:mesh.materials.append(m)
 for i,p in enumerate(mesh.polygons):p.material_index=ids[min(i//steps,len(ids)-1)];p.use_smooth=True
 return attach(o,w)
def rigid_box(n,centre,dims,material,bone,bevel=.012):
 bpy.ops.mesh.primitive_cube_add(size=1,location=B(centre));o=bpy.context.object;o.name=n;o.dimensions=(dims[0],dims[2],dims[1]);bpy.ops.object.transform_apply(location=True,rotation=False,scale=True)
 o.data.materials.append(material);m=o.modifiers.new('edge seams','BEVEL');m.width=bevel;m.segments=3;bpy.ops.object.modifier_apply(modifier=m.name)
 return attach(o,{bone:[(i,1.) for i in range(len(o.data.vertices))]})
def mix(ya,center,band,a,b):
 t=max(0,min(1,(ya-center+band)/(2*band)));return {a:1-t,b:t}
def torso_weight(y):return mix(y,1.08,.12,'pelvis','spine')
for lab,coat in [('Home',False),('Winter',True)]:
 f=1.15 if coat else 1.
 rings=[(0,.92,0,.175*f,.11*f),(0,.96,0,.21*f,.127*f),(0,1.04,0,.205*f,.125*f),(0,1.16,0,.192*f,.125*f),(0,1.28,-.015,.207*f,.139*f),(0,1.39,-.006,.215*f,.137*f),(0,1.48,0,.215*f,.125*f),(0,1.54,0,.14*f,.085*f),(0,1.58,0,.075,.061)]
 loft(lab+'Torso',rings,[navy,orange,silver] if coat else [home,dark],[0,0,0,0,0,2,1,1] if coat else [0]*8,torso_weight)
 if coat:
  rigid_box('WinterTorso_Zipper',(0,1.25,-.159),(.011,.57,.006),dark,'spine',.003)
  for x in [-.127,.127]:
   rigid_box('WinterTorso_Pocket',(x,1.12,-.141),(.103,.14,.020),navy,'spine',.009);rigid_box('WinterTorso_Seal',(x,1.185,-.154),(.10,.012,.007),orange,'spine',.003)
 for side,x,sgn in [('L',-.115,-1),('R',.115,1)]:
  def lw(y):return mix(y,.54,.12,'shin_'+side,'thigh_'+side)
  loft(lab+'Leg_'+side,[(x,.13,0,.071*f,.067*f),(x,.25,.006,.076*f,.075*f),(x,.39,.005,.086*f,.083*f),(x,.53,-.01,.087*f,.088*f),(x,.65,.005,.092*f,.091*f),(x,.79,.01,.101*f,.10*f),(x,.96,0,.108*f,.111*f)],[navy if coat else pant, silver],[0,0,0,0,0,0],lw)
  # boots and indoor shoes have modelled sole, ankle, toe and laces.
  loft(lab+'Foot_'+side,[(x,.023,-.071,.102*f,.179*f),(x,.043,-.071,.106*f,.182*f),(x,.078,-.061,.102*f,.162*f),(x,.128,-.021,.087*f,.105*f),(x,.19 if coat else .12,0,.077*f,.083*f)],[rubber,navy if coat else home],[0,0,1,1],lambda y:{'foot_'+side:1.})
  for j in range(3):rigid_box(lab+'Foot_'+side+'_lace'+str(j),(x,.10+j*.013,-.092+j*.018),(.09,.008,.009),lace,'foot_'+side,.003)
  a=sgn*.24;e=sgn*.29;w=sgn*.30
  def aw(y):return mix(y,1.17,.09,'lower_'+side,'upper_'+side)
  loft(lab+'Arm_'+side,[(w,.92,-.025,.046*f,.050*f),(w,1.01,-.02,.054*f,.059*f),(e,1.15,0,.063*f,.065*f),(e,1.23,0,.065*f,.067*f),(a,1.38,0,.075*f,.082*f),(a,1.49,0,.072*f,.077*f)],[navy if coat else home,silver,orange],[0,0,1 if coat else 0,0,2 if coat else 0],aw)
  for index,lab2 in enumerate(['Bare','Glove']):
   k=1.2 if index else 1.
   loft(lab2+'Hand_'+side,[(w,.782,-.025,.034*k,.026*k),(w,.825,-.023,.047*k,.034*k),(w,.882,-.023,.044*k,.031*k),(w,.92,-.025,.035*k,.03*k)],[navy if index else skin],[0,0,0],lambda y:{'hand_'+side:1})
# Head geometry only used for shadow; not shown through first-person camera.
loft('ShadowHead',[(0,1.57,0,.065,.060),(0,1.64,0,.082,.079),(0,1.72,-.01,.093,.10),(0,1.80,0,.085,.092),(0,1.85,0,.025,.02)],[skin],[0,0,0,0],lambda y:{'head':1})
rig.select_set(True);bpy.context.view_layer.objects.active=rig
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=str(P/'game/assets/nathan_body.glb'),export_format='GLB',use_selection=True,export_skins=True,export_animations=False)
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_Nathan_Body.blend'));print('NATHAN_BODY_OK')
