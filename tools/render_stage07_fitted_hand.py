"""Real modest-size Blender Cycles evidence for fitted Stage07 prototype."""
import bpy,sys
from pathlib import Path
from mathutils import Vector
P=Path(__file__).resolve().parents[1];OUT=P/'docs/captures07'/('character_experiment_refined' if 'refined' in bpy.data.filepath else 'character_experiment');OUT.mkdir(parents=True,exist_ok=True)
s=bpy.context.scene
# Do not show actual reference skin in final renders. Its mesh stays in source.
for o in bpy.data.objects:
 if o.name.startswith('FitReference_'):o.hide_render=True
for o in list(s.objects):
 if o.type in ('LIGHT','CAMERA'):bpy.data.objects.remove(o,do_unlink=True)
s.render.engine='CYCLES';s.render.film_transparent=False;s.cycles.samples=16;s.cycles.use_denoising=False;s.cycles.device='CPU';s.render.resolution_x=720;s.render.resolution_y=540;s.render.resolution_percentage=100;s.render.image_settings.file_format='PNG';s.view_settings.view_transform='AgX';s.view_settings.look='AgX - Medium High Contrast'
w=bpy.data.worlds.new('Stage07 studio neutral');w.use_nodes=True;w.node_tree.nodes['Background'].inputs['Color'].default_value=(.23,.25,.27,1);w.node_tree.nodes['Background'].inputs['Strength'].default_value=.40;s.world=w
def area(name,pos,energy,size,target=(0,-.08,.025)):
 d=bpy.data.lights.new(name,'AREA');d.energy=energy;d.shape='DISK';d.size=size;o=bpy.data.objects.new(name,d);s.collection.objects.link(o);o.location=pos;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
area('Soft daylight',(.18,-.16,.60),12,.48);area('Fill',(-.45,-.08,.28),8,.44);area('Rim',(.08,.47,.40),11,.30);area('Palm fill',(.06,.03,-.40),8,.45)
d=bpy.data.cameras.new('Studio');cam=bpy.data.objects.new('Studio',d);s.collection.objects.link(cam);s.camera=cam;d.type='ORTHO'
views=[('01_dorsal_complete',(.36,-.10,.65),(0,-.105,.025),.72,1),('02_palm_detail',(.05,.07,-.48),(0,.055,.006),.30,1),('03_grip_actual',(.32,.08,.28),(0,.035,.01),.31,18)]
if '--quick' in sys.argv:s.cycles.samples=12;s.render.resolution_x=640;s.render.resolution_y=480
for name,pos,target,scale,frame in views:
 s.frame_set(frame);cam.location=pos;cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler();d.ortho_scale=scale;s.render.filepath=str(OUT/(name+'.png'));bpy.ops.render.render(write_still=True);print('STAGE07_STUDIO',name,flush=True)
