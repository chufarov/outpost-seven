"""Original 1:1 cabin draining rack. Run: blender -b -P tools/build_stage23_drying_rack.py.
Blender Z is up. Origin is the centre of the feet, on the counter; no external assets.
The editable blend stays in components. The runtime GLB is one static mesh.
"""
import math
from pathlib import Path
import bpy
from mathutils import Vector
from math import sin, cos, pi

ROOT = Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.name = 'Outpost 07 | Field kitchen'
sc.unit_settings.system = 'METRIC'
sc.unit_settings.scale_length = 1.0
bpy.context.preferences.filepaths.save_version = 0


def finish(name, rgb, rough, metallic=0.):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    b = m.node_tree.nodes.get('Principled BSDF')
    for key, value in [('Base Color', (*rgb, 1)), ('Roughness', rough), ('Metallic', metallic)]:
        b.inputs[key].default_value = value
    return m


steel = finish('Warm brushed stainless | bent wire', (.47,.50,.49), .30, .78)
pan = finish('Enamel | desaturated fjord', (.079,.171,.179), .35, .12)
feet = finish('Graphite silicone | insulators', (.040,.047,.048), .76)
bone = finish('Ivory stoneware | satin glaze', (.74,.71,.60), .31)
band = finish('Iron blue | fired underglaze', (.071,.148,.156), .34)


