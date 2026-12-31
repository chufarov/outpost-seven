"""Original 1:1 cabin instruments. blender -b -P tools/build_stage23_controls.py

Godot metres, Y up, face toward local +Z; back-bottom wall anchor / desk origin at
desk height. Editable shapes in .blend; joined rigid surfaces for the runtime GLBs.
Neither model contains suggested forecasts, sensor readings or painted LCD glyphs.
"""
import math
from pathlib import Path
import bpy
from mathutils import Vector

P = Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
def B(x,y,z): return (x,-z,y)
def lin(c): return ((c/255+.055)/1.055)**2.4 if c>10 else c/3294.6
def material(name,rgb,rough,metal=0):
    m=bpy.data.materials.new(name); m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF'); m.diffuse_color=tuple(lin(c) for c in rgb)+(1.,)
    p.inputs['Base Color'].default_value=m.diffuse_color
    p.inputs['Metallic'].default_value=metal; p.inputs['Roughness'].default_value=rough
    m.use_backface_culling=True
    return m
bone=material('Stone | moulded warm ivory',(190,187,172),.55)
coal=material('Graphite | structural polycarbonate',(56,64,65),.43)
black=material('Graphite | grip elastomer',(41,44,43),.78)
lcd=material('Smoked sage LCD | blank',(86,108,99),.29)
metal=material('Bead blasted stainless',(149,157,153),.38,.75)
accent=material('Ochre | index inlay',(206,148,69),.54)
green=material('Deep lichen | field housing',(85,99,93),.48)
page=None; knobparts=[]; bodyparts=[]
def add(name,vs,fs,m,knob=False,smooth_sides=False):
    me=bpy.data.meshes.new(name); me.from_pydata([B(*v) for v in vs],[],fs); me.update()
    assert not me.validate(verbose=False),name
    ob=bpy.data.objects.new(name,me);page.objects.link(ob);me.materials.append(m)
    if smooth_sides:
        for i in range(1,len(fs)-1): me.polygons[i].use_smooth=True
    (knobparts if knob else bodyparts).append(ob); return ob
def rr(w,h,r,N=5):
    r=min(r,h/2-.00001,w/2-.00001); pts=[]
    for cx,cy,a in ((w/2-r,h/2-r,0),(-w/2+r,h/2-r,90),(-w/2+r,-h/2+r,180),(w/2-r,-h/2+r,270)):
        for j in range(N+1):
            t=math.radians(a+j*90/N); pts.append((cx+r*math.cos(t),cy+r*math.sin(t)))
    return pts
def profile(name,x,y,rings,m,knob=False):
    n=len(rings[0][1]);vs=[(x+u,y+v,z) for z,pts in rings for u,v in pts]
    fs=[tuple(reversed(range(n)))];fs += [(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j) for i in range(len(rings)-1) for j in range(n)]
    fs.append(tuple(range(len(vs)-n,len(vs))))
    return add(name,vs,fs,m,knob)
def pill(name,x,y,z0,z1,w,h,r,m,e=.0005,knob=False,N=4):
    e=min(e,(z1-z0)*.39,w*.12,h*.12,r*.45)
    return profile(name,x,y,[(z,rr(w-d,h-d,max(.0001,r-d/2),N)) for z,d in ((z0,2*e),(z0+e,0),(z1-e,0),(z1,2*e))],m,knob)
def trim(name,x,y,z0,z1,w,h,openingw,openingh,r,m):
    def lp(w,h,r,z): return [(x+u,y+v,z) for u,v in rr(w,h,r)]
    a,b,c=lp(w,h,r,z0),lp(w-.001,h-.001,r-.0005,z1),lp(openingw,openingh,r*.54,z1)
    d=lp(openingw-.001,openingh-.001,r*.47,z0)
    n=len(a)
    return add(name,a+b+c+d,[(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j) for i in range(3) for j in range(n)],m)
def disk(name,x,y,zs,m,knob=False,N=32,teeth=0):
    def pts(R):
        return [(math.cos(t*2*math.pi/N)*R*(.955 if teeth and t%2 else 1),math.sin(t*2*math.pi/N)*R*(.955 if teeth and t%2 else 1)) for t in range(N)]
    return profile(name,x,y,[(z,pts(r)) for z,r in zs],m,knob)
def beam(name,a,b,r1,r2,m,n=10):
    a=Vector(a);b=Vector(b);d=(b-a).normalized()
    u=d.cross(Vector((1,0,0)) if abs(d.x)<.8 else Vector((0,1,0))).normalized();v=d.cross(u)
    rings=[[tuple(c+R*(u*math.cos(i*2*math.pi/n)+v*math.sin(i*2*math.pi/n))) for i in range(n)] for c,R in ((a,r1),(b,r2))]
    return add(name,rings[0]+rings[1],[tuple(reversed(range(n)))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]+[tuple(range(n,2*n))],m, smooth_sides=True)
def screw(x,y,z):
    disk('Flush socket screw',x,y,[(z,.0016),(z+.0005,.0013)],metal,N=12)
    disk('Recessed hex',x,y,[(z+.00049,.00055),(z+.00055,.00055)],black,N=6)
def mesh_batch(name,objs,pivot=None):
    if not objs:return None
    bpy.ops.object.select_all(action='DESELECT')
    copies=[]
    for ob in objs:
        dup=ob.copy();dup.data=ob.data.copy();scene.collection.objects.link(dup);dup.select_set(True);copies.append(dup)
    bpy.context.view_layer.objects.active=copies[0];bpy.ops.object.join()
    bat=copies[0];bat.name=name
    if pivot:
        # Child rotates about the shaft, not the game object's origin.
        off=Vector(B(*pivot))
        for v in bat.data.vertices:v.co-=off
        bat.location=off
    return bat
