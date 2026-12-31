"""Original 1:1 cabin field refrigerator. Blender 4.x: blender -b -P this_script.
Editable master stores both assemblies closed. GLB exports are separately batched;
the movable part has its origin on the left hinge. No external dependencies."""
from pathlib import Path
from math import sin, cos, pi
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.unit_settings.system = 'METRIC'
bpy.context.preferences.filepaths.save_version = 0

def collection(name):
    c = bpy.data.collections.new(name)
    sc.collection.children.link(c)
    return c

base = collection("01 | Enclosure and provisions")
door = collection("02 | Hinged door and bins")
tin = collection("03 | Removable sealed breakfast tin")
meal = collection("04 | Plated breakfast on counter")
meal_offset = (1.03,.980,.100)
tin_offset = (.109,1.128,.006)
part = base
hinge = (-.286, 0, .298)

def bpoint(x,h,f):
    """Metres; working axes: lateral X, vertical H, forward toward room F."""
    if part is door:
        x += hinge[0]; h += hinge[1]; f += hinge[2]
    if part is meal:
        x += meal_offset[0]; h += meal_offset[1]; f += meal_offset[2]
    return (x,-f,h)

def finish(name, col, rough=.45, metal=0):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*col,1)
    p=m.node_tree.nodes["Principled BSDF"]
    for k,v in (("Base Color",(*col,1)),("Roughness",rough),("Metallic",metal)):
        p.inputs[k].default_value=v
    return m

# Each surface is a distinct physical material, shared by both exports.
shell=finish('Powder-coated steel | blue slate',(.257,.312,.323),.39,.33)
edge=finish('Hemmed steel | satin pewter',(.44,.49,.48),.32,.62)
trim=finish('Graphite | seals and hinges',(.041,.052,.054),.62,.12)
lining=finish('Thermoformed liner | warm ivory',(.715,.747,.708),.46)
binmat=finish('Moulded nylon | sea glass',(.32,.44,.432),.35)
glass=finish('Shelf | pale tempered edge',(.45,.599,.566),.21,.20)
paper=finish('Waxed oatmeal carton',(.62,.532,.355),.78)
blue=finish('Carton | mineral blue',(.065,.19,.227),.69)
amber=finish('Stoneware | burnt umber',(.263,.099,.048),.34)
foil=finish('Stainless lid and foil',(.48,.49,.443),.31,.5)
label=finish('Unbleached paper labels',(.785,.716,.53),.73)
food=finish('Olive produce',(.24,.313,.119),.64)
white=finish('Capped bottles | ivory',(.77,.755,.63),.39)
black=finish('Vent insert',(.022,.031,.034),.83)

def mount(o,n,m):
    o.name=n
    for co in list(o.users_collection): co.objects.unlink(o)
    part.objects.link(o);o.data.materials.append(m)
    return o

def bevel(o,b):
    if b:
        m=o.modifiers.new('Stamped edge radius','BEVEL');m.width=b;m.segments=3 if b>=.010 else (2 if b>=.005 else 1);m.harden_normals=True
        m=o.modifiers.new('Face normals','WEIGHTED_NORMAL');m.keep_sharp=True
    return o

def box(n,x,h,f,w,ht,d,m,r=.004):
    bpy.ops.mesh.primitive_cube_add(size=1,location=bpoint(x,h,f))
    o=mount(bpy.context.object,n,m);o.dimensions=(w,d,ht)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return bevel(o,min(r,w*.45,d*.45,ht*.45))

