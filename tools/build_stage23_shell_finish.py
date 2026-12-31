"""Blender 4.x: author the non-colliding finish for the existing Stage01 cabin.
Run: blender -b --python tools/build_stage23_shell_finish.py
All construction dimensions below are in metres, in the original Godot cabin basis.
"""
import math
from pathlib import Path
import bpy

P = Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0


def linear(v):
    v /= 255
    return ((v + .055) / 1.055) ** 2.4 if v > .04045 else v / 12.92


def material(name, rgb, roughness, vertex_color=False):
    m = bpy.data.materials.new(name)
    m.diffuse_color = tuple(linear(v) for v in rgb) + (1,)
    m.use_nodes = True
    b = m.node_tree.nodes.get('Principled BSDF')
    b.inputs['Base Color'].default_value = m.diffuse_color
    b.inputs['Roughness'].default_value = roughness
    m.use_backface_culling = True
    if vertex_color:
        # GLTF exporter multiplies primitive COLOR_0 with this base color.
        m.diffuse_color = (1, 1, 1, 1)
        b.inputs['Base Color'].default_value = (1, 1, 1, 1)
        attr = m.node_tree.nodes.new('ShaderNodeVertexColor')
        attr.layer_name = 'Tones'
        m.node_tree.links.new(attr.outputs['Color'], b.inputs['Base Color'])
    return m


