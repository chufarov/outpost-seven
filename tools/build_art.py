import bpy, math, random, os
from mathutils import Vector
from pathlib import Path
P=Path(__file__).resolve().parents[1]; A=P/'game/assets'; A.mkdir(exist_ok=True)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
for m in list(bpy.data.materials):bpy.data.materials.remove(m)
random.seed(7)
def B(p):return (p[0],-p[2],p[1])
def mat(n,c,rough=.6,metal=0,tex=None,alpha=1,em=0):
 m=bpy.data.materials.new(n);m.use_nodes=True;m.diffuse_color=(*c,alpha);bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*c,1);bs.inputs['Roughness'].default_value=rough;bs.inputs['Metallic'].default_value=metal;bs.inputs['Alpha'].default_value=alpha
 if em:bs.inputs['Emission Color'].default_value=(*c,1);bs.inputs['Emission Strength'].default_value=em
 if tex:
  t=m.node_tree.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(str(P/'art_source/textures'/tex),check_existing=True);m.node_tree.links.new(t.outputs['Color'],bs.inputs['Base Color'])
 if alpha<1:m.surface_render_method='DITHERED'
 return m
pine=mat('Pine panels',(.49,.31,.16),.65,tex='pine.png');floor=mat('Oiled floor',(.34,.22,.11),.56,tex='floor.png');dark=mat('Charcoal vertical boards',(.026,.029,.035),.72,tex='darkwood.png');black=mat('Powder coated black',(.025,.028,.032),.42);steel=mat('Brushed steel',(.32,.35,.37),.29,.8);white=mat('Offwhite enamel',(.85,.83,.76),.35);cream=mat('Cotton linen',(.64,.62,.56),.88);cloth=mat('Slate blanket',(.17,.22,.25),.9,tex='cloth.png');blue=mat('Deep blue fabric',(.023,.055,.12),.9);orange=mat('Rescue orange',(.87,.24,.045),.6);rubber=mat('Rubber',(.015,.017,.02),.81);snow=mat('Fresh snow',(.84,.9,.95),.83);glass=mat('Single glass pane',(.69,.85,.96),.11,0,alpha=.12);blackglass=mat('Instrument glass',(.047,.06,.07),.19);led=mat('Warm amber',(.99,.52,.15),.44,em=2.2);screen=mat('Radio amber backlight',(.28,.65,.38),.4,em=1.5);coffee=mat('Coffee',(.055,.016,.006),.26);paper=mat('Filter paper',(.82,.76,.62),.93);bark=mat('Spruce bark',(.11,.075,.045),.97);greens=[mat('Spruce needles '+str(i),c,.96) for i,c in enumerate([(.035,.095,.073),(.055,.14,.105),(.075,.16,.12)])];skin=mat('Prototype hand skin',(.56,.30,.18),.58);nail=mat('Nail',(.63,.39,.29),.48)
COL=None

def register(obj,n,m=None):
 obj.name=n
 if COL:
  for c in list(obj.users_collection):c.objects.unlink(obj)
  COL.objects.link(obj)
 if m:obj.data.materials.append(m)
 return obj

