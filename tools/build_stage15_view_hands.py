"""Reuse actual fitted Stage09 glove sculpt; new bare human hand and sewn sleeve from Stage15 anatomy, same 18-bone rig.
Additional authored finger/gesture clips derived from existing validated poses, not mocap.
"""
import bpy,math,collections
from pathlib import Path
from mathutils import Vector,Matrix,Quaternion
P=Path(__file__).resolve().parents[1];r=bpy.data.objects['Stage07_AnatomicalHandRig'];s=bpy.context.scene
# Keep validated original clips and add distinct fingertip tasks from actual poses. Sample base curves at contact.
original={a.name:a for a in bpy.data.actions}
# Finger quaternions sampled from authored source clips at frame 18; blending to relaxed allows index/thumb opposition.
def pose_at(act,frame):
 r.animation_data.action=None
 for b in r.pose.bones:b.rotation_mode="XYZ";b.rotation_euler=(0,0,0);b.location=(0,0,0);b.scale=(1,1,1)
 r.animation_data.action=act;s.frame_set(frame);bpy.context.view_layer.update();return {b.name:(b.rotation_euler.to_quaternion(),b.location.copy(),b.scale.copy()) for b in r.pose.bones}
neutral=pose_at(original['RescueGrip'],1)
for name,base,blend in [('ButtonPress','RadioGrip',{'Index':.10,'Middle':.70,'Ring':.85,'Little':.90,'Thumb':.48}),('PinchGrip','MugGrip',{'Index':.62,'Middle':.31,'Ring':.38,'Little':.40,'Thumb':.96}),('DoorGrip','HandlebarGrip',{'Index':.88,'Middle':.92,'Ring':1.,'Little':.95,'Thumb':.80}),('CarryGrip','RescueGrip',{'Index':.72,'Middle':.91,'Ring':.96,'Little':.98,'Thumb':.68}),('RopeGrip','RescueGrip',{'Index':.95,'Middle':1.,'Ring':1.,'Little':.96,'Thumb':1.}),('ThrottleGrip','HandlebarGrip',{'Index':.90,'Middle':1.,'Ring':1.,'Little':1.,'Thumb':.56})]:
 base_pose=pose_at(original[base],18);act=bpy.data.actions.new(name);act.use_fake_user=True;r.animation_data.action=act
 for frame,t in [(1,0.),(7,.30),(13,.81),(18,1.),(24,1.),(30,.45),(36,0.)]:
  for b in r.pose.bones:
   n=b.name;pref=n.split('_')[0];q=blend.get(pref,1.);a,l0,s0=neutral[n];z,l1,s1=base_pose[n];b.rotation_mode='XYZ';b.rotation_euler=a.slerp(z,t*q).to_euler('XYZ');b.location=l0.lerp(l1,t);b.scale=s0.lerp(s1,t);b.keyframe_insert('rotation_euler',frame=frame,group=n);b.keyframe_insert('location',frame=frame,group=n)
 print('NEW_HAND_CLIP',name)
# Darken navy material subtly toward new coat; keep color/normal/ORM atlas and actual seams.
for mat in bpy.data.materials:
 if mat.name=='Stage07 insulated woven shell':
  bs=mat.node_tree.nodes.get('Principled BSDF')
  if bs and not bs.inputs['Base Color'].is_linked:bs.inputs['Base Color'].default_value=(.022,.045,.080,1)
# Export glove as default arm asset, original original Blender preserved.
def export(path,objects):
 bpy.ops.object.select_all(action='DESELECT');r.select_set(True)
 for o in objects:o.select_set(True)
 bpy.context.view_layer.objects.active=r;r.animation_data.action=original['RescueGrip'];s.frame_set(1)
 bpy.ops.export_scene.gltf(filepath=str(P/'game/assets'/path),export_format='GLB',use_selection=True,export_skins=True,export_animations=True,export_animation_mode='ACTIONS',export_materials='EXPORT',export_image_format='AUTO')
