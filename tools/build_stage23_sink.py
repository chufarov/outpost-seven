"""Rebuild only the basin, local cutout and mixer in the original Stage01 cabin.
Run blender -b -P tools/build_stage23_sink.py. All assembly coordinates in metres.
Retains the Stage01 editable base, game interaction anchors and cabinet layout."""
from pathlib import Path
from math import sin,cos,pi,radians
import bpy
from mathutils import Vector

ROOT=Path(__file__).resolve().parents[1]
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'art_source/OutpostSeven_Stage01.blend'))
sc=bpy.context.scene
c=bpy.data.collections['INT_01_static_furniture']
# Extract just the furniture into an editable, standalone source snapshot.
for o in list(bpy.data.objects):
    if o.name not in c.objects or o.name in ('Sink rim','Sink inner','Faucet'):
        bpy.data.objects.remove(o,do_unlink=True)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.object.select_all(action='DESELECT')
sc.unit_settings.system='METRIC'
def material(name,color,rough,metal):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*color,1)
    b=m.node_tree.nodes.get('Principled BSDF')
    for key,v in [('Base Color',(*color,1)),('Roughness',rough),('Metallic',metal)]: b.inputs[key].default_value=v
    return m
steel=material('Pressed stainless | satin',(.51,.55,.57),.39,.51)
tap=material('Mixer | satin nickel',(.46,.51,.51),.31,.61)
black=material('Valve seals and drain throat',(.029,.032,.031),.64,.12)

def mesh(name,verts,faces,mat,smooth=True):
    me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update()
    o=bpy.data.objects.new(name,me);c.objects.link(o)
    if mat: me.materials.append(mat)
    if smooth:
        for p in me.polygons:p.use_smooth=True
    return o

def xy(x,y,r):
    pts=[]
    for ox,oy,a in [(x-r,y-r,0),(-x+r,y-r,90),(-x+r,-y+r,180),(x-r,-y+r,270)]:
        for j in range(7):
            t=radians(a+90*j/6)
            pts.append((3.61+ox+r*cos(t),1.91+oy+r*sin(t)))
    return pts

def rings(name,loops,mat,cap1=False,cap2=False):
    n=len(loops[0]);f=[]
    for i in range(len(loops)-1):
        for j in range(n):
            k=(j+1)%n;f.append((i*n+j,i*n+k,(i+1)*n+k,(i+1)*n+j))
    if cap1:f.append(tuple(reversed(range(n))))
    if cap2:f.append(tuple(range((len(loops)-1)*n,len(loops)*n)))
    return mesh(name,[v for l in loops for v in l],f,mat)

# Not a black decal: cut the slab and cabinet carcass to accept the bowl.
cut=rings('Basin template | non-rendering', [[(x,y,h) for x,y in xy(.211,.177,.040)] for h in (.75,1.10)],None,True,True)
for name in ['Counter','Kitchen cabinet carcass 5']:
    target=c.objects[name];m=target.modifiers.new('Undercounter pocket','BOOLEAN');m.operation='DIFFERENCE';m.object=cut;m.solver='EXACT'
    bpy.context.view_layer.objects.active=target
    bpy.ops.object.modifier_apply(modifier=m.name)
bpy.data.objects.remove(cut,do_unlink=True)

# Rolled lip above worktop, rounded corners, continuous walls tapering down to the waste.
rim=[(.224,.194,.044,.981),(.225,.195,.045,.984),(.223,.193,.045,.987),(.218,.190,.046,.988),
     (.207,.177,.046,.987),(.203,.173,.047,.984),(.201,.171,.049,.978),(.198,.168,.049,.967),
     (.185,.152,.051,.852),(.180,.147,.052,.840),(.171,.138,.052,.832),(.159,.126,.052,.829),
     (.100,.080,.045,.826),(.044,.043,.039,.822)]
rings('Pressed bowl | sloping well', [[(x,y,h) for x,y in xy(a,b,r)] for a,b,r,h in rim],steel,False,True)

def turned(name,cx,cy,prof,mat,n=32):
    return rings(name,[[(cx+r*cos(2*pi*j/n),cy+r*sin(2*pi*j/n),z) for j in range(n)] for r,z in prof],mat,True,True)

