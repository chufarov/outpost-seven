"""Reproducible real Blender studio and environment lighting proof."""
import bpy,sys,math
from pathlib import Path
from mathutils import Vector
P=Path(__file__).resolve().parents[1]
old=False
OUT=P/'docs/captures15/studio_hands';OUT.mkdir(parents=True,exist_ok=True)
s=bpy.context.scene
for o in bpy.data.objects:
 if o.name.startswith('FitReference_'):o.hide_render=True
for o in list(s.objects):
 if o.type in ('LIGHT','CAMERA'):bpy.data.objects.remove(o,do_unlink=True)
s.render.engine='CYCLES';s.cycles.samples=40;s.cycles.use_denoising=False;s.cycles.device='CPU'
s.render.resolution_x=960;s.render.resolution_y=720;s.render.resolution_percentage=100;s.render.image_settings.file_format='PNG'
s.view_settings.view_transform='AgX';s.view_settings.look='AgX - Medium High Contrast'
w=bpy.data.worlds.new('Stage09 neutral');w.use_nodes=True;s.world=w;bg=w.node_tree.nodes['Background'];bg.inputs['Color'].default_value=(.105,.12,.15,1);bg.inputs['Strength'].default_value=.60
lights=[]
def area(name,pos,energy,size,color=(1,1,1),target=(0,-.08,.025)):
 d=bpy.data.lights.new(name,'AREA');d.energy=energy;d.shape='DISK';d.size=size;d.color=color;o=bpy.data.objects.new(name,d);s.collection.objects.link(o);o.location=pos;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler();lights.append(d)
area('Soft daylight',(.18,-.16,.60),12,.48);area('Fill',(-.45,-.08,.28),8,.44);area('Rim',(.08,.47,.40),11,.30);area('Palm fill',(.06,.03,-.40),8,.45)
d=bpy.data.cameras.new('Studio');cam=bpy.data.objects.new('Studio',d);s.collection.objects.link(cam);s.camera=cam;d.type='ORTHO'
views=[('01_dorsal_complete',(.36,-.10,.65),(0,-.105,.025),.72,1,'neutral'),('02_palm_detail',(.05,.07,-.48),(0,.055,.006),.30,1,'neutral'),('03_grip_actual',(.32,.08,.28),(0,.035,.01),.31,18,'neutral'),('04_wrist_detail',(.13,-.11,.34),(0,-.067,.025),.21,1,'neutral'),('05_cold_handlebar',(.29,.09,.26),(0,.02,.02),.38,18,'cold'),('06_warm_mug_grip',(.22,.03,.35),(0,-.03,.02),.40,18,'warm'),('07_full_arm',(.39,-.17,.73),(0,-.21,.025),.96,1,'neutral'),('08_elbow_flex',(.45,-.08,.56),(0,-.32,-.05),.78,18,'elbow'),('09_bare_hand',(.20,.08,.38),(0,.043,.005),.35,1,'bare'),('10_bare_mug_grip',(.22,.03,.35),(0,.03,.02),.38,18,'bare_mug'),('11_button_press',(.32,.08,.28),(0,.035,.01),.31,18,'button'),('12_rope_grip',(.32,.08,.28),(0,.035,.01),.31,18,'rope')]
if '--quick' in sys.argv:s.cycles.samples=52;s.render.resolution_x=768;s.render.resolution_y=576
rig=next(o for o in s.objects if o.type=='ARMATURE')
only=next((x.split('=',1)[1] for x in sys.argv if x.startswith('--only=')),None)
if only:views=[v for v in views if v[0] in only.split(',')]
for name,pos,target,scale,frame,mode in views:
 rig.animation_data.action=None
 for bone in rig.pose.bones:bone.rotation_mode="XYZ";bone.rotation_euler=(0,0,0);bone.location=(0,0,0);bone.scale=(1,1,1)
 for o in bpy.data.objects:
  if o.type=='MESH':o.hide_render=(o.name.startswith('FitReference_') or (o.name.startswith('Stage09_') and mode.startswith('bare')) or (o.name.startswith('Stage15_') and not mode.startswith('bare')))
 if mode=='cold':lights[0].color=(.58,.73,1);lights[1].color=(.68,.78,1);lights[2].color=(.75,.84,1);rig.animation_data.action=bpy.data.actions.get('HandlebarGrip') or rig.animation_data.action
 elif mode=='warm':lights[0].color=(1,.72,.44);lights[1].color=(1,.83,.63);lights[2].color=(.76,.86,1);rig.animation_data.action=bpy.data.actions.get('MugGrip') or rig.animation_data.action
 else:
  for light in lights:light.color=(1,1,1)
  rig.animation_data.action=bpy.data.actions.get('ElbowFlex' if mode=='elbow' else 'MugGrip' if mode=='bare_mug' else 'ButtonPress' if mode=='button' else 'RopeGrip' if mode=='rope' else 'RescueGrip')
 s.frame_set(frame);cam.location=pos;cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler();d.ortho_scale=scale;s.render.filepath=str(OUT/(name+'.png'));bpy.ops.render.render(write_still=True);print('STAGE09_STUDIO',name,flush=True)