def loft(n, x,f, rings,m, sides=24,caps=True):
    # Lathed containers, machined caps, and turned feet; flat caps/smooth sidewalls.
    vs=[]; faces=[]
    for h,r in rings:
        vs.extend(bpoint(x+r*cos(2*pi*i/sides),h,f-r*sin(2*pi*i/sides)) for i in range(sides))
    for j in range(len(rings)-1):
        for i in range(sides):
            k=(i+1)%sides
            faces.append((j*sides+i,j*sides+k,(j+1)*sides+k,(j+1)*sides+i))
    if caps: faces+=[tuple(reversed(range(sides))),tuple(range((len(rings)-1)*sides,len(rings)*sides))]
    me=bpy.data.meshes.new(n);me.from_pydata(vs,[],faces);me.update()
    o=bpy.data.objects.new(n,me);part.objects.link(o);me.materials.append(m)
    for p in (list(me.polygons)[:-2] if caps else me.polygons): p.use_smooth=True
    return o

def tube(n,points,r,m):
    c=bpy.data.curves.new(n,'CURVE');c.dimensions='3D';c.resolution_u=3
    c.bevel_depth=r;c.bevel_resolution=3;c.use_fill_caps=True
    s=c.splines.new('POLY');s.points.add(len(points)-1)
    for p,co in zip(s.points,points):p.co=(*bpoint(*co),1)
    o=bpy.data.objects.new(n,c);part.objects.link(o);c.materials.append(m)

# Carcass is deliberately hollow: the door can open past 90 degrees without
# revealing a single solid block. Wrapped exterior encloses a separate liner.
for x in (-.269,.269):
    box('Outer folded steel side',x,.856,0,.052,1.562,.558,shell,.013)
    box('Inner moulded side',x*.929,.853,-.001,.014,1.47,.509,lining)
    box('Rolled rim',x, .85,.273,.045,1.49,.018,edge,.006)
box('Rear insulation',0,.854,-.251,.542,1.547,.056,shell,.009)
box('Rear formed liner',0,.865,-.214,.491,1.448,.024,lining)
box('Crown | rounded corner stamping',0,1.614,-.001,.590,.072,.556,shell,.016)
box('Interior ceiling',0,1.571,-.003,.502,.020,.504,lining)
box('Machine compartment',0,.109,.000,.581,.160,.547,shell,.012)
box('Bottom inner pan',0,.190,-.007,.509,.031,.498,lining)
for x in (-.232,.232):
    for f in (-.211,.188): loft('Levelling foot',x,f,[(.003,.021),(.012,.029),(.037,.029),(.048,.014)],trim,16)
box('Toe grille | recess',0,.100,.274,.486,.075,.016,black)
for i in range(5):box('Vent folded louvre',0,.073+i*.013,.284,.464,.0045,.014,shell,.0013)
for i in range(6):
    box('Moulded rear embossed rib',0,1.259+i*.039,-.194,.305,.012,.017,lining)
for h in (.527,.819,1.117,1.373):
    for x in (-.237,.237):box('Shelf support rail',x,h-.010,-.014,.028,.024,.353,lining)
    box('Removable shelf',0,h,-.029,.469,.015,.368,glass,.005)
    box('Rounded front shelf bumper',0,h+.001,.155,.477,.019,.016,binmat)
# Low drawer with actual open top, inset pull, stored produce.
box('Crisper bottom',0,.222,.002,.460,.019,.35,binmat)
for x in (-.220,.220):box('Crisper side',x,.328,.001,.018,.212,.352,binmat)
box('Crisper rear',0,.321,-.162,.446,.206,.018,binmat)
box('Crisper front',0,.306,.170,.460,.164,.022,binmat,.009)
box('Crisper scoop lip',0,.382,.178,.259,.022,.021,glass)
for x,h,f,r in [(-.117,.326,.012,.059),(.009,.326,-.009,.063),(.124,.340,.044,.058),(-.038,.374,.068,.052)]:
    loft('Small winter apple',x,f,[(h-r*.86,r*.25),(h-r*.62,r*.76),(h-r*.13,r),(h+r*.48,r*.91),(h+r*.82,r*.47),(h+r*.76,r*.13)],food,18)
    loft('Apple stem',x,f,[(h+r*.75,.0022),(h+r*.94,.0017)],trim,6)

