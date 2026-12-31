"""Actual Blender studio renders for stage 06, no generated images."""
import bpy, math, sys
from pathlib import Path
from mathutils import Vector
P=Path(__file__).resolve().parents[1]
OUT=P/'docs/captures06/studio';OUT.mkdir(parents=True,exist_ok=True)
s=bpy.context.scene
s.render.engine='CYCLES';s.cycles.samples=96;s.cycles.use_denoising=False;s.cycles.device='CPU'
s.render.resolution_x=1920;s.render.resolution_y=1080;s.render.resolution_percentage=100
s.render.image_settings.file_format='PNG';s.view_settings.view_transform='AgX';s.view_settings.look='AgX - Medium High Contrast';s.view_settings.exposure=-.25
w=bpy.data.worlds.new('Studio neutral');w.use_nodes=True;w.node_tree.nodes['Background'].inputs['Color'].default_value=(.19,.21,.23,1);w.node_tree.nodes['Background'].inputs['Strength'].default_value=.33;s.world=w
def area(name,pos,energy,size,target=(0,-.08,.025)):
 d=bpy.data.lights.new(name,'AREA');d.energy=energy;d.shape='DISK';d.size=size;o=bpy.data.objects.new(name,d);s.collection.objects.link(o);o.location=pos;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
area('Large softbox',(.18,-.16,.60),11,.48);area('Fill',(-.45,-.08,.28),7,.44);area('Rim',(.08,.47,.40),12,.30);area('Palm fill',(.06,.03,-.40),6,.45)
d=bpy.data.cameras.new('Studio');cam=bpy.data.objects.new('Studio',d);s.collection.objects.link(cam);s.camera=cam;d.type='ORTHO'
views=[
 ('01_right_sleeve_dorsal',(0.36,-.10,.65),(0,-.115,.025),.64,1),
 ('02_glove_dorsal',(.05,.06,.48),(0,.008,.025),.30,1),
 ('03_glove_palm',(.05,.04,-.48),(0,.008,.023),.30,1),
 ('04_cuff_closeup',(.20,-.16,.31),(0,-.108,.033),.18,1),
 ('05_articulated_grip',(.30,.08,.28),(0,.015,.015),.30,18)]
if '--preview' in sys.argv:views=views[:1];s.render.resolution_percentage=50;s.cycles.samples=12
if '--quick-studio' in sys.argv:views=[views[0],views[2],views[4]];s.cycles.samples=36
if '--eevee' in sys.argv:
 s.render.engine='BLENDER_EEVEE_NEXT';OUT=P/'docs/captures06/eevee';OUT.mkdir(parents=True,exist_ok=True)
 views=views[1:] if '--all' not in sys.argv else views
for name,pos,target,scale,frame in views:
 s.frame_set(frame);cam.location=pos;cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler();d.ortho_scale=scale;s.render.filepath=str(OUT/(name+'.png'));bpy.ops.render.render(write_still=True);print('STUDIO',name,flush=True)