def start(title):
    global page,bodyparts,knobparts
    page=bpy.data.collections.new(title);scene.collection.children.link(page);bodyparts=[];knobparts=[]
def finish(name,offset,pivot=None):
    objs=[mesh_batch('Housing',bodyparts)]
    if pivot:objs.append(mesh_batch('ThermostatKnob',knobparts,pivot))
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:o.select_set(True)
    out=P/'game'/'assets'/(name+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',use_selection=True,export_yup=True,export_cameras=False,export_lights=False)
    for o in objs:bpy.data.objects.remove(o,do_unlink=True)
    for o in page.objects:o.location+=Vector(B(*offset))

start('01 | Wall thermostat')
pill('Snap-in wall bracket',0,.067,0,.009,.106,.114,.011,coal,e=.0018)
pill('Return enclosure',0,.067,.006,.020,.130,.134,.015,bone,e=.0022)
pill('Service split gasket',0,.067,.0185,.021,.129,.133,.014,coal)
pill('Front moulding',0,.067,.0205,.029,.130,.134,.014,bone,e=.002)
trim('Raised lens seat',0,.091,.0287,.033,.104,.046,.091,.033,.0065,coal)
pill('Blank passive LCD',0,.091,.029,.0318,.093,.035,.003,lcd,e=.0003)
# Tactile detents and index form a real moving knob. The three index positions
# correspond to the heater's three implemented settings, not fictitious temperatures.
kx,ky=.028,.038
disk('Shaft collar',kx,ky,[(.0285,.0205),(.031,.0205),(.033,.0190)],coal)
disk('Rotary skirt',kx,ky,[(.032,.0145),(.034,.016),(.040,.016),(.042,.015)],black,True,N=48,teeth=24)
disk('Ivory dial face',kx,ky,[(.0405,.0147),(.043,.014),(.044,.0131)],bone,True)
pill('Inlaid indicator',kx,ky+.0088,.0439,.0444,.0020,.0073,.0008,accent,knob=True)
for angle in (50,90,130):
    a=math.radians(angle); x=kx+.023*math.cos(a);y=ky+.023*math.sin(a)
    disk('Three mode index marks',x,y,[(.0289,.00095),(.0293,.0009)],coal,N=10)
# Slot-shaped perforations live in a recessed sensor well; raised webs cast a shadow.
pill('Air sampling inlet',-.028,.037,.0287,.0296,.041,.018,.0025,black,e=.0003)
for j in range(6):
    pill('Protective inlet louvre',-.045+j*.0068,.037,.0294,.0313,.003,.017,.00065,bone)
for x in (-.052,.052):screw(x,.012,.0286)
finish('stage23_thermostat',(-.195,0,0),(kx,ky,.036))

start('02 | Desk forecast receiver')
# The desk datum is the sole of the rubber feet. Front face is vertical and can
# be addressed by a flat game-space Label3D without Z fights.
for x in (-.080,.080):
    for z in (-.024,.016):
        pill('Isolating foot',x,.004,z-.010,z+.010,.030,.008,.0033,black)
pill('Rear casing and battery compartment',0,.076,-.035,.007,.224,.140,.016,green,e=.004)
pill('Tongue-and-groove seam',0,.076,.005,.009,.225,.139,.014,black,e=.0007)
pill('Fascia',0,.076,.008,.034,.225,.138,.014,coal,e=.003)
trim('Instrument display bezel',-.019,.087,.0335,.0398,.153,.083,.139,.068,.0085,black)
pill('Blank receiver LCD',-.019,.087,.0335,.0378,.141,.070,.0044,lcd,e=.0005)
# Independent physical controls, not another microphone / distress radio.
for i in range(3):
    pill('Membrane keypad well',-.067+i*.042,.030,.0332,.035,.034,.016,.005,black)
    pill('Gloved keypad dome %02d'%i,-.067+i*.042,.030,.0348,.0375,.030,.012,.0042,green)
# Slim raised key notches are tactile, unnumbered affordances.
for x in (-.073,-.067,-.061):
    pill('Raised key rib',x,.030,.0374,.0383,.0015,.006,.00055,bone,e=.00023)
pill('Perforated speaker well',.081,.087,.0333,.0347,.038,.068,.006,black)
for j in range(8):
    half=[.012,.015,.017,.017,.017,.017,.015,.012][j]
    pill('Speaker louvre',.081,.064+j*.0066,.0344,.0364,half*2,.0027,.0010,green,e=.0004)
for x in (-.100,.100):screw(x,.018,.0336)
# Two tubular supports behind the enclosure widen its stance against key pressure.
for x in (-.077,.077):
    beam('Pivot sleeve',(x-.004,.090,-.038),(x+.004,.090,-.038),.005,.005,metal)
    beam('Kick stand',(x,.090,-.038),(x,.005,-.063),.0032,.0032,coal)
beam('Desk grip on folding stand',(-.079,.004,-.063),(.079,.004,-.063),.004,.004,black)
# Collapsed telescopic whip and its nonconductive tip; no data is printed.
beam('Antenna gland',(.079,.135,-.018),(.081,.154,-.020),.005,.005,black)
beam('Retracted whip',(.081,.154,-.020),(.085,.186,-.024),.0025,.0017,metal)
beam('Whip tip',(.085,.185,-.024),(.0855,.190,-.0246),.0023,.0021,black)
finish('stage23_weather_receiver',(.12,0,0))
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':area.spaces.active.region_3d.view_distance=.69;area.spaces.active.region_3d.view_location=(0,0,.080)
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source'/'OutpostSeven_Stage23_Controls.blend'),compress=True)