glove=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('Stage09_')];export('winter_right_view_stage15.glb',glove)
# Load fitted Main model, use authentic bare skin and actual sewn home sleeve, transferred into identical view rig.
with bpy.data.libraries.load(str(P/'art_source/OutpostSeven_Nathan_Character_Stage15.blend'),link=False) as (src,dst):dst.objects=['NathanRig','BareHand_R','HomeArm_R']
loaded=[o for o in dst.objects if o];body=next(o for o in loaded if o.type=='ARMATURE');meshes=[o for o in loaded if o.type=='MESH'];target=r.data.bones;source=body.data.bones
sw=source['hand_R'].head_local;tw=target['Palm'].head_local;sd=(source['finger3_1_R'].head_local-sw).normalized();td=(target['Middle_1'].head_local-tw).normalized();sc=source['finger5_1_R'].head_local-source['finger2_1_R'].head_local;sc=(sc-sd*sd.dot(sc)).normalized();tc=target['Little_1'].head_local-target['Index_1'].head_local;tc=(tc-td*td.dot(tc)).normalized();M=Matrix((td,tc,td.cross(tc))).transposed()@Matrix((sd,sc,sd.cross(sc)))
def base(x):return tw+M@(x-sw)
def seg(a,b,c,d):
 u=b-a;v=d-c;q=u.rotation_difference(v);axis=u.normalized();ratio=v.length/max(u.length,1e-6)
 return lambda x:c+q@(x-a+axis*(x-a).dot(axis)*(ratio-1.))
mapname={};trans={}
for bone in source:
 n=bone.name
 if n in ['hand_R'] or n.startswith('metacarpal'):t='Palm'
 elif n.startswith('finger') and n.endswith('_R'):
  parts=n.split('_');i=int(parts[0].removeprefix('finger'));t=['Thumb','Index','Middle','Ring','Little'][i-1]+'_'+parts[1]
 elif n in ('lower_R','forearm_twist_R'):t='Forearm'
 elif n in ('upper_R','upper_twist_R','clavicle_R','spine','upper_chest','chest'):t='UpperArm'
 else:continue
 mapname[n]=t
 if n in ('upper_R','lower_R','hand_R') or n.startswith('finger'):
  a,b=base(bone.head_local),base(bone.tail_local);c,d=target[t].head_local,target[t].tail_local
  if n=='hand_R':trans[n]=base
  else:
   g=seg(a,b,c,d);trans[n]=lambda x,g=g:g(base(x))
for n,t in mapname.items():
 if n not in trans:trans[n]=trans['upper_R'] if t=='UpperArm' else trans['lower_R'] if t=='Forearm' else base
out=[]
for o in meshes:
 bpy.context.collection.objects.link(o);o.name='Stage15_BareHand' if 'Bare' in o.name else 'Stage15_HomeSleeve';o.parent=r;o.matrix_basis=Matrix.Identity(4);o.matrix_parent_inverse=Matrix.Identity(4)
 for md in list(o.modifiers):o.modifiers.remove(md)
 groups={g.index:g.name for g in o.vertex_groups};ww=[]
 for v in o.data.vertices:
  co=v.co.copy();val=Vector();weight=0.;gs=collections.defaultdict(float)
  for g in v.groups:
   key=groups[g.group]
   if key not in mapname:continue
   val+=trans[key](co)*g.weight;weight+=g.weight;gs[mapname[key]]+=g.weight
  v.co=val/weight if weight>1e-5 else base(co);ww.append({k:w/weight for k,w in gs.items()} if weight else {'Palm':1.})
 o.vertex_groups.clear();gs={}
 for i,w in enumerate(ww):
  for k,v in w.items():
   if k not in gs:gs[k]=o.vertex_groups.new(name=k)
   gs[k].add([i],v,'REPLACE')
 md=o.modifiers.new('View hand anatomical weights','ARMATURE');md.object=r;out.append(o)
bpy.data.objects.remove(body,do_unlink=True)
export('hand_right_stage15.glb',out)
# Complete editable Blender file includes winter and bare sets; no reference mesh becomes a runtime asset.
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_Nathan_ViewHands_Stage15.blend'))
print('STAGE15_VIEW_HANDS_OK',len(bpy.data.actions))