def geo(name, verts, faces, material, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    ob = bpy.data.objects.new(name, me)
    sc.collection.objects.link(ob)
    me.materials.append(material)
    if smooth:
        for p in me.polygons: p.use_smooth=True
    return ob


def rect(x, y, r, n=4):
    out=[]
    for ox, oy, a0 in [(x-r,y-r,0),(-x+r,y-r,90),(-x+r,-y+r,180),(x-r,-y+r,270)]:
        for i in range(n+1):
            t=math.radians(a0+90*i/n)
            out.append((ox+r*cos(t),oy+r*sin(t)))
    return out


def series(name, loops, mat):
    """CCW from the bottom ring; closed underside and top."""
    n=len(loops[0])
    faces=[tuple(range(n-1,-1,-1))]
    for i in range(len(loops)-1):
        for j in range(n):
            k=(j+1)%n
            faces.append((i*n+j,i*n+k,(i+1)*n+k,(i+1)*n+j))
    faces.append(tuple(range((len(loops)-1)*n,len(loops)*n)))
    return geo(name,[p for loop in loops for p in loop],faces,mat)


def tube(name, points, radius, mat, closed=False):
    vs=[]; fs=[]; n=6
    for i,p0 in enumerate(points):
        p=Vector(p0)
        prev=Vector(points[i-1]) if i or closed else p
        nex=Vector(points[(i+1)%len(points)]) if i+1<len(points) or closed else p
        tangent=(nex-prev).normalized()
        # Stable normal along planar tubing (including U-shaped prongs).
        ref=Vector((0,0,1)) if closed else (Vector((1,0,0)) if name.startswith('Plate loop') else Vector((0,1,0)))
        arm=tangent.cross(ref)
        if arm.length < .00001: arm=tangent.cross(Vector((0,0,1)))
        arm.normalize(); side=tangent.cross(arm).normalized()
        vs.extend([p+radius*(arm*cos(j*2*pi/n)+side*sin(j*2*pi/n)) for j in range(n)])
    for i in range(len(points) if closed else len(points)-1):
        ii=(i+1)%len(points)
        for j in range(n): fs.append((i*n+j,i*n+(j+1)%n,ii*n+(j+1)%n,ii*n+j))
    if not closed: fs.extend([tuple(range(n-1,-1,-1)), tuple(range(len(vs)-n,len(vs)))])
    return geo(name,vs,fs,mat)


def turned(name, profile, mat, segments=48):
    loops=[[(r*cos(2*pi*j/segments),r*sin(2*pi*j/segments),h) for j in range(segments)] for r,h in profile]
    return series(name,loops,mat)


# Formed sheet with a continuous turned edge, sloping well and flat seated feet.
profile=[(.198,.138,.022,.005),(.205,.145,.024,.006),(.215,.155,.026,.014),
         (.222,.162,.026,.020),(.223,.163,.027,.023),(.221,.161,.026,.025),
         (.216,.156,.025,.023),(.211,.151,.023,.016),(.202,.142,.019,.011),(.194,.134,.016,.010)]
series('Pressed drip pan | rolled rim', [[(a,b,h) for a,b in rect(x,y,r)] for x,y,r,h in profile],pan)
for x in (-.166,.166):
    for y in (-.105,.105):
        o=turned('Silicone foot',[(.011,0),(.012,.002),(.012,.005),(.010,.007)],feet,10)
        o.location=(x,y,0)
        g=turned('Rack support | silicone',[(.007,0),(.008,.002),(.0065,.011),(.005,.014)],feet,10)
        g.location=(x,y,.010)
tube('Rod | horizontal frame', [(a,b,.027) for a,b in rect(.179,.127,.018,4)],.0030,steel,True)
for y in (-.083,.083):
    tube('Rod | plate support',[(-.176,y,.031),(.176,y,.031)],.0026,steel)

# Bent U-shaped separators; the rack, not the table, supports the plates in the grooves.
for i, x in enumerate([-.146,-.110,-.074,-.038,-.002,.034,.070,.106,.142]):
    p=[(x,-.126,.028),(x+.003,-.115,.032),(x+.010,-.096,.088),
       (x+.011,-.090,.096),(x+.011,-.079,.099),(x+.010,-.068,.096),
       (x+.006,-.047,.062),(x+.005,-.036,.057),(x+.005,.036,.057),
       (x+.006,.047,.062),(x+.010,.068,.096),(x+.011,.079,.099),
       (x+.011,.090,.096),(x+.010,.096,.088),(x+.003,.115,.032),(x,.126,.028)]
    tube(f'Plate loop {i+1:02}',p,.00245,steel)

# Profiles are closed solids: foot ring, biscuit, curved underside, lip, well.
for i,(x,r,theta) in enumerate([(-.127,.111,83),(-.091,.111,83),(-.019,.087,82)]):
    plate=[(.24,-.0052),(.28,-.0052),(.29,-.0017),(.50,-.0002),
           (.88,.009),(.976,.016),(1.,.019),(.990,.021),(.964,.020),
           (.943,.018),(.913,.016),(.81,.010),(.72,.006),(.42,.0045)]
    ob=turned(f'Stoneware plate {i+1:02}',[(k*r,h) for k,h in plate],bone,36)
    ob.data.materials.append(band)
    for poly in ob.data.polygons:
        # Thin fired ring inside the rim; deliberately not an applied decal.
        if 1+9*36 <= poly.index < 1+10*36: poly.material_index=1
    ob.rotation_euler.y=math.radians(theta)
    ob.location=(x,0,.055+r)
# Save editable, component-level authoring file, then batch GLB for runtime.
sc['origin_note']='Counter surface; no collision or scripts. Sink and jug remain independent.'
sc['authoring']='Original geometry; built specifically for OUTPOST SEVEN.'
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'art_source/OutpostSeven_Stage23_FieldKitchen.blend'),compress=True)
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active=sc.objects[0]
bpy.ops.object.join()
ob=bpy.context.object
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
ob.name='FieldKitchen_DrainingRack'
bpy.ops.export_scene.gltf(filepath=str(ROOT/'game/assets/stage23_drying_rack.glb'),export_format='GLB',use_selection=True,export_yup=True,export_materials='EXPORT',export_animations=False,export_cameras=False,export_lights=False)
print('STAGE23_EXPORTED',len(ob.data.vertices),'vertices',len(ob.data.materials),'materials')