def add_mesh(name, verts, faces, mat, smooth=False, colors=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata([(x, -z, y) for x, y, z in verts], [], faces)
    assert not data.validate(verbose=True), name
    data.materials.append(mat)
    if colors is not None:
        attr = data.color_attributes.new(name='Tones', type='FLOAT_COLOR', domain='POINT')
        for n, rgb in enumerate(colors):
            attr.data[n].color = tuple(linear(v) for v in rgb) + (1,)
        data.color_attributes.active_color = attr
    for face in data.polygons:
        face.use_smooth = smooth
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def sheets(name, quads, mat):
    return add_mesh(name, [p for q in quads for p in q],
                    [tuple(4*i+j for j in range(4)) for i in range(len(quads))], mat)


# Recess the tongue just behind the board face rather than covering the finish.
# This changes the exposed 4–10 mm gaps only; the miter, bevel and original wood remain.
pine = material('Spruce lining - recessed tongue', (174, 143, 102), .82)
oak = material('Oiled boarding - recessed tongue', (138, 106, 73), .72)
sheets('Deck substrate - inside only', [
    [(-4.196, -.0028, -2.377), (-4.196, -.0028, 2.377),
     (4.196, -.0028, 2.377), (4.196, -.0028, -2.377)]], oak)
rear = [(-4.196,.002,-2.241), (4.196,.002,-2.241),
        (4.196,2.678,-2.241), (-4.196,2.678,-2.241)]
liners = [rear]
for sign in (-1, 1):
    for lo, hi in ([(-2.379,2.379)] if sign < 0 else [(-2.379,.06),(1.14,2.379)]):
        x = sign*4.072
        q = [(x,.001,lo), (x,2.626,lo), (x,2.626,hi), (x,.001,hi)]
        liners.append(q if sign < 0 else q[::-1])
    # Blender beam uses width along z; underside is a sloped plane, not horizontal.
    ridge = 4.17 - .0175*math.hypot(1,1.59/4.15) + .0029
    x = sign * 4.15
    q = [(0,ridge,-2.373),(x,ridge-1.59,-2.373),
         (x,ridge-1.59,2.293),(0,ridge,2.293)]
    liners.append(q if sign > 0 else q[::-1])
sheets('Tongue behind interior walls and ceiling', liners, pine)

# The unbroken rear gable belongs to the existing shell; do not overlay it.

# One continuous swept mantle with asymmetric lee deposition, a rolled gable rim
# and returning soffit; the original roof stays in place under the cap.
TX = [-1,-.988,-.954,-.88,-.75,-.60,-.45,-.29,-.16,-.075,-.025,0,
      .025,.075,.16,.29,.45,.60,.75,.88,.954,.988,1]
TZ = [-1,-.985,-.94,-.84,-.72,-.60,-.48,-.36,-.24,-.12,0,.12,.24,
      .36,.48,.60,.72,.84,.94,.985,1]
v, f = [], []
def base(x): return 4.39-abs(x)*(1.69/4.5)
def top(xu, zu):
    sx = -1 if xu < 0 else 1
    edge_x = .046 + .024*math.sin(zu*7.7+sx) + .011*math.cos(zu*13.8)
    edge_z = .043 + .017*math.sin(xu*11.4+zu) + .008*math.cos(xu*17.6)
    x = xu*4.50 + sx * abs(xu)**3*edge_x
    z = zu*2.65 + (1 if zu>0 else -1)*abs(zu)**3*edge_z
    cap = .078 + .028*math.sin(1.5*z-.88*x) + .016*math.sin(2.44*x+2.09*z)
    cap += .09*math.exp(-((x-.51-.22*math.sin(.88*z))/.93)**2)
    cap += .046*math.exp(-((x-2.7-.41*math.sin(.72*z))/.82)**2-((z+1.35)/1.31)**2)
    # Rounded overhang curls over the outside edge, without piercing the old mantle.
    roll = max(abs(xu)**31,abs(zu)**28)
    return (x, base(x)+cap-.031*roll,z)
for ix, u in enumerate(TX):
    for iz, w in enumerate(TZ):
        v.append(top(u,w))
        if ix and iz:
            t = ix*len(TZ)+iz
            f.append((t-1-len(TZ),t-len(TZ),t,t-1))
n, m = len(TX), len(TZ)
per = ([i*m for i in range(n)] +
       [(n-1)*m+j for j in range(1,m)] +
       [i*m+m-1 for i in reversed(range(n-1))] +
       [j for j in reversed(range(1,m-1))])
prev = list(per)
for frac, inset in ((.42,-.01),(.88,-.004),(1,.023),(1,.13)):
    ring = []
    for i in per:
        x,y,z = v[i]
        dx = (-1 if x<0 else 1) if i//m in (0,n-1) else 0
        dz = (-1 if z<0 else 1) if i%m in (0,m-1) else 0
        xx, zz = x-dx*inset,z-dz*inset
        bottom = base(x)-.038 + .011*math.sin(3.1*x+1.7*z)
        ring.append(len(v));v.append((xx,y+frac*(bottom-y),zz))
    for k,p in enumerate(prev):
        j = (k+1)%len(ring); f.append((p,prev[j],ring[j],ring[k]))
    prev=ring
# Soft, low-frequency snow variation remains visible even in ambient-only twilight.
# Denser scoured patches are slightly bluer; soft drifts approach pure snow.
# No runtime texture or weather-dependent baked directional highlight.
cols = []
for k, (x, y, z) in enumerate(v):
    drift = max(0., min(1., (y-base(x)-.025)/.17))
    patches = .55*math.sin(1.7*z+.6*x)+.45*math.sin(1.65*x-2.2*z+.8*math.sin(z))
    t = 224. + 24.*drift + 4.*patches
    if k >= n*m:
        t -= (2.,5.,8.,12.)[(k-n*m)//len(per)]
    cols.append((t,min(254.,t+3.),min(254.,t+6.)))
snow = material('Wind-packed roof snow', (230,237,240), .86,True)
add_mesh('Leeward roof mantle - rolled eaves',v,f,snow,True,colors=cols)

source = P/'art_source'/'OutpostSeven_Stage23_ShellFinish.blend'
target = P/'game'/'assets'/'stage23_shell_finish.glb'
bpy.ops.wm.save_as_mainfile(filepath=str(source), compress=True)
bpy.ops.export_scene.gltf(filepath=str(target),export_format='GLB',export_yup=True,
                          export_materials='EXPORT',export_cameras=False,export_lights=False)
print('STAGE23_SHELL_OK', source.name,target.stat().st_size)