def jar(n,x,h,f,r,height):
    loft(n+' | glazed jar',x,f,[(h,r*.84),(h+.006,r),(h+height*.71,r),(h+height*.84,r*.9),(h+height*.89,r*.73),(h+height,r*.73)],amber)
    loft(n+' | paper wrap',x,f,[(h+height*.23,r+.0007),(h+height*.62,r+.0007)],label)
    loft(n+' | rolled metal cap',x,f,[(h+height-.006,r*.80),(h+height-.003,r*.84),(h+height+.006,r*.84),(h+height+.008,r*.74)],foil)
jar('Preserve short',.092,.830,.011,.056,.117)
jar('Preserve tall',-.126,.830,-.057,.059,.165)
jar('Preserve spare',.039,1.384,-.080,.044,.109)
# Gable cartons with folded tent, crimped top and coloured sleeve.
def carton(n,x,h,f,w,d,ht):
    box(n+' | carton',x,h+ht*.5,f,w,ht,d,paper,.003)
    box(n+' | front print',x,h+ht*.56,f+d*.5+.0004,w*.91,ht*.36,.0013,blue,.0003)
    box(n+' | label panel',x-w*.12,h+ht*.59,f+d*.5+.0013,w*.42,.009,.001,label,.0001)
    t=ht*.20; verts=[bpoint(x+a*w,h+b*ht,f+c*d) for a,b,c in
        [(-.5,1,-.5),(.5,1,-.5),(.5,1,.5),(-.5,1,.5),(-.5,1.20,0),(.5,1.20,0)]]
    me=bpy.data.meshes.new(n);me.from_pydata(verts,[],[(0,1,5,4),(1,2,5),(2,3,4,5),(3,0,4),(3,2,1,0)]);me.update()
    o=bpy.data.objects.new(n+' | folded spout',me);part.objects.link(o);me.materials.append(paper)
    box(n+' | crimp',x,h+ht+t+.004,f,w,.009,.004,label,.001)
carton('Oat drink',-.133,.537,.021,.081,.082,.193)
carton('Cream',-.011,.537,-.038,.071,.074,.164)
# Sealed meal container and patterned insulated pouch.
for x,f in ((.109,.006),(-.092,-.041)):
    part=tin if x > 0 else base
    box('Provisions tin',x,1.167,f,.167,.078,.115,binmat,.010)
    box('Tin sealing lid',x,1.211,f,.174,.011,.122,foil,.004)
part=base
box('Recessed lamp housing',.0,1.552,.075,.132,.022,.043,binmat)
box('Milk glass lamp diffuser',.0,1.540,.075,.114,.008,.036,white)
box('Interior thermostat housing',.205,1.487,-.139,.057,.091,.100,lining,.009)
box('Thermostat marker',.172,1.484,-.111,.007,.041,.046,trim)
# Door's actual hinge pins on cabinet. Pivot lies just ahead of case edge so
# no part of the panel scuffs the outer shell during opening.
for h in (.142,1.542):
    box('Hinge cleat',-.268,h,.274,.041,.028,.059,trim)
    loft('Hinge pin',-.286,.298,[(h-.022,.009),(h+.022,.009)],edge,16)

part=door
box('Stamped full-height door',.286,.850,.018,.572,1.548,.057,shell,.016)
box('Inner food-safe door liner',.285,.850,-.016,.516,1.468,.019,lining,.011)
for x in (.035,.535):box('Magnetic bellows | vertical',x,.849,-.023,.014,1.462,.027,trim,.004)
for h in (.124,1.575):box('Magnetic bellows | horizontal',.285,h,-.023,.504,.014,.027,trim,.003)
# Door bins extend only 91 mm inside shell, leaving clearance to shelf noses.
for h,front_ht in ((.352,.097),(.734,.066),(1.275,.047)):
    box('Door bin | bottom',.275,h,-.064,.431,.012,.100,lining)
    for x in (.066,.484): box('Bin lugs',x,h+front_ht*.56,-.064,.015,front_ht+.008,.100,lining)
    box('Door bin | front stop',.275,h+front_ht*.52,-.109,.430,front_ht,.012,binmat,.004)
    box('Bin edge',.275,h+front_ht,-.108,.430,.009,.014,glass,.004)
