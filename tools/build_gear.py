# Original wearable/equipment prototype assets. No official insignia or copied photos.
import bpy,math,random
from pathlib import Path
from mathutils import Vector
P=Path(__file__).resolve().parents[1];A=P/'game/assets';random.seed(77)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
for m in list(bpy.data.materials):bpy.data.materials.remove(m)
def B(p):return (p[0],-p[2],p[1])
def mat(n,c,rough=.75,metal=0,alpha=1):
 m=bpy.data.materials.new(n);m.use_nodes=True;m.diffuse_color=(*c,alpha);b=m.node_tree.nodes.get('Principled BSDF');b.inputs['Base Color'].default_value=(*c,1);b.inputs['Roughness'].default_value=rough;b.inputs['Metallic'].default_value=metal;b.inputs['Alpha'].default_value=alpha;return m
navy=mat('Deep navy expedition textile',(.024,.049,.105),.87);orange=mat('Rescue orange',(.87,.285,.025),.72);stripe=mat('Reflective panels',(.64,.69,.72),.36,.1);black=mat('Rubber and leather',(.019,.024,.028),.85);steel=mat('Fastener alloy',(.28,.31,.34),.37,.8);glass=mat('Helmet visor',(.60,.74,.85),.16,0,.24);fur=mat('Dark hood trim',(.18,.12,.08),.94);paper=mat('Supply label',(.82,.83,.76),.7);amber=mat('Beacon amber shell',(.91,.34,.035),.27);pine=mat('Pine rack',(.50,.34,.17),.7)
C=None
def coll(n):
 global C;C=bpy.data.collections.new(n);bpy.context.scene.collection.children.link(C);return C

def reg(n,o,m):
 o.name=n
 for c in list(o.users_collection):c.objects.unlink(o)
 C.objects.link(o)
 if m:o.data.materials.append(m)
 return o

