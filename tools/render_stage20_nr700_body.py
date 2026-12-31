import bpy, math, sys
from pathlib import Path
from mathutils import Vector
P=Path(__file__).resolve().parents[1]
which=sys.argv[-1]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def imp(name,p=(0,0,0)):
 bpy.ops.import_scene.gltf(filepath=str(P/'game/assets'/name)); o=list(bpy.context.selected_objects)
 for x in o:
  if x.parent is None:x.location+=Vector((p[0],-p[2],p[1]))
imp('nr700_body_stage20.glb' if which=='after' else 'nr700_body.glb')
for name,p in [('nr700_ski_l',(-.42,.20,.73)),('nr700_ski_r',(.42,.20,.73)),('nr700_bar',(0,1.04,.33)),('nr700_tread',(0,.044,-1.24))]:
 imp(name+'.glb',p)
# Repeat same static original suspension in studio proof? New runtime moves independently and excluded.
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.015));o=bpy.context.object;m=bpy.data.materials.new('Studio');m.diffuse_color=(.25,.28,.31,1);o.data.materials.append(m)
def point(o,target):o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
for p,power,size in [((3,-3,6),1800,5),((-4,-1,3),1200,4),((1,5,4),1600,5)]:
 bpy.ops.object.light_add(type='AREA',location=p);o=bpy.context.object;o.data.energy=power;o.data.shape='DISK';o.data.size=size;point(o,(0,0,.7))
bpy.ops.object.camera_add(location=(4,-4.8,2.65));c=bpy.context.object;point(c,(0,0,.64));c.data.lens=50
s=bpy.context.scene;s.camera=c;s.world.color=(.20,.20,.20);s.render.engine='BLENDER_EEVEE_NEXT';s.render.resolution_x=1280;s.render.resolution_y=720;s.render.resolution_percentage=100;s.render.image_settings.file_format='PNG';s.render.filepath=str(P/'docs/captures20_vehicle'/f'body_studio_{which}.png')
bpy.ops.render.render(write_still=True)