for x,ht,m in ((.147,.147,blue),(.241,.128,amber),(.372,.163,white)):
    r=.027;h=.359;f=-.064
    loft('Door bottle',x,f,[(h,r*.78),(h+.003,r),(h+ht*.70,r),(h+ht*.84,r*.56),(h+ht*.94,r*.46)],m,24)
    loft('Bottle cap',x,f,[(h+ht*.92,r*.49),(h+ht,r*.49)],foil,18)
    loft('Bottle band',x,f,[(h+ht*.21,r+.0008),(h+ht*.45,r+.0008)],label,24)
# Solid bent-metal loop with reversible threaded fasteners and dark isolators.
for h in (.799,1.113):
    box('Handle insulating foot',.505,h,.048,.036,.037,.010,trim,.005)
    box('Handle escutcheon',.505,h,.056,.030,.031,.015,edge,.004)
tube('Continuous brushed handle',[(.505,.799,.057),(.505,.799,.074),(.505,.801,.081),(.505,.807,.085),(.505,.815,.087),
      (.505,1.097,.087),(.505,1.105,.085),(.505,1.111,.081),(.505,1.113,.074),(.505,1.113,.057)],.009,edge)
# Subtle formed crease, inlaid trim and a small physical badge, no fictitious brand.
box('Door toe seam',.285,.241,.0463,.537,.003,.0019,trim,.0006)
box('Appliance badge',.465,1.487,.047,.067,.017,.0026,edge,.0012)
for i in range(3):box('Badge score',.446+i*.015,1.487,.049,.008,.003,.001,trim,.0003)

part=meal
from random import Random
rng=Random(17023)
clay=finish('Breakfast stoneware | oatmeal glaze',(.618,.622,.527),.29)
line=finish('Hand-painted rim | indigo',(.068,.135,.164),.33)
crust=finish('Rye crust | split and toasted',(.188,.088,.035),.92)
crumb=finish('Rye crumb | malted',(.426,.278,.139),.88)
seed=finish('Toasted flax and oats',(.618,.441,.241),.82)
cheese=finish('Cheddar thin cut',(.829,.529,.146),.54)
green=finish('Pickled cucumber peel',(.107,.179,.046),.57)
flesh=finish('Cucumber flesh',(.385,.480,.147),.56)
pip=finish('Pale cucumber seeds',(.599,.617,.277),.63)
# Continuously revolved dish wall, low foot-ring and rolled glaze rim. Equal
# height adjacent circles on the underside and in the well form a closed shape.
loft('Ceramic plate',0,0,[(.004,.008),(.004,.040),(.001,.043),(.0,.049),(.002,.054),(.006,.057),
     (.007,.078),(.0078,.087),(.014,.107),(.020,.119),(.021,.120),(.0227,.120),
     (.0238,.118),(.021,.113),(.015,.098),(.010,.082),(.010,.006)],clay,48)
