import bpy, sys, math
from pathlib import Path
from mathutils import Vector
out=Path(sys.argv[sys.argv.index('--')+1]);out.mkdir(parents=True,exist_ok=True)
s=bpy.context.scene
# Keep the world, but no other camera lights or unrelated geometry.
for o in bpy.data.objects:
 if o.type in {'CAMERA','LIGHT'}:bpy.data.objects.remove(o,do_unlink=True)
 if o.type=='MESH':
  n=o.name; o.hide_render=n.startswith(('Home','Bare')) or n.endswith('_Tuck') or n.endswith('_SOURCE_ONLY')
s.render.engine='CYCLES';s.cycles.samples=32;s.cycles.use_denoising=False;s.cycles.device='CPU';s.render.resolution_percentage=100;s.render.image_settings.file_format='PNG';s.view_settings.view_transform='AgX';s.world.color=(.24,.24,.24)
world=s.world;world.use_nodes=True;world.node_tree.nodes.get('Background').inputs[0].default_value=(.24,.26,.29,1);world.node_tree.nodes.get('Background').inputs[1].default_value=.55
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,.005));plane=bpy.context.object;plane.name='StudioFloor';mat=bpy.data.materials.new('StudioFloor');mat.diffuse_color=(.17,.18,.20,1);plane.data.materials.append(mat)
def light(name,pos,power,size,color):
 d=bpy.data.lights.new(name,'AREA');d.energy=power;d.shape='DISK';d.size=size;d.color=color;o=bpy.data.objects.new(name,d);s.collection.objects.link(o);o.location=pos;o.rotation_euler=(Vector((0,0,1.05))-o.location).to_track_quat('-Z','Y').to_euler()
light('Key',(2.7,3.8,4.2),800,4.0,(1,.91,.80));light('Fill',(-3,1.8,2.4),650,3,(.76,.86,1));light('Rim',(1,-3,3.3),1000,3.0,(1,1,1))
c=bpy.data.cameras.new('Studio');cam=bpy.data.objects.new('Studio',c);s.collection.objects.link(cam);s.camera=cam;c.type='ORTHO'
for name,pos,focus,scale, dims in [('winter_front',(0,4,.99),(0,0,.96),2.08,(720,880)),('winter_back',(0,-4,.99),(0,0,.96),2.08,(720,880)),('winter_side',(4,0,.99),(0,0,.96),2.08,(720,880)),('head',(0,3,1.73),(0,.035,1.73),.39,(720,720)),('parka_close',(0,3,1.30),(0,0,1.30),.85,(960,800)),('hood_close',(0,-3,1.47),(0,-.10,1.47),.55,(960,720)),('boots_close',(2.4,1,.20),(0,0,.20),.51,(960,720)),('head_blink',(0,3,1.73),(0,.035,1.73),.39,(720,720)),('home_front',(0,4,.99),(0,0,.96),2.08,(720,880))]:
 only=next((x.split('=',1)[1] for x in sys.argv if x.startswith('--only=')),None)
 if only and name not in only.split(','):continue
 for o in bpy.data.objects:
  if o.type=='MESH' and o.data.shape_keys:
   for key in o.data.shape_keys.key_blocks:
    if key.name.startswith('eyeBlink'):key.value=1. if name=='head_blink' else 0.
 if name=='home_front':
  for o in bpy.data.objects:
   if o.type=='MESH':
    n=o.name;o.hide_render=n.startswith(('Winter','Glove','Fur','Parka','Rescue')) or n.endswith('_SOURCE_ONLY')
 cam.location=pos;cam.rotation_euler=(Vector(focus)-cam.location).to_track_quat('-Z','Y').to_euler();c.ortho_scale=scale;s.render.resolution_x,s.render.resolution_y=dims;s.render.filepath=str(out/(name+'.png'));bpy.ops.render.render(write_still=True)
