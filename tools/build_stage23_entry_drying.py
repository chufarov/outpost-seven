"""Original 1:1 drying station for Nathan's parka bay. All design coordinates in metres.
Blender -b -P tools/build_stage23_entry_drying.py; cabin placement: Godot (4.06,0,1.66).
Editable components -> one compact runtime mesh, no Gear meshes or collision duplicated.
"""
import math
from pathlib import Path
import bpy
from mathutils import Vector
from math import cos, sin, pi
P=Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.name='Post 07 • mudroom'
sc.unit_settings.system='METRIC'
bpy.context.preferences.filepaths.save_version=0

def mat(name,rgb,rough,metal=0):
    m=bpy.data.materials.new(name);m.diffuse_color=(*rgb,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=m.diffuse_color
    p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    return m
powder=mat('Deep spruce • folded enamel',(.067,.118,.112),.39,.33)
steel=mat('Bead blasted stainless',(.36,.40,.41),.35,.76)
rubber=mat('Ribbed elastomer',(.039,.043,.039),.81)
ash=mat('Oiled ash • end-grain chamfer',(.42,.255,.126),.53)
bpy.context.preferences.filepaths.save_version=0
def v(p):return Vector((p[0],-p[2],p[1]))
def mesh(name,verts,faces,m,smooth=False):
    me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update()
    assert not me.validate(verbose=True),name
    ob=bpy.data.objects.new(name,me);sc.collection.objects.link(ob);me.materials.append(m)
    for p in me.polygons:p.use_smooth=smooth
    return ob
def activate(ob):
    bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob
def bevel(ob,w,segs=2):
    if not w:return ob
    activate(ob);b=ob.modifiers.new('Machined edges','BEVEL');b.width=w;b.segments=segs
    bpy.ops.object.modifier_apply(modifier=b.name)
    n=ob.modifiers.new('Flat field normals','WEIGHTED_NORMAL');n.keep_sharp=True
    bpy.ops.object.modifier_apply(modifier=n.name);return ob
def box(name,p,size,m,b=.0015):
    bpy.ops.mesh.primitive_cube_add(size=1,location=v(p))
    ob=bpy.context.object;ob.name=name;ob.dimensions=(size[0],size[2],size[1])
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.data.materials.append(m);return bevel(ob,b)
def tube(name,points,r,m,normal=(0,0,1),n=10):
    pts=[v(p) for p in points]
    verts=[];faces=[]
    for i,p in enumerate(pts):
        d=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
        a=v(normal);a=(a-a.dot(d)*d).normalized();b=d.cross(a)
        assert a.length>.01,name
        verts +=[p+r*(a*cos(2*pi*j/n)+b*sin(2*pi*j/n)) for j in range(n)]
        if i:
            for j in range(n):
                k=(j+1)%n;faces.append(((i-1)*n+j,(i-1)*n+k,i*n+k,i*n+j))
    faces.extend([tuple(reversed(range(n))),tuple(range(len(verts)-n,len(verts)))])
    ob=mesh(name,verts,faces,m,True)
    ob.data.polygons[-1].use_smooth=False;ob.data.polygons[-2].use_smooth=False
    return ob
def loop(cx,cy,hx,hy,r,z,n=5):
    pts=[]
    for dx,dy,a in ((hx-r,hy-r,0),(-hx+r,hy-r,90),(-hx+r,-hy+r,180),(hx-r,-hy+r,270)):
        for i in range(n+1):
            t=math.radians(a+90*i/n);pts.append((cx+dx+r*cos(t),cy+dy+r*sin(t),z))
    return pts
# Dip-formed removable pan, raised radiused lip, low entry edge. Left in the bay, not the door sweep.
L=[(.243,.375,.029,.0008),(.248,.380,.032,.003),(.252,.384,.034,.010),
   (.254,.386,.034,.027),(.252,.384,.033,.031),(.247,.379,.031,.032),
   (.243,.375,.030,.029),(.239,.371,.028,.012),(.235,.367,.026,.008)]
rings=[loop(-.284,0,*p) for p in L];n=len(rings[0]);f=[tuple(reversed(range(n)))]
for i in range(len(rings)-1):
    for j in range(n):
        k=(j+1)%n;f.append((i*n+j,i*n+k,(i+1)*n+k,(i+1)*n+j))
f.append(tuple(range((len(rings)-1)*n,len(rings)*n)))
mesh('Deep drawn boot pan • eight returns',sum(rings,[]),f,powder,True)
# Two lengthwise clip rails support a lift-out open grate. Water falls between crowned rubber treads.
for x in (-.439,-.129):
    box('Ladder frame • runner',(x,.013,0),(.026,.010,.711),steel,.002)
for i in range(12):
    z=(i-5.5)*.060
    # Deliberate bevels at ends and grooves in the upper surface break up grazing reflection.
    box('Grate • radiused anti-slip bar %02d'%(i+1),(-.284,.020,z),(.443,.014,.028),rubber,.004)
    for j in (-.006,.006):
        box('Moulded rubber tread',(-.284,.0273,z+j),(.421,.0035,.0035),rubber,.0012)
# Floating open shelf high above the hook, on firmly anchored uprights. Board in two dressed strips.
for x in (-.059,-.166):
    box('Oiled ash shelf stave',(x,1.926,0),(.100,.024,.754),ash,.004)
for z in (-.288,.288):
    box('Bracket • wall shoe',(-.011,1.832,z),(.024,.198,.032),powder,.003)
    box('Bracket • shelf bearer',(-.111,1.902,z),(.205,.016,.027),powder,.002)
    tube('Bracket • bent brace',[(-.028,1.754,z),(-.035,1.755,z),(-.183,1.890,z),(-.188,1.895,z)],.007,steel)
    for y in (1.775,1.894):
        tube('Bracket • button head',[(-.023,y,z),(-.026,y,z)],.0055,steel)
# Continuous wooden mounting rail: shoe stands slightly proud of tongue-and-groove wall.
box('Ash mounting rail',(-.013,1.684,0),(.044,.094,.755),ash,.007)
for z in (-.326,.326):
    tube('Rail • visible fixing',[(-.034,1.683,z),(-.038,1.683,z)],.0055,steel)
# Two compact upturned outer pegs; equipment itself remains the interactive existing game model.
for z in (-.235,.235):
    tube('Bent accessory hook',[(-.034,1.682,z),(-.057,1.682,z),(-.085,1.667,z),
         (-.110,1.666,z),(-.122,1.678,z),(-.128,1.699,z)],.009,steel)
    tube('Hook • dipped tip',[(-.125,1.690,z),(-.129,1.702,z)],.0105,rubber)
# Dedicated face-out arm; clear of door. The rounded end stop prevents hanger sliding off.
z=-.01
tube('Wall pin • shoulder load',[(-.034,1.682,z),(-.383,1.682,z)],.011,steel)
tube('Wall pin • end collar',[(-.379,1.682,z),(-.388,1.682,z)],.0155,powder)
tube('Wall pin • lower strut',[(-.028,1.648,z),(-.155,1.676,z)],.0065,steel)
# Dedicated coat hanger crosses the pin at x = 3.71. Wire is in the y/z plane at the hook.
x=-.350
cord=[(x,1.419,z),(x,1.541,z),(x,1.594,z-.001),(x,1.626,z-.015),(x,1.649,z-.024),
      (x,1.671,z-.023),(x,1.690,z-.015),(x,1.697,z-.005),(x,1.696,z+.007),
      (x,1.689,z+.016),(x,1.673,z+.021)]
tube('Hanger • formed nickel neck',cord,.0033,steel,normal=(1,0,0),n=10)
# Sculpted open V hanger: arms end inside the real garment shoulders, with no second garment.
def shoulder():
    verts=[];faces=[]
    keys=[(-.213,1.363,.012,.014),(-.171,1.377,.015,.020),(-.075,1.411,.016,.026),
          (-.023,1.440,.017,.024),(0,1.446,.018,.018),(.023,1.440,.017,.024),
          (.075,1.411,.016,.026),(.171,1.377,.015,.020),(.213,1.363,.012,.014)]
    for i,(dx,y,dy,dz) in enumerate(keys):
        # clockwise section in Godot yz viewed along +x; winding in Blender by explicit cross-section
        verts +=[v((x+dx,y+dy*cos(-2*pi*j/10),z+dz*sin(-2*pi*j/10))) for j in range(10)]
        if i:
            for j in range(10):
                k=(j+1)%10;faces.append(((i-1)*10+j,i*10+j,i*10+k,(i-1)*10+k))
    faces +=[tuple(range(10)),tuple(reversed(range(len(verts)-10,len(verts))))]
    mesh('Carved ash coat shoulders',verts,faces,ash,True)
shoulder()
# Editable source is deliberately not joined; GLB is one static object with material surfaces.
objects=list(sc.objects);bpy.ops.object.select_all(action='DESELECT')
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_Stage23_EntryDrying.blend'),compress=True)
for o in objects:o.select_set(True)
bpy.context.view_layer.objects.active=objects[0]
bpy.ops.object.join();o=bpy.context.object;o.name='Mudroom drying station'
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bpy.ops.export_scene.gltf(filepath=str(P/'game/assets/stage23_entry_drying.glb'),export_format='GLB',use_selection=True,
    export_yup=True,export_animations=False,export_texcoords=False,export_cameras=False,export_lights=False)
print('STAGE23_ENTRY_DRYING_OK')