def box(n,p,d,m,r=.015):
 bpy.ops.mesh.primitive_cube_add(size=1,location=B(p));o=bpy.context.object;o.dimensions=(d[0],d[2],d[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 if r:mod=o.modifiers.new('Softened stitched edge','BEVEL');mod.width=r;mod.segments=3;o.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
 return reg(n,o,m)
def uv(n,p,d,m):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=14,location=B(p));o=bpy.context.object;o.scale=(d[0]/2,d[2]/2,d[1]/2);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 for f in o.data.polygons:f.use_smooth=True
 return reg(n,o,m)
def tube(n,pts,r,m):
 d=bpy.data.curves.new(n,'CURVE');d.dimensions='3D';d.resolution_u=12;d.bevel_depth=r;d.bevel_resolution=3;s=d.splines.new('POLY');s.points.add(len(pts)-1)
 for q,p in zip(s.points,pts):q.co=(*B(p),1)
 o=bpy.data.objects.new(n,d);C.objects.link(o);o.data.materials.append(m);return o

def loft(n,rings,mats,indices=None,steps=24):
 # rings: x,y,z, half-width, depth. Woven fold modulation, closed crown.
 v=[];f=[];ids=[]
 for j,(cx,y,cz,rx,rz) in enumerate(rings):
  for i in range(steps):
   t=i*math.tau/steps;k=1+.025*math.sin(5*t+j*.8)+.018*math.sin(9*t-j*.9);v.append((cx+rx*k*math.cos(t),y,cz+rz*k*math.sin(t)))
 for j in range(len(rings)-1):
  for i in range(steps):f.append((j*steps+i,j*steps+(i+1)%steps,(j+1)*steps+(i+1)%steps,(j+1)*steps+i));ids.append(indices[j] if indices else 0)
 f.append(tuple(reversed(range(steps))));ids.append(0);f.append(tuple(range((len(rings)-1)*steps,len(rings)*steps)));ids.append(0)
 d=bpy.data.meshes.new(n);d.from_pydata([B(p) for p in v],[],f);d.update();o=bpy.data.objects.new(n,d);C.objects.link(o)
 for m in mats:d.materials.append(m)
 for q,i in zip(d.polygons,ids):q.material_index=i;q.use_smooth=True
 return o

def export(c,n,at):
 bpy.ops.object.select_all(action='DESELECT')
 for o in c.objects:o.select_set(True)
 bpy.context.view_layer.objects.active=next(iter(c.objects));bpy.ops.export_scene.gltf(filepath=str(A/(n+'.glb')),export_format='GLB',use_selection=True,export_apply=True,export_materials='EXPORT')
 for o in c.objects:o.location+=Vector(B(at))
def parka():
 c=coll('CLO_Parka');loft('Insulated torso',[(0,0,0,.30,.15),(0,.065,0,.31,.155),(0,.25,0,.28,.14),(0,.45,0,.285,.15),(0,.54,0,.30,.15),(0,.66,0,.28,.14),(0,.74,0,.16,.12)], [navy,orange,stripe],[0,0,0,2,1,1])
 # two independently modelled padded sleeves and reflective bands
 for side in [-1,1]:
  loft('Sleeve',[(side*.39,.11,.015,.075,.085),(side*.40,.20,.01,.095,.105),(side*.39,.32,0,.106,.11),(side*.35,.46,0,.117,.127),(side*.28,.66,0,.13,.125)], [navy,orange,stripe],[0,2,0,1])
  box('Flap pocket',(side*.16,.23,.145),(.18,.19,.035),navy,.018);box('Pocket flap',(side*.16,.32,.16),(.185,.050,.03),navy,.009)
  for y in [.11,.24,.39]:tube('Stitched seam',[(side*.25,y,.09),(side*.16,y+.006,.14),(side*.055,y,.15)],.002,black)
 box('Storm flap',(0,.39,.151),(.045,.70,.018),navy,.008);tube('Zipper',[(.018,.06,.163),(.018,.73,.147)],.004,steel);box('Pull tab',(.018,.55,.177),(.016,.043,.010),steel,.004)
 loft('Padded collar',[(0,.69,0,.16,.12),(0,.80,0,.14,.12),(0,.83,0,.135,.11)], [navy]);
 # hood behind collar, fur clumps around arch
 uv('Hood back',(0,.67,-.16),(.38,.39,.25),navy)
 pts=[]
 for i in range(17):a=i*math.pi/16;pts.append((.18*math.cos(a),.73+.16*math.sin(a),-.13))
 tube('Hood fur rim',pts,.025,fur)
 for i in range(40):a=random.random()*math.pi;uv('Trim clump',(.18*math.cos(a),.73+.16*math.sin(a),-.12),(.025,.038,.03),fur)
 box('Original rescue patch',(.16,.59,.151),(.10,.069,.009),orange,.01)
 d=bpy.data.curves.new('Designation','FONT');d.body='7';d.size=.041;d.align_x='CENTER';o=bpy.data.objects.new('Station number',d);C.objects.link(o);o.location=B((.16,.585,.16));o.rotation_euler=(math.pi/2,0,0);d.materials.append(paper)
 export(c,'gear_parka',(0,0,0))
parka()
c=coll('CLO_folded_trousers');box('Folded bib trousers',(0,.064,0),(.38,.12,.34),navy,.04);box('Fold seam',(0,.125,0),(.35,.023,.31),navy,.013);tube('Bib strap',[(-.10,.14,-.12),(-.10,.14,.10)],.014,black);tube('Bib strap',[ (.10,.14,-.12),(.10,.14,.10)],.014,black);export(c,'gear_trousers',(1,0,0))
for i in [0,1]:
 c=coll('CLO_boot_'+str(i));box('Tread sole',(0,.034,0),(.16,.068,.32),black,.025);box('Toe box',(0,.10,-.065),(.15,.114,.19),black,.043);loft('Insulated boot',[(0,.07,.07,.073,.082),(0,.16,.07,.077,.081),(0,.25,.07,.071,.074),(0,.36,.07,.080,.072)],[navy,black],[0,0,1]);
 for j in range(6):box('Tread lug',(0,.010,-.12+j*.045),(.158,.016,.028),black,.003)
 for j in range(4):tube('Lace crossing',[(-.035,.13+j*.044,-.011),(.035,.16+j*.044,-.011)],.005,steel)
 export(c,'gear_boot_'+str(i),(2+i*.4,0,0))
for i in [0,1]:
 c=coll('CLO_glove_'+str(i));uv('Palm',(0,.027,0),(.092,.048,.125),navy);box('Cuff',(0,.026,.072),(.105,.059,.074),navy,.018);box('Cuff reflective stripe',(0,.059,.075),(.095,.006,.02),stripe,.002)
 for j,x in enumerate([-.033,-.012,.013,.036]):tube('Insulated finger',[(x,.026,-.036),(x,.023,-.067),(x,.011,-.096+abs(j-1)*.008)],.012,black)
 tube('Thumb',[(-.039,.028,.004),(-.067,.021,-.02),(-.065,.01,-.048)],.015,black);export(c,'gear_glove_'+str(i),(3+i*.3,0,0))
c=coll('CLO_helmet');loft('Composite helmet shell',[(0,.015,0,.11,.14),(0,.04,0,.14,.15),(0,.12,0,.145,.16),(0,.18,0,.126,.143),(0,.225,0,.073,.083),(0,.245,0,.005,.005)],[black,navy],[0,1,1,0,0]);box('Helmet chin guard',(0,.075,-.12),(.22,.067,.085),black,.033);uv('Dark face recess',(0,.13,-.128),(.206,.108,.07),black);uv('Visor',(0,.133,-.155),(.218,.11,.026),glass);box('Chin strap',(0,.014,-.03),(.05,.024,.13),black,.009);box('Original orange service mark',(.10,.167,0),(.016,.051,.056),orange,.006);export(c,'gear_helmet',(4,0,0))
c=coll('GEAR_radio');box('Portable radio shell',(0,.086,0),(.075,.17,.047),black,.012);box('Push-to-talk',(-.041,.103,0),(.016,.046,.026),navy,.006);box('Display',(0,.116,.026),(.050,.027,.005),paper,.002);tube('Whip aerial',[(.025,.17,-.01),(.021,.34,-.01)],.006,black);export(c,'gear_radio',(4.5,0,0))
c=coll('GEAR_bag');box('Expedition bag base',(0,.11,0),(.60,.22,.30),navy,.060);box('Rubber base',(0,.035,0),(.60,.07,.30),black,.023);box('Orange zipper ridge',(0,.235,0),(.56,.022,.04),orange,.01);tube('Carry handle',[(-.10,.23,0),(-.08,.32,0),(.08,.32,0),(.10,.23,0)],.015,black)
for x in [-.20,.20]:tube('Compression strap',[(x,.035,-.16),(x,.25,-.16),(x,.26,.16),(x,.035,.16)],.014,black);box('Buckle',(x,.13,.16),(.055,.058,.019),steel,.006)
export(c,'gear_bag',(5,0,0))
c=coll('GEAR_throw');loft('Orange rescue line bag',[(0,0,0,.068,.068),(0,.05,0,.074,.074),(0,.19,0,.070,.07),(0,.24,0,.044,.044)],[orange,black],[0,0,1]);tube('Loop',[(0,.24,0),(.055,.30,0),(.09,.27,0),(0,.24,0)],.011,navy);export(c,'gear_throw',(5.8,0,0))
c=coll('GEAR_blanket');box('Thermal package',(0,.04,0),(.22,.08,.15),steel,.02);box('Orange packaging band',(0,.085,0),(.10,.011,.15),orange,.005);export(c,'gear_blanket',(6.2,0,0))
c=coll('GEAR_beacon');loft('Beacon base',[(0,0,0,.061,.061),(0,.055,0,.061,.061),(0,.065,0,.054,.054)],[black]);loft('Amber cap',[(0,.063,0,.054,.054),(0,.10,0,.051,.051),(0,.14,0,.035,.035),(0,.154,0,.006,.006)],[amber]);export(c,'gear_beacon',(6.5,0,0))
c=coll('INT_gear_rack');
for y in [0,.45,.84,1.20]:box('Open equipment shelf',(0,y,0),(.46,.045,.78),pine,.01)
for z in [-.37,.37]:box('Shelf side frame',(0,.61,z),(.46,1.22,.045),pine,.009)
export(c,'gear_rack',(7,0,0))
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source'/'OutpostSeven_Gear_Stage02.blend'));print('GEAR_ART_OK')