def box(n,p,d,m,bevel=.02,rot=0):
 bpy.ops.mesh.primitive_cube_add(size=1,location=B(p));o=bpy.context.object;o.dimensions=(d[0],d[2],d[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.rotation_euler[2]=-rot
 if bevel:
  k=o.modifiers.new('Rounded edges','BEVEL');k.width=bevel;k.segments=2
  k=o.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
 return register(o,n,m)

def uv(n,p,d,m):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=10,location=B(p));o=bpy.context.object;o.scale=(d[0]/2,d[2]/2,d[1]/2);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 for poly in o.data.polygons:poly.use_smooth=True
 return register(o,n,m)

def lathe(n,p,profile,m,steps=40):
 verts=[];faces=[]
 for rad,y in profile:
  for i in range(steps):
   t=i*2*math.pi/steps;verts.append(B((p[0]+rad*math.cos(t),p[1]+y,p[2]+rad*math.sin(t))))
 for k in range(len(profile)-1):
  for i in range(steps):j=(i+1)%steps;faces.append((k*steps+i,k*steps+j,(k+1)*steps+j,(k+1)*steps+i))
 mesh=bpy.data.meshes.new(n);mesh.from_pydata(verts,[],faces);mesh.update();o=bpy.data.objects.new(n,mesh);COL.objects.link(o);o.data.materials.append(m)
 for f in mesh.polygons:f.use_smooth=True
 return o

def tube(n,pts,r,m):
 c=bpy.data.curves.new(n,'CURVE');c.dimensions='3D';c.resolution_u=12;c.bevel_depth=r;c.bevel_resolution=3;s=c.splines.new('POLY');s.points.add(len(pts)-1)
 for q,p in zip(s.points,pts):q.co=(*B(p),1)
 o=bpy.data.objects.new(n,c);COL.objects.link(o);o.data.materials.append(m);return o

def beam(n,a,b,w,m,depth=None):
 pos=tuple((a[i]+b[i])/2 for i in range(3));o=box(n,pos,(w,math.dist(a,b),depth or w),m,min(w*.2,.008));o.rotation_mode='QUATERNION';o.rotation_quaternion=Vector(B(tuple(b[i]-a[i] for i in range(3)))).to_track_quat('Z','Y');return o

def mesh(n,v,f,m):
 d=bpy.data.meshes.new(n);d.from_pydata([B(q) for q in v],[],f);d.update();o=bpy.data.objects.new(n,d);COL.objects.link(o);o.data.materials.append(m);return o

def text(n,t,p,size,m,rot=(0,0,0)):
 d=bpy.data.curves.new(n,'FONT');d.body=t;d.size=size;d.align_x='CENTER';d.align_y='CENTER';o=bpy.data.objects.new(n,d);COL.objects.link(o);o.location=B(p);o.rotation_euler=rot;d.materials.append(m);return o

def coll(name):
 global COL
 COL=bpy.data.collections.new(name);bpy.context.scene.collection.children.link(COL);return COL

def export(c,name):
 bpy.ops.object.select_all(action='DESELECT')
 for o in c.objects:o.select_set(True)
 bpy.context.view_layer.objects.active=next(iter(c.objects));bpy.ops.export_scene.gltf(filepath=str(A/(name+'.glb')),export_format='GLB',use_selection=True,export_apply=True,export_yup=True,export_texcoords=True,export_normals=True,export_materials='EXPORT')

def shell():
 c=coll('ARC_01_cabin_shell')
 # cabin floor top at 0, exterior plank and warm interior panelling
 for i in range(42):box('Floor plank %02d'%i,(-4.1+i*.2,-.07,0),(.194,.14,4.76),floor,.004)
 for x in [-4.18,4.18]:
  # east wall doorway centered z=.6, width 1.08; west solid
  for z0,z1 in ([(-2.4,2.4)] if x<0 else [(-2.4,.06),(1.14,2.4)]):
   count=max(1,int((z1-z0)/.145));w=(z1-z0)/count
   for i in range(count):
    z=z0+(i+.5)*w;box('Exterior siding',(x,1.31,z),(.14,2.64,w-.008),dark,.004);box('Inner pine',(x+(.10 if x<0 else -.10),1.31,z),(.022,2.64,w-.004),pine,.003)
  if x>0:box('Door header',(x,2.45,.6),(.2,.37,1.08),dark,.008)
 for i in range(57):
  x=-4.14+i*.148;box('North facade',(x,1.34,-2.36),(.142,2.68,.16),dark,.004);box('North lining',(x,1.34,-2.25),(.142,2.68,.024),pine,.002)
 # Solid sheathing behind individually modelled boards: no sky leakage at seams.
 box('North continuous backing',(0,1.34,-2.30),(8.4,2.68,.04),dark,.001)
 box('West continuous backing',(-4.12,1.31,0),(.04,2.64,4.8),dark,.001)
 for z0,z1 in [(-2.4,.06),(1.14,2.4)]:box('East continuous backing',(4.12,1.31,(z0+z1)/2),(.04,2.64,z1-z0),dark,.001)
 # back gable
 mesh('Back gable',[(-4.21,2.68,-2.35),(4.21,2.68,-2.35),(0,4.28,-2.35)],[(0,1,2)],dark)
 mesh('Back lining',[(-4.16,2.66,-2.24),(4.16,2.66,-2.24),(0,4.22,-2.24)],[(2,1,0)],pine)
 # roof panels, pine ceiling, exterior seams and separate snow mantle
 for sign in [-1,1]:
  a=(0,4.30,0);b=(sign*4.44,2.62,0);length=math.dist(a,b)
  for i in range(34):
   z=-2.54+i*.153;beam('Standing seam roof', (a[0],a[1],z),(b[0],b[1],z),.155,black,.058)
  for i in range(18):
   z=-2.25+i*.26;beam('Cedar ceiling lining',(0,4.17,z),(sign*4.15,2.58,z),.25,pine,.035)
  mesh('Roof snow '+str(sign),[(0,4.39,-2.65),(sign*4.50,2.70,-2.65),(sign*4.50,2.70,2.65),(0,4.39,2.65)],[(0,1,2,3) if sign>0 else (3,2,1,0)],snow)
  beam('South rake trim',(0,4.26,2.46),(sign*4.2,2.64,2.46),.16,black,.16)
 box('Front top rail',(0,2.68,2.36),(8.4,.13,.18),black,.01)
 for x in [-4.12,-2.05,0,2.05,4.12]:box('Glazing mullion',(x,1.34,2.36),(.10,2.67,.17),black,.008)
 for x in [-3.085,-1.025,1.025,3.085]:box('South glazing',(x,1.33,2.37),(1.95,2.53,.014),glass,.001)
 for sign in [-1,1]:
  mesh('Triangular glazing',[(0,2.76,2.37),(sign*4.0,2.76,2.37),(0,4.18,2.37)],[(0,1,2)],glass)
 beam('Upper central post',(0,2.68,2.36),(0,4.22,2.36),.10,black)
 box('Front sill',(0,.075,2.36),(8.4,.13,.22),black,.008)
 # deck and deck stairs in front of east door
 for i in range(22):box('Terrace boards',(-4.18+i*.395,-.10,3.28),(.383,.18,1.72),floor,.006)
 for i in range(9):box('East landing planks',(4.92,-.10,-.27+i*.19),(1.5,.18,.18),floor,.006)
 for j in range(3):box('Door steps',(5.7+j*.26,-.12-j*.14,.55),(.38,.13,1.0),floor,.012)
 for x in [-3.8,0,3.8]:
  for z in [-2,1.9,3.8]:box('Foundation steel pier',(x,-.38,z),(.19,.62,.19),black,.01)
 # ridge beam, warm fixture tracks, vent
 beam('Ridge beam',(0,4.04,-2.2),(0,4.04,2.2),.12,pine,.18)
 for x in [-2.7,2.7]:box('Concealed warm strip',(x,3.00,0),(.055,.045,4.1),led,.004)
 box('Exterior porch light',(4.30,2.27,.61),(.16,.28,.26),black,.025);box('Porch amber lens',(4.39,2.27,.61),(.025,.18,.18),led,.012)
 return c

def furnishing():
 c=coll('INT_01_static_furniture')
 # bed at left/back: low frame, mattress, bedside table
 box('Bed frame',(-2.95,.28,-1.22),(1.45,.38,2.05),pine,.045);box('Mattress seam',(-2.95,.52,-1.22),(1.44,.22,2.02),cream,.07)
 box('Pillow',(-2.95,.68,-2.0),(.69,.20,.41),cream,.08);box('Headboard',(-2.95,.50,-2.23),(1.49,.89,.075),pine,.025)
 box('Bedside cabinet',(-1.92,.34,-1.95),(.46,.61,.53),pine,.025);box('Bedside top',(-1.92,.66,-1.95),(.52,.06,.59),floor,.012)
 # kitchen built against back wall, cabinet front facing +z
 for i,x in enumerate([.35,1.02,1.69,2.36,3.03,3.70]):
  box('Kitchen cabinet carcass '+str(i),(x,.45,-1.92),(.64,.86,.61),pine,.015);box('Kitchen drawer '+str(i),(x,.61,-1.60),(.60,.21,.03),pine,.012);tube('Drawer handle '+str(i),[(x-.13,.61,-1.56),(x+.13,.61,-1.56)],.011,black)
 box('Counter',(2.03,.94,-1.92),(4.05,.08,.72),floor,.018)
 box('Backsplash',(2.02,1.13,-2.24),(4.03,.32,.035),pine,.006)
 # sink decorative
 box('Sink rim',(3.61,.989,-1.91),(.45,.018,.43),steel,.025);box('Sink inner',(3.61,.998,-1.91),(.37,.02,.35),black,.022)
 tube('Faucet',[(3.61,1.0,-2.16),(3.61,1.30,-2.16),(3.61,1.34,-2.09),(3.61,1.34,-1.97),(3.61,1.26,-1.93)],.018,steel)
 # wall cabinet two side panels, shelves, internal space, door separate
 for x in [.12,1.16]:box('Wall cupboard side',(x,1.84,-2.0),(.055,.66,.42),pine,.009)
 for y in [1.50,1.84,2.18]:box('Wall cupboard shelf',(.64,y,-2.0),(1.08,.055,.43),pine,.008)
 box('Cupboard backing',(.64,1.84,-2.21),(1.08,.66,.025),pine,.006)
 # desk front left, two legs sets
 box('Desk top',(-2.66,.78,1.37),(1.55,.075,.7),floor,.024)
 for x in [-3.25,-2.08]:
  for z in [1.08,1.64]:box('Desk steel legs',(x,.37,z),(.055,.70,.055),black,.01)
 box('Chair seat',(-2.64,.45,.62),(.55,.12,.52),cloth,.07);box('Chair back',(-2.64,.86,.39),(.55,.68,.12),cloth,.07)
 for x in [-2.85,-2.43]:
  for z in [.45,.78]:box('Chair legs',(x,.20,z),(.055,.40,.055),pine,.012)
 # chair/window nook
 box('Window lounge seat',(2.69,.40,1.46),(.82,.29,.82),cloth,.10);box('Window lounge back',(2.69,.80,1.79),(.82,.65,.18),cloth,.10)
 for x in [2.31,3.07]:
  for z in [1.15,1.80]:box('Chair frame',(x,.20,z),(.05,.4,.05),pine,.012)
 box('Bench at door',(3.2,.43,.25),(1.2,.10,.46),pine,.018)
 for x in [2.75,3.67]:box('Bench legs',(x,.21,.25),(.075,.42,.3),black,.01)
 for i in range(7):box('Radiator panel',(-4.0,.38,-.6+i*.1),(.12,.58,.075),white,.012)
 box('Floor rug',(-.4,.015,.7),(1.8,.028,1.16),cloth,.015)
 # lamp on desk
 lathe('Desk lamp base',(-3.17,.82,1.58),[(0,0),(.12,0),(.12,.025),(0,.025)],black)
 tube('Lamp upright',[(-3.17,.85,1.58),(-3.17,1.22,1.58),(-3.04,1.35,1.54)],.019,black)
 lathe('Lamp shade',(-3.04,1.24,1.54),[(.15,0),(.12,.17),(.105,.18),(.135,0)],white)
 return c

def simpleasset(name,fn,at):
 c=coll(name);fn();export(c,name)
 # Place model in editable master scene at its actual intended anchor (after export).
 for o in c.objects:o.location+=Vector(B(at))
 return c

shellc=shell();export(shellc,'cabin_shell');furnc=furnishing();export(furnc,'cabin_furniture')
# Individual movable assets have origin at logical base or hinge.
simpleasset('blanket',lambda:box('Folded heavy quilt',(0,.025,0),(1.39,.082,1.47),cloth,.038),(-2.95,.65,-.88))
def alarm():
 box('Alarm housing',(0,.047,0),(.21,.095,.12),black,.02);box('Alarm display',(0,.05,.062),(.177,.065,.008),blackglass,.008);text('Time','07:12',(0,.053,.067),.043,led,(math.pi/2,0,0));box('Alarm button',(0,.098,0),(.12,.013,.047),steel,.006)
simpleasset('alarm',alarm,(-1.92,.70,-1.95))
def cabinetdoor():
 box('Cupboard door',(0.49,0,0),(.99,.655,.045),pine,.012);tube('Cupboard handle',[(.88,-.08,.04),(.88,.09,.04)],.012,black)
simpleasset('cupboard_door',cabinetdoor,(.10,1.84,-1.769))
def door():
 box('Insulated door',(0,1.041,.51),(.065,2.08,1.02),dark,.025);box('Inner pine face',(-.043,1.041,.51),(.022,2.04,.98),pine,.015)
 tube('Handle',[(-.10,1.01,.92),(-.10,1.01,.72),(-.052,1.01,.72)],.018,steel)
 for y in [.21,1.01,1.83]:box('Hinge',(.025,y,.008),(.09,.09,.07),steel,.01)
simpleasset('entry_door',door,(4.10,0,.065))
def mug():
 lathe('Enamel cup shell',(0,0,0),[(0,.0),(.041,.0),(.046,.012),(.048,.09),(.049,.103),(.047,.105),(.044,.103),(.043,.014),(0,.014)],white,64)
 lathe('Dark enamel rim',(0,0,0),[(.048,.101),(.0495,.103),(.048,.105),(.045,.105)],black,64)
 tube('Handle',[(.047,.082,0),(.066,.083,0),(.081,.069,0),(.079,.042,0),(.064,.029,0),(.047,.030,0)],.008,white)
simpleasset('mug',mug,(.43,1.55,-1.99))
simpleasset('coffee_level',lambda:lathe('Liquid surface',(0,0,0),[(0,0),(.0415,0),(.043,.002)],coffee,64),(9,0,0))
def brewer():
 box('Coffee machine base',(0,.025,0),(.28,.05,.34),black,.025);box('Coffee machine rear',(0,.215,-.112),(.28,.35,.106),black,.025);box('Brew chamber',(0,.37,0),(.28,.105,.32),black,.028)
 lathe('Spout',(0,.23,.059),[(.017,0),(.02,.012),(.02,.08)],steel,32);box('Mug plate',(0,.057,.055),(.20,.012,.20),steel,.018)
 box('Reservoir transparent',(0,.27,-.071),(.21,.20,.08),glass,.019);box('Brew control button',(.088,.37,.166),(.046,.033,.014),led,.006)
 for x in [-.10,.10]:box('Side panel',(x,.20,-.111),(.009,.31,.14),steel,.012)
simpleasset('brewer',brewer,(1.76,.98,-1.92))
def holder():
 lathe('Filter basket',(0,0,0),[(.025,0),(.071,.061),(.075,.065),(.069,.065),(.022,.008)],black,48);box('Filter handle',(.111,.045,0),(.105,.024,.024),black,.008)
simpleasset('filter_holder',holder,(1.76,1.27,-1.86))
simpleasset('paper_filter',lambda:lathe('Pleated filter',(0,0,0),[(.018,0),(.064,.054),(.066,.06),(.060,.06),(.017,.006)],paper,64),(1.03,.99,-1.87))
def spoon():
 uv('Spoon bowl',(0,.009,0),(.044,.022,.066),steel);box('Spoon handle',(0,.009,.092),(.016,.01,.16),steel,.006)
simpleasset('spoon',spoon,(1.25,1.00,-1.60))
def jar():
 lathe('Coffee jar',(0,0,0),[(0,0),(.057,0),(.064,.02),(.064,.151),(.055,.163),(0,.163)],coffee,48);lathe('Lid',(0,.16,0),[(0,0),(.062,0),(.062,.025),(0,.025)],black,48);box('Paper label',(0,.084,.063),(.087,.077,.004),paper,.002);text('Coffee label','COFFEE',(0,.087,.067),.018,coffee,(math.pi/2,0,0))
simpleasset('coffee_jar',jar,(1.08,.98,-2.10))
def jug():
 lathe('Jug shell',(0,0,0),[(0,0),(.068,0),(.073,.015),(.064,.125),(.068,.145),(.064,.149),(.059,.145),(.058,.016),(0,.016)],glass,48)
 tube('Jug handle',[(.063,.13,0),(.101,.13,0),(.11,.09,0),(.096,.034,0),(.067,.029,0)],.009,black)
simpleasset('jug',jug,(2.43,.98,-1.77))
simpleasset('reservoir_lid',lambda:box('Reservoir hinged lid',(0,0,0),(.24,.027,.12),black,.012),(1.76,1.40,-2.03))
def radio():
 box('Radio shell',(0,.087,0),(.34,.174,.23),black,.018);box('Radio screen',(-.065,.105,.118),(.163,.059,.009),screen,.007);text('Station ID','07  CH 3',(-.065,.105,.125),.026,black,(math.pi/2,0,0))
 for i in range(7):box('Radio grille',(.09,.03+i*.017,.12),(.08,.008,.01),steel,.003)
 for x in [.103,.147]:lathe('Rubber dial',(x,.175,.04),[(.022,0),(.022,.026),(0,.026)],rubber,24)
 tube('Whip aerial',[(.143,.18,-.07),(.14,.55,-.08)],.005,black)
simpleasset('radio',radio,(-2.14,.824,1.48))
def mic():
 box('Hand microphone',(0,.039,0),(.073,.078,.042),black,.013);box('PTT',(0,.040,.023),(.045,.033,.007),rubber,.008)
 for i in range(4):box('Mic grille',(0,.015+i*.007,.023),(.035,.003,.006),steel,.001)
simpleasset('microphone',mic,(-1.86,.825,1.47))
def mapart():
 box('Paper map',(0,.002,0),(.45,.004,.32),paper,.001);tube('Blue route',[(-.15,.007,-.07),(-.11,.007,.035),(.01,.007,-.02),(.11,.007,.07),(.16,.007,.10)],.0025,blue);tube('Lake shore',[(.09,.006,-.14),(.1,.006,-.03),(.17,.006,.02),(.21,.006,.12)],.003,blue);text('Map lettering','LOON LAKE',(.145,.009,-.074),.021,black,(0,0,0));tube('Map pencil',[(-.17,.013,.12),(-.055,.013,.12)],.005,pine)
simpleasset('map',mapart,(-2.70,.827,1.33))
def postcard():
 box('Cardstock',(0,.002,0),(.14,.004,.095),white,.001);text('Postcard note','3',(.04,.007,.025),.029,black,(0,0,0))
simpleasset('postcard',postcard,(1.34,1.004,-2.06))
# Prototype articulated-looking close hand with separate fingers and sleeve. Separate meshes, not final anatomy or skeleton.
def hand():
 uv('Palm',(0,0,0),(.084,.035,.125),skin);uv('Thenar',(-.027,-.004,.012),(.045,.034,.058),skin)
 for i,(x,length) in enumerate([(-.033,.073),(-.011,.088),(.012,.083),(.034,.063)]):
  pts=[(x,0,-.045),(x,-.005,-.045-length*.43),(x,-.015,-.045-length*.80),(x,-.033,-.045-length)]
  tube('Finger '+str(i),pts,.0095 if i<3 else .008,skin);uv('Fingertip '+str(i),pts[-1],(.017,.017,.018),skin)
 tube('Thumb',[(-.032,0,.00),(-.064,-.012,-.018),(-.071,-.021,-.044)],.013,skin)
 uv('Thumb tip',(-.071,-.021,-.044),(.023,.022,.025),skin)
 uv('Wrist',(0,0,.081),(.068,.043,.09),skin);box('Thermal cuff',(0,0,.135),(.085,.061,.10),blue,.025);uv('Sleeve',(0,0,.258),(.118,.095,.24),blue)
simpleasset('hand_right',hand,(9,1,0))
# Exterior study. Small terrain with irregular snow field and layered spruce silhouette.
def exterior():
 c=coll('ENV_01_near_ground')
 v=[];f=[];N=41;step=3
 for j in range(N):
  for i in range(N):
   x=(i-N//2)*step;z=(j-N//2)*step;r=math.hypot(x,z);y=-.68+min(1,r/15)*(.45*math.sin(x*.15)*math.cos(z*.13)+.2*math.sin(z*.25))
   v.append((x,y,z))
 for j in range(N-1):
  for i in range(N-1):a=j*N+i;f.append((a,a+N,a+N+1,a+1))
 o=mesh('Snowfield',v,f,snow)
 for pol in o.data.polygons:pol.use_smooth=True
 export(c,'terrain_near');return c
exterior()
def spruce():
 tube('Trunk',[(0,0,0),(0,6.6,0)],.095,bark)
 for layer in range(10):
  h=1+layer*.52;rad=1.6*(1-layer/12);count=8
  for i in range(count):
   ang=i*math.tau/count+layer*.71; dx=math.cos(ang);dz=math.sin(ang);s=rad*random.uniform(.76,1.15);tip=(dx*s,h-.35,dz*s)
   beam('Branch',(0,h,0),tip,.045,bark,.05)
   # overlapping wedge foliage each branch, asymmetry and visible gaps
   verts=[(0,h+.25,0),(dx*s,h-.37,dz*s),(dx*s*.55-dz*.43,h-.08,dz*s*.55+dx*.43),(dx*s*.55+dz*.43,h-.08,dz*s*.55-dx*.43),(dx*s*.45,h+.29,dz*s*.45)]
   mesh('Needle bough',verts,[(0,2,4),(2,1,4),(1,3,4),(3,0,4),(0,3,1,2)],random.choice(greens))
   top=[(dx*s*.13,h+.22,dz*s*.13),(dx*s*.82,h-.16,dz*s*.82),(dx*s*.50-dz*.25,h+.025,dz*s*.50+dx*.25),(dx*s*.44+dz*.24,h+.045,dz*s*.44-dx*.24),(dx*s*.45,h+.32,dz*s*.45)]
   mesh('Snow bough cap',top,[(0,2,4),(2,1,4),(1,3,4),(3,0,4)],snow)
 return
simpleasset('spruce',spruce,(10,0,8))
# Pack source assets and save editable assembled cabin; references kept outside .blend and game.
for im in bpy.data.images:
 if im.source=='FILE':
  try:im.pack()
  except:pass
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source'/'OutpostSeven_Stage01.blend'))
print('ART_EXPORT_OK',len(list(A.glob('*.glb'))))