loft('Thin hand-painted rim',0,0,[(.0214,.1132),(.0222,.1149)],line,48,False)
# Cross-sections are hand-cut loops, rather than a stack of scaling cubes.
def irregular(name,outline,at,h,thickness,mat,upper=1):
    x,f,angle=at; co=cos(angle);si=sin(angle);vs=[]
    if thickness < .0021:
        # A sub-millimetre fleck seen from above needs a tiny low dome, not four
        # concentric rings, side walls and two caps. Its underside is embedded.
        vs=[bpoint(x+a*co-b*si,h,f+a*si+b*co) for a,b in outline]
        vs.append(bpoint(x,h+thickness,f));n=len(outline)
        me=bpy.data.meshes.new(name);me.from_pydata(vs,[],[((i+1)%n,i,n) for i in range(n)]);me.update()
        o=bpy.data.objects.new(name,me);part.objects.link(o);me.materials.append(mat)
        return
    for hh,sc in ((0,1),(.001,1.003),(thickness-.001,upper),(thickness,upper*.993)):
        for a,b in outline:
            vs.append(bpoint(x+sc*(a*co-b*si),h+hh,f+sc*(a*si+b*co)))
    n=len(outline);faces=[]
    for j in range(3):
        for i in range(n):
            k=(i+1)%n;faces.append((j*n+k,j*n+i,(j+1)*n+i,(j+1)*n+k))
    faces.extend([tuple(range(n)),tuple(reversed(range(3*n,4*n)))])
    me=bpy.data.meshes.new(name);me.from_pydata(vs,[],faces);me.update()
    o=bpy.data.objects.new(name,me);part.objects.link(o);me.materials.append(mat)
def ellipse(rx,rz,n=30,rough=.016):
    return [(cos(2*pi*i/n)*rx*r,sin(2*pi*i/n)*rz*r) for i in range(n) for r in [1+rng.uniform(-rough,rough)]]
outline=ellipse(.073,.051,38,.024)
irregular('Hand sliced loaf | rye crust',outline,(-.010,-.004,.33),.010,.012,crust,.965)
irregular('Exposed crumb',[(a*.946,b*.91) for a,b in outline],(-.010,-.004,.33),.0217,.0025,crumb)
# Thin uneven cheese envelope. One corner is folded over the damp pickle.
irregular('Cheddar slice', [(-.050,-.030),(-.021,-.031),(.047,-.030),(.049,-.006),(.046,.032),
     (.011,.030),(-.029,.033),(-.050,.030)],(-.010,-.006,.17),.0242,.0030,cheese)
for x,f,a in [(-.034,-.006,.41),(-.009,.004,-.21),(.015,.015,.32)]:
    o=ellipse(.017,.027,25,.03)
    irregular('Pickle | green edge',o,(x,f,a),.0275,.004,green)
    irregular('Pickle | cross section',[(i*.88,j*.90) for i,j in o],(x,f,a),.0309,.0019,flesh)
    for k in range(6):
        z=.011*cos(k*2*pi/6);u=.006*sin(k*2*pi/6)
        irregular('Pickle seed',ellipse(.0014,.0020,7), (x+u,f+z,a),.0326,.0011,pip)
for i in range(43):
    a=rng.uniform(0,2*pi);r=rng.uniform(.85,.96);x=-.010+.065*r*cos(a);f=-.004+.047*r*sin(a)
    irregular('Toasted crumb fleck',ellipse(.0016,.00085,6),(x,f,a),.0230,.0013,seed)
# A few genuinely separate crumbs belong on the plate and nowhere else.
for i in range(11):
    x=rng.uniform(.024,.084);f=rng.uniform(-.041,.034)
    irregular('Loose crumb',ellipse(.0017,.0013,7,.13),(x,f,i),.0108,.0016,crumb)
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'art_source/OutpostSeven_Stage23_Refrigerator.blend'),compress=True)
for co,out,origin in ((base,'fridge_stage23',(0,0,0)),(door,'fridge_door_stage23',hinge),
                      (tin,'stage23_meal_tin',tin_offset),(meal,'stage23_breakfast',meal_offset)):
    bpy.ops.object.select_all(action='DESELECT')
    objs=list(co.objects)
    for o in objs:o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    bpy.ops.object.convert(target='MESH')
    bpy.ops.object.join()
    obj=bpy.context.object;obj.name=out
    sc.cursor.location=(origin[0],-origin[2],origin[1])
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR');obj.location=(0,0,0)
    bpy.ops.export_scene.gltf(filepath=str(ROOT/'game/assets'/f'{out}.glb'),export_format='GLB',use_selection=True,
                              export_texcoords=False,export_animations=False,export_cameras=False,export_lights=False)
