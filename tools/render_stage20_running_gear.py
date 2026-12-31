import bpy, math
from mathutils import Vector
from pathlib import Path
P=Path(__file__).resolve().parents[1]
bpy.ops.wm.open_mainfile(filepath=str(P/'art_source/OutpostSeven_NR700_Stage20_RunningGear.blend'))
def V(q):return Vector((q[0],-q[2],q[1]))
# Arrange individual components side by side for asset QA, not as a gameplay screenshot.
positions={'nr700_bar_stage20':((0,1.04,.33),(-.60,0,-.55)), 'nr700_ski_l_stage20':((-.42,.20,.73),(-.42,.18,.6)), 'nr700_ski_r_stage20':((.42,.20,.73),(-.12,.18,.6)), 'nr700_tread_stage20':((0,.044,-.4),(.77,.03,-.74)), 'nr700_strut_stage20':((.65,.45,.45),(.68,.56,.27)), 'nr700_link_stage20':((-.65,.45,.45),(1.0,.56,.27))}
for n,(a,b) in positions.items():
 for o in bpy.data.collections[n].objects:o.location+=V(b)-V(a)
bpy.ops.mesh.primitive_plane_add(size=200, location=(0,0,-.18));o=bpy.context.object;m=bpy.data.materials.new('Studio slate');m.diffuse_color=(.21,.23,.27,1);o.data.materials.append(m)
sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.samples=14;sc.cycles.use_denoising=False;sc.render.resolution_x=1280;sc.render.resolution_y=900;sc.render.resolution_percentage=100
sc.world=bpy.data.worlds.new('Neutral sky');sc.world.use_nodes=True;sc.world.node_tree.nodes.get('Background').inputs[0].default_value=(.24,.27,.33,1);sc.world.node_tree.nodes.get('Background').inputs[1].default_value=.5
for n,loc,power,size,col in [('Key',(-3,-4,5),700,4,(1,.94,.86)),('Fill',(3,3,4),750,3,(.81,.9,1))]:
 bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.name=n;l.data.energy=power;l.data.shape='DISK';l.data.size=size;l.data.color=col;l.rotation_euler=(-l.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add(location=(3.1,-4.2,3.8));c=bpy.context.object;c.rotation_euler=(Vector((.12,0,.2))-c.location).to_track_quat('-Z','Y').to_euler();c.data.type='ORTHO';c.data.ortho_scale=3.0;sc.camera=c
out=P/'docs/captures20';out.mkdir(exist_ok=True,parents=True);sc.render.filepath=str(out/'studio_running_gear.png');bpy.ops.render.render(write_still=True)