turned('Waste | flanged seat',3.61,1.91,[(.039,.823),(.038,.825),(.035,.826),(.029,.824),(.027,.8233)],tap)
turned('Drain throat',3.61,1.91,[(.0269,.8233),(.0269,.824)],black)
# Material connects the hub and annulus with six spokes; space between spokes is open.
turned('Basket | hub',3.61,1.91,[(.009,.824),(.0095,.828),(.008,.829)],steel,24)
for i in range(6):
    t=i*pi/3
    vs=[(3.61+r*cos(t)-w*sin(t),1.91+r*sin(t)+w*cos(t),z) for z in [.8244,.8262] for r,w in [(.008,-.002),(.030,-.003),(.030,.003),(.008,.002)]]
    mesh('Waste radial bridge',vs,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],steel,False)

def tube(name,points,r,mat,sides=16):
    norm=[];prev_ref=Vector((1,0,0))
    for i,p in enumerate(points):
        tangent=(Vector(points[min(i+1,len(points)-1)])-Vector(points[max(i-1,0)])).normalized()
        a=(prev_ref-tangent*prev_ref.dot(tangent)).normalized()
        if a.length<.0001:a=tangent.cross(Vector((0,1,0))).normalized()
        prev_ref=a;b=tangent.cross(a)
        norm.append([Vector(p)+r*(a*cos(j*2*pi/sides)+b*sin(j*2*pi/sides)) for j in range(sides)])
    return rings(name,norm,mat,True,True)

turned('Deck mixer | gasket',3.61,2.155,[(.030,.980),(.030,.984)],black)
turned('Deck mixer | body',3.61,2.155,[(.030,.984),(.030,.989),(.026,.993),(.022,.998),(.021,1.081),(.0195,1.092),(.0155,1.095)],tap)
# Smooth inverted-U spout. Last nozzle aligns with the game's pre-existing stream.
path=[(3.61,2.155,1.088),(3.61,2.155,1.190),(3.61,2.155,1.235)]
for i in range(1,22):
    a=pi*i/21
    path.append((3.61,2.0425+.1125*cos(a),1.235+.1125*sin(a)))
# End the bend before the tip instead of adding a backwards/retraced segment.
path=path[:-2]
tube('Mixer | seamless swan neck',path,.0125,tap)
tip=path[-1]
tube('Aerator | collar',[tip,(3.61,1.930,1.250)],.0148,tap)
turned('Aerator | outlet',3.61,1.93,[(.0126,1.2485),(.0138,1.2495),(.0147,1.251)],tap,24)
turned('Aerator | inset',3.61,1.93,[(.0106,1.2482),(.0106,1.249)],black,24)
tube('Cartridge lever | axle',[(3.617,2.155,1.058),(3.644,2.155,1.058)],.0155,tap)
tube('Mixer | paddle',[(3.644,2.155,1.056),(3.649,2.155,1.068),(3.656,2.168,1.099),(3.663,2.174,1.126)],.0065,tap,12)

# CAD source retains editable parts plus the unmodified cabin furniture and packed textures.
sc['source']='Original OutpostSeven_Stage01 geometry; only sink, adjacent cutouts and mixer modified.'
bpy.ops.outliner.orphans_purge(do_recursive=True)
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'art_source/OutpostSeven_Stage23_CabinFixtures.blend'),compress=True)
# Match the previous one-node furniture export. Evaluate every original bevel, curve and normal.
bpy.ops.object.select_all(action='DESELECT')
dg=bpy.context.evaluated_depsgraph_get(); tmp=[]
for o in list(c.objects):
    if o.type not in {'MESH','CURVE','FONT'}:continue
    ev=o.evaluated_get(dg)
    me=bpy.data.meshes.new_from_object(ev,preserve_all_data_layers=True,depsgraph=dg)
    n=bpy.data.objects.new('export_'+o.name,me);sc.collection.objects.link(n)
    n.matrix_world=o.matrix_world.copy();n.select_set(True);tmp.append(n)
bpy.context.view_layer.objects.active=tmp[0];bpy.ops.object.join()
ob=bpy.context.object;bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
ob.name='cabin_furniture_stage23'
bpy.ops.export_scene.gltf(filepath=str(ROOT/'game/assets/cabin_furniture_stage23.glb'),export_format='GLB',use_selection=True,export_yup=True,export_animations=False,export_materials='EXPORT')
print('STAGE23_FIXTURES_OK',len(ob.data.vertices),len(ob.data.polygons))
