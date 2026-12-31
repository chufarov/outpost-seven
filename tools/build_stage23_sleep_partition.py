"""Original 1.16 m wall-return privacy screen. Godot +Z runs from headwall to aisle.
Run: blender -b -P tools/build_stage23_sleep_partition.py
Keeps independently editable joinery in the .blend; exports a single static GLB.
"""
from pathlib import Path
from math import cos, sin, radians
import struct
import tempfile
import zlib

import bpy
import numpy as np

P = Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
texture_workspace = tempfile.TemporaryDirectory(prefix='o7-sleep-grain-')


def milled_pine():
    """Seamless, original kiln-dried pine. The UV length runs along tree fibres."""
    h, w = 512, 256
    v, u = np.mgrid[0:h, 0:w]/np.array([h,w])[:,None,None]
    tau = 2*np.pi
    warp = .004*np.sin(tau*(v+.77*u))+.002*np.cos(tau*(v*3+u))
    # Ring arcs passing around two small "eyes"; colour varies along each fibre.
    knot = np.zeros_like(u)
    for x, y, spread in ((.35,.27,.12),(.83,.74,.075)):
        dx = (u-x+.5)%1-.5; dy = (v-y+.5)%1-.5
        r = (dx/.085)**2+(dy/spread)**2
        warp += .24*dx*np.exp(-r)
        knot += np.exp(-5*r)
    phase = u+warp
    latewood = (.5+.5*np.cos(tau*(phase*21+.18*np.sin(tau*phase*4))))**7
    fine = (.5+.5*np.sin(tau*(phase*83+.16*np.sin(tau*(2*v+3*u)))))**3
    ray = np.sin(tau*(52*phase + .16*np.cos(tau*(4*v+u)))) * np.sin(tau*(v*6-u))
    rng = np.random.default_rng(20261224)
    tone = 4*np.sin(tau*(phase*4+.05*np.sin(tau*v))) - 14*latewood - 5*fine - 12*knot + 2.2*ray + rng.normal(0,.8,u.shape)
    rgb = np.clip(np.array([173,139,105])+tone[:,:,None]*np.array([1.0,1.08,1.12]),0,255).astype('uint8')
    def chunk(tag, data):
        return struct.pack('>I',len(data))+tag+data+struct.pack('>I',zlib.crc32(tag+data)&0xffffffff)
    png = b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(b'\0'+row.tobytes() for row in rgb),9))+chunk(b'IEND',b'')
    path=Path(texture_workspace.name)/'oiled_pine_stage23.png'; path.write_bytes(png)
    im=bpy.data.images.load(str(path)); im.pack()
    return im


def mat(name, colour, rough, metallic=0, image=None):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*colour,1)
    bs=m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=m.diffuse_color
    bs.inputs['Roughness'].default_value=rough;bs.inputs['Metallic'].default_value=metallic
    if image:
        tx=m.node_tree.nodes.new('ShaderNodeTexImage'); tx.image=image
        m.node_tree.links.new(tx.outputs['Color'],bs.inputs['Base Color'])
    return m


wood=mat('Clear oiled northern pine',(0.49,0.31,0.19),.54,image=milled_pine())
steel=mat('Charcoal satin powder coat',(.048,.060,.064),.48,.55)
screw=mat('Brushed stainless recessed fixings',(.34,.36,.38),.36,.81)

objects=[]
def board(name, centre, size, material, bevel, seed=0, yaw=0, length_axis=2):
    # Author in cabin metres; Blender local axes are X, -Z, Y of the Godot model.
    x,y,z=centre;dx,dy,dz=size
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,-z,y))
    ob=bpy.context.object; ob.name=name; ob.dimensions=(dx,dz,dy)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.data.materials.append(material)
    if material == wood:
        uv=ob.data.uv_layers.active
        for p in ob.data.polygons:
            n=list(p.normal);normal_axis=int(np.argmax(np.abs(n)))
            for li in p.loop_indices:
                q=ob.data.vertices[ob.data.loops[li].vertex_index].co
                if normal_axis==length_axis:
                    short=[j for j in range(3) if j!=normal_axis]
                    a,b=q[short[0]]*3.1,q[short[1]]*2.7
                else:
                    a=q[3-length_axis-normal_axis]*2.8
                    b=q[length_axis]*.57
                uv.data[li].uv=((seed*.61803398875)%1+a,(seed*.2360679775)%1+b)
    if yaw: ob.rotation_euler.z=radians(yaw)
    be=ob.modifiers.new('Planed arrises','BEVEL');be.width=bevel;be.segments=2
    be.harden_normals=True
    ob.modifiers.new('Weighted corner normals','WEIGHTED_NORMAL')
    objects.append(ob);return ob


# Rubber-isolated floor shoes keep endgrain and bottom rail above the wet floor.
# Wall end is scribed into the rear lining, near end is self-supporting.
for i,z in enumerate((.036,1.124)):
    board('Shoe %02d - concealed anchors'%i,(0,.020,z),(.072,.040,.072),steel,.003)
    board('Shoe %02d - timber socket'%i,(0,.054,z),(.067,.041,.067),steel,.002)
    board('End stile %02d'%i,(0,.859,z),(.063,1.607,.063),wood,.0048,i+3)
board('Top cap / bullnose front',(0,1.653,.58),(.070,.054,1.156),wood,.007,8,length_axis=1)
board('Mortised sill rail',(0,.203,.58),(.055,.062,1.089),wood,.0035,6,length_axis=1)
# Thin long fins are angled obliquely to the bedroom rather than flat bars:
# partial visual privacy without darkening the side of the cabin.
for i in range(12):
    z=.114+i*(.932/11)
    board('Louver %02d - set into mortises'%(i+1),(0,.93,z),(.056,1.403,.033),
          wood,.0033,10+i,yaw=22)
for iz,z in enumerate((.036,1.124)):
    for side in (-1,1):
        for iy,y in enumerate((.203,1.640)):
            bpy.ops.mesh.primitive_cylinder_add(vertices=12,radius=.0062,depth=.0016,
                location=(side*.0320,-z,y),rotation=(0,radians(90),0))
            ob=bpy.context.object;ob.name='Dowel cover %d %d %d'%(iz,side,iy)
            ob.data.materials.append(screw);objects.append(ob)
# Save editable, individual bevelled pieces first.
source=P/'art_source'/'OutpostSeven_Stage23_SleepPartition.blend'
target=P/'game'/'assets'/'stage23_sleep_partition.glb'
bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True,relative_remap=False)
# Runtime: two dozen small boards become one static mesh / three material surfaces.
bpy.ops.object.select_all(action='DESELECT')
for ob in objects:
    ob.select_set(True);bpy.context.view_layer.objects.active=ob
    for mod in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)
bpy.context.view_layer.objects.active=objects[0]
bpy.ops.object.join()
mesh=bpy.context.object;mesh.name='Sleeping alcove - angled pine screen'
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bpy.ops.export_scene.gltf(filepath=str(target),export_format='GLB',export_yup=True,
                          use_selection=True,export_cameras=False,export_lights=False)
print('SLEEP_SCREEN_READY',source.name,target.name,target.stat().st_size)
texture_workspace.cleanup()
