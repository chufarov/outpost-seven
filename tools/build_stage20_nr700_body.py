"""Rebuild NR-700 exterior at unchanged body pivot; Blender 4.3.
All textures and body surface geometry original, not derived from commercial CAD.
Run: blender -b --python tools/build_stage20_nr700_body.py
"""
import bpy, math, random, os
from pathlib import Path
from mathutils import Vector
from math import sin, cos, pi
P=Path(__file__).resolve().parents[1]
OUT=P/'art_source'/'NR700_Stage20';OUT.mkdir(exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(P/'art_source/OutpostSeven_Exterior_Study.blend'))
src=bpy.data.collections['VEH_NR700_static_art']
retained=[o for o in src.objects if o.name.startswith(('Idler roller','Hub','Continuous track belt'))]
for o in list(bpy.data.objects):
 if o not in retained:bpy.data.objects.remove(o,do_unlink=True)
for o in retained:o.location-=Vector((10,-7,0))
C=bpy.data.collections.new('NR700 Stage20 fitted exterior'); bpy.context.scene.collection.children.link(C)
def B(p): return (p[0],-p[2],p[1])
def unB(p): return p[0],p[2],-p[1]
def mat(n,c,rough,m=0,alpha=1,texture=None):
 a=bpy.data.materials.new(n);a.use_nodes=True;a.diffuse_color=(*c,alpha);b=a.node_tree.nodes.get('Principled BSDF');b.inputs['Base Color'].default_value=(*c,1);b.inputs['Roughness'].default_value=rough;b.inputs['Metallic'].default_value=m;b.inputs['Alpha'].default_value=alpha
 if texture:
  for suffix,channel in [('color','Base Color'),('rough','Roughness'),('normal','Normal')]:
   i=a.node_tree.nodes.new('ShaderNodeTexImage');i.image=bpy.data.images.load(str(OUT/f'{texture}_{suffix}.png'),check_existing=True);i.image.pack()
   if suffix!='color':i.image.colorspace_settings.name='Non-Color'
   if suffix=='normal':
    nn=a.node_tree.nodes.new('ShaderNodeNormalMap');nn.inputs['Strength'].default_value=.55; a.node_tree.links.new(i.outputs['Color'],nn.inputs['Color']);a.node_tree.links.new(nn.outputs['Normal'],b.inputs[channel])
   else:a.node_tree.links.new(i.outputs['Color'],b.inputs[channel])
 if alpha<1:a.surface_render_method='DITHERED'
 return a
# Tileable physically plausible material swatches generated deterministically.
random.seed(47); N=128
for key,rgb,rough,amp,grain in [('cowling',(73,81,87),.47,5,.46),('polymer',(47,52,55),.71,7,.65),('vinyl',(48,51,53),.76,8,.95),('paint',(66,72,76),.56,6,.45),('steel',(131,140,146),.39,7,.35)]:
 rng=random.Random(key); heights=[]
 for y in range(N):
  for x in range(N):
   h=rng.uniform(-1,1)*grain
   if key=='vinyl':h+=.28*sin(x*.73+y*.37)+.19*sin(x*.31-y*.62)
   if key=='steel':h+=.22*sin(y*.88)
   heights.append(h)
 def image(kind,data):
  img=bpy.data.images.new(f'{key}_{kind}',width=N,height=N,alpha=False);img.colorspace_settings.name='sRGB' if kind=='color' else 'Non-Color';img.pixels.foreach_set(data);img.filepath_raw=str(OUT/f'{key}_{kind}.png');img.file_format='PNG';img.save();bpy.data.images.remove(img)
 color=[]; rr=[]; nn=[]
 for y in range(N):
  for x in range(N):
   h=heights[y*N+x];c=[max(0,min(1,(v+amp*h)/255)) for v in rgb];color.extend([*c,1]);v=rough+.035*h;rr.extend([v,v,v,1])
   dx=(heights[y*N+(x+1)%N]-heights[y*N+(x-1)%N])*.09;dy=(heights[((y+1)%N)*N+x]-heights[((y-1)%N)*N+x])*.09;n=Vector((-dx,-dy,1)).normalized();nn.extend([(q+1)/2 for q in n]+[1])
 image('color',color);image('rough',rr);image('normal',nn)
cow=mat('A | satin charcoal ABS shell',(.06,.07,.08),.47,0,texture='cowling')
poly=mat('B | grained side insert',(.035,.045,.05),.7,0,texture='polymer')
vinyl=mat('C | cold-weather waterproof vinyl',(.025,.028,.03),.76,0,texture='vinyl')
frame=mat('D | powder coated frame',(.04,.05,.06),.55,.65,texture='paint')
steel=mat('E | brushed alloy',(.30,.34,.36),.4,.85,texture='steel')
rubber=mat('F | gasket and traction rubber',(.011,.013,.014),.91)
shadow=mat('G | vent cavity',(.007,.009,.010),.83)
trim=mat('H | cold gray metal trim',(.33,.36,.38),.4,.65)
yellow=mat('I | safety yellow',(.76,.44,.026),.54,.18)
amber=mat('J | amber reflector',(.64,.15,.014),.36,.1)
red=mat('K | rear reflector',(.51,.022,.018),.28,.05)
lens=mat('L | clear optic',(.74,.83,.88),.17,.1)
glass=mat('M | curved polycarbonate',(.65,.78,.85),.13,.0,.12)
dash=mat('N | unlit display',(.019,.032,.035),.27)
def reg(name,o,m):
 o.name=name
 for coll in list(o.users_collection):coll.objects.unlink(o)
 C.objects.link(o)
 if m:o.data.materials.append(m)
 return o
def bevel(o,b=.012,segments=3):
 if b>0:
  mod=o.modifiers.new('Manufacturing edge radius','BEVEL');mod.width=b;mod.segments=segments
  o.modifiers.new('Surface normals','WEIGHTED_NORMAL')
def uv(o,scale=3):
 if not o.data.uv_layers:layer=o.data.uv_layers.new(name='SurfaceUV')
 else:layer=o.data.uv_layers.active
 for f in o.data.polygons:
  axis=max(range(3),key=lambda j:abs(f.normal[j]));a,b=[j for j in range(3) if j!=axis]
  for l in f.loop_indices:
   p=o.data.vertices[o.data.loops[l].vertex_index].co;layer.data[l].uv=(p[a]*scale,p[b]*scale)
def mesh(name,v,f,m,b=0,smooth=False):
 d=bpy.data.meshes.new(name);d.from_pydata([B(p) for p in v],[],f);d.update();o=bpy.data.objects.new(name,d);C.objects.link(o);o.data.materials.append(m)
 bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT');o.select_set(False)
 if smooth:
  for face in d.polygons:face.use_smooth=True
 uv(o);bevel(o,b);return o
def box(name,p,d,m,b=.012,angle=0):
 bpy.ops.mesh.primitive_cube_add(size=1,location=B(p));o=bpy.context.object;o.dimensions=(d[0],d[2],d[1]);o.rotation_euler[0]=angle;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);reg(name,o,m);uv(o);bevel(o,b);return o
def tube(name,pts,r,m,segments=8):
 # explicit capped sweep; no expensive curve tessellation
 vv=[];ff=[]
 for i,p in enumerate(pts):
  pp=Vector(p);t=(Vector(pts[min(i+1,len(pts)-1)])-Vector(pts[max(0,i-1)])).normalized()
  ref=Vector((0,1,0)) if abs(t.y)<.9 else Vector((1,0,0));u=t.cross(ref).normalized();v=t.cross(u).normalized()
  for j in range(segments):vv.append(tuple(pp+r*(cos(j*2*pi/segments)*u+sin(j*2*pi/segments)*v)))
 for i in range(len(pts)-1):
  for j in range(segments):ff.append((i*segments+j,i*segments+(j+1)%segments,(i+1)*segments+(j+1)%segments,(i+1)*segments+j))
 ff.extend([tuple(reversed(range(segments))),tuple(range((len(pts)-1)*segments,len(pts)*segments))]);return mesh(name,vv,ff,m,0,True)
def loft(name,sections,m,b=.014):
 # z, half width, bottom, shoulder, crown; rounded chamfered transverse contour
 vv=[];ff=[]
 for z,w,lo,sh,hi in sections:
  vv.extend([(x*w,y,z) for x,y in [(-.68,lo),(-.94,lo+.025),(-1,sh-.055),(-.92,sh),(-.72,hi-.018),(-.36,hi),(0,hi+.009),(.36,hi),(.72,hi-.018),(.92,sh),(1,sh-.055),(.94,lo+.025),(.68,lo),(0,lo-.005)]])
 n=14
 for k in range(len(sections)-1):
  for j in range(n):ff.append((k*n+j,k*n+(j+1)%n,(k+1)*n+(j+1)%n,(k+1)*n+j))
 ff.extend([tuple(reversed(range(n))),tuple(range((len(sections)-1)*n,len(sections)*n))]);return mesh(name,vv,ff,m,b)
def sidepanel(name,side,coords,m,thick=.018,b=.006):
 # each point is outer positive x,y,z
 v=[(side*x,y,z) for x,y,z in coords]+[(side*(x-thick),y,z) for x,y,z in coords];n=len(coords);f=[tuple(range(n)),tuple(reversed(range(n,n*2)))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
 return mesh(name,v,f,m,b)
# Structural tunnel and lower belly pan. Engine cover split from narrow alloy under-seat tunnel.
loft('Extruded tunnel chassis',[(-1.51,.27,.39,.55,.57),(-1.20,.32,.40,.57,.60),(-.60,.31,.40,.57,.63),(-.19,.33,.41,.58,.64),(.11,.35,.43,.60,.69)],frame,.012)
loft('Impact resistant lower belly',[(.02,.37,.45,.60,.66),(.34,.44,.42,.65,.70),(.75,.45,.42,.63,.70),(1.04,.38,.43,.58,.66),(1.33,.29,.45,.55,.61),(1.49,.18,.46,.51,.56)],poly,.016)
# Sculpturally distinct hood geometry. Preserve seat anchor and handle clearance.
loft('Upper hood shell',[(-.10,.32,.60,.69,.74),(.10,.43,.60,.80,.92),(.29,.44,.66,.91,1.005),(.51,.43,.67,.95,1.035),(.74,.42,.64,.89,1.00),(.97,.37,.61,.79,.91),(1.18,.31,.54,.69,.80),(1.40,.23,.52,.62,.68),(1.48,.15,.52,.57,.61)],cow,.016)
# Main saddle max height .885 m matches previous driving clamp.
loft('Seat fitted sculpted vinyl',[(-1.17,.22,.65,.79,.82),(-1.03,.25,.65,.83,.875),(-.81,.27,.64,.82,.872),(-.60,.26,.65,.80,.867),(-.37,.25,.66,.80,.866),(-.13,.22,.68,.80,.867),(0,.17,.69,.79,.854)],vinyl,.022)
for s in [-1,1]:
 # coherent panel surfaces: dark gap under hood and side molding edged with colored accent
 pts=[(.42,.64,.08),(.452,.72,.24),(.462,.84,.42),(.459,.86,.72),(.39,.77,.97),(.335,.66,1.17),(.305,.56,1.25),(.40,.55,.78),(.445,.55,.31)]
 sidepanel('Side cover recessed seam '+str(s),s,[(x+.010,y,z) for x,y,z in pts],shadow,.028,.01)
 sidepanel('Injection-molded service side panel '+str(s),s,[(.436,.66,.12),(.466,.73,.27),(.475,.83,.43),(.471,.84,.70),(.409,.76,.95),(.345,.66,1.14),(.32,.578,1.20),(.411,.58,.77),(.455,.58,.34)],poly,.023,.012)
 # raised triangular shoulder style with rounded edges, contrast satin
 sidepanel('Upper shell fin '+str(s),s,[(.467,.76,.27),(.477,.835,.45),(.471,.831,.70),(.412,.76,.96),(.442,.73,.75),(.46,.725,.46)],cow,.012,.008)
 # recessed ventilation aperture and inset louver bank
 sidepanel('Heat extraction vent cavity '+str(s),s,[(.477,.71,.35),(.488,.753,.44),(.484,.767,.67),(.468,.72,.78),(.477,.66,.67),(.487,.66,.42)],shadow,.018,.009)
 for j in range(7):
  z=.385+j*.053;x=.49-.026*max(0,(z-.62)/.18)
  sidepanel('Slanted airflow louver '+str(s)+str(j),s,[(x,.664,z-.013),(x+.003,.676,z+.016),(x+.004,.75,z+.041),(x,.756,z+.015)],frame,.006,.003)
 # side fasteners and panel clip (hex crowns on transverse axis)
 for y,z,x in [(.65,.19,.454),(.62,.85,.427),(.69,1.04,.365),(.83,.74,.454)]:
  tube('Torx fastener',[(s*x,y,z),(s*(x+.013),y,z)],.013,steel,8);tube('Torx recessed socket',[(s*(x+.013),y,z),(s*(x+.014),y,z)],.004,rubber,6)
 tube('Side trim yellow safety line',[(s*.452,.609,.17),(s*.47,.613,.45),(s*.445,.615,.79),(s*.36,.626,1.06)],.008,yellow,7)
 tube('Seat piping',[(s*.163,.79,.00),(s*.214,.803,-.13),(s*.248,.805,-.37),(s*.258,.806,-.60),(s*.26,.821,-.82),(s*.235,.835,-1.03),(s*.193,.79,-1.17)],.005,rubber)
 # board bridge and machined traction holes (geometric open-grid, no fake inset black boxes)
 tube('Running-board outer perimeter',[(s*.30,.485,.48),(s*.51,.485,.41),(s*.555,.485,.23),(s*.555,.485,-.72),(s*.515,.485,-.94),(s*.30,.485,-.94)],.018,frame,10)
 for x in [.35,.51]:box('Alloy board longitudinal rail',(s*x,.457,-.19),(.036,.039,1.34),steel,.008)
 for j in range(15):
  z=-.87+j*.091;box('Traction cleat',(s*.431,.475,z),(.15,.021,.028),steel,.007,angle=.08)
 for z in [-.82,-.38,.05,.37]:tube('Support gusset',[(s*.31,.43,z),(s*.53,.46,z)],.019,frame)
 # outer rear tunnel rails and rear baggage rack
 tube('Tunnel flange',[(s*.32,.56,-1.48),(s*.34,.57,-.25),(s*.37,.55,.16)],.016,trim)
 tube('Rack upright and side rails',[(s*.29,.59,-1.50),(s*.31,.73,-1.48),(s*.31,.74,-1.25),(s*.30,.72,-1.03),(s*.29,.62,-1.03)],.022,frame,10)
 for z in [-1.46,-1.11]:tube('Rack stay',[(s*.31,.61,z),(s*.30,.49,z+.04)],.017,frame)
 # front lamps: sculpted slanted optical panels integrated into nose, individual facets not cuboids
 sidepanel('Front lamp side profile',s,[(.12,.68,1.43),(.22,.72,1.37),(.29,.78,1.24),(.28,.65,1.31),(.20,.61,1.39)],shadow,.01,.004)
 # lens face approx forward slope: x,y,z
 vv=[(s*.027,.61,1.442),(s*.14,.616,1.44),(s*.267,.68,1.342),(s*.276,.75,1.294),(s*.190,.762,1.321),(s*.07,.697,1.427)]
 mesh('Faceted optical lens',vv,[(0,1,2,3,4,5)],lens,.003)
 tube('Headlamp gasket',vv+[vv[0]],.008,rubber,8)
 for j in range(4):
  x=.07+j*.044;z=1.437-max(0,x-.12)*.64;y=.649+max(0,x-.08)*.33
  box('Projector rib',(s*x,y,z),(.016,.047,.012),trim,.004)
 sidepanel('Amber side marker',s,[(.32,.56,1.13),(.35,.566,1.05),(.352,.594,1.05),(.323,.588,1.13)],amber,.007,.004)
# rear deck, realistic crossbars, rear lamp and flexible mud flap
box('Rack lower deck',(0,.585,-1.30),(.55,.05,.43),frame,.012)
for z in [-1.45,-1.36,-1.27,-1.18,-1.09]:tube('Rack lateral bar',[(-.31,.629,z),(.31,.629,z)],.017,steel)
tube('Rear rack hand grip',[(-.31,.734,-1.48),(-.24,.748,-1.53),(.24,.748,-1.53),(.31,.734,-1.48)],.024,frame,12)
box('Rear stop lamp bezel',(0,.56,-1.523),(.30,.074,.035),shadow,.013)
box('Rear stop lamp lens',(0,.56,-1.546),(.258,.046,.017),red,.007)
for j in range(6):box('Tail lamp prism rib',(-.107+j*.043,.56,-1.556),(.005,.035,.005),trim,.001)
box('Rear flexible mudflap',(0,.31,-1.545),(.51,.26,.023),rubber,.013,angle=-.12)
# bumper follows original nose limits
tube('Front tubular impact guard',[(-.39,.45,1.18),(-.37,.43,1.45),(-.26,.43,1.56),(0,.43,1.60),(.26,.43,1.56),(.37,.43,1.45),(.39,.45,1.18)],.027,frame,12)
for s in [-1,1]:tube('Impact guard mount',[(s*.34,.43,1.38),(s*.24,.54,1.32)],.018,steel)
# instrument pod on agreed chassis plane. Plane slopes up towards +Z.
# Legacy controls occupy y=1.04,z=.33; keep central riser approx same.
loft('Dashboard pod',[(.39,.18,.93,.97,1.005),(.48,.23,.95,1.012,1.045),(.62,.23,.98,1.10,1.147),(.72,.20,.99,1.12,1.177)],poly,.016)
ang=math.radians(36); ctr=Vector((0,1.123,.56));n=Vector((0,cos(ang),-sin(ang)));v=Vector((0,sin(ang),cos(ang)))
def oriented_patch(name,center,w,h,m):
 cc=Vector(center);vv=[tuple(cc+Vector((x,0,0))+v*y) for x,y in [(-w/2,-h/2),(w/2,-h/2),(w/2,h/2),(-w/2,h/2)]]
 return mesh(name,vv,[(0,1,2,3)],m,0)
oriented_patch('Instrument dark screen backing',ctr-n*.001,.30,.145,dash)
for s in [-1,1]:
 for j in range(2):
  p=ctr+Vector((s*.19,0,0))+v*(-.022+j*.045);oriented_patch('Cockpit rubber switch',p,.028,.027,rubber)
# Curved, transparent windshield. Bottom and top edges curve continuously.
wind=[]
for row in range(9):
 t=row/8;y=1.035+.45*t;hw=.319-.083*t;basez=.65-.25*t
 wind.append([(hw*u,y-.035*u*u*t,basez-.11*u*u) for u in [-1,-.8,-.6,-.4,-.2,0,.2,.4,.6,.8,1]])
vv=[p for row in wind for p in row];ff=[(i*11+j,i*11+j+1,(i+1)*11+j+1,(i+1)*11+j) for i in range(8) for j in range(10)]
o=mesh('Formed transparent polycarbonate wind deflector',vv,ff,glass,0,True)
tube('Windshield base molding',wind[0],.014,rubber,9);tube('Windshield upper protective edging',wind[-1],.004,poly,7)
for j in [0,-1]:
 tube('Windshield lateral edge',[row[j] for row in wind],.005,poly,7)
for s in [-1,1]:
 tube('Windshield mounting arm',[(s*.26,.98,.69),(s*.302,1.035,.54),(s*.284,1.18,.44)],.012,frame)
 tube('Windshield bolt',[(s*.28,1.055,.54),(s*.29,1.055,.548)],.010,steel,8)
# Save actual editable .blend then bake all visual meshes for export with single mesh and grouped materials.
objs=[o for o in bpy.data.objects if o.type in {'MESH','CURVE'}]
for o in objs:o.select_set(False)
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_NR700_Stage20.blend'))
dg=bpy.context.evaluated_depsgraph_get();bpy.ops.object.select_all(action='DESELECT');items=[]
for o in objs:
 m=bpy.data.meshes.new_from_object(o.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg);q=bpy.data.objects.new(o.name+'_export',m);bpy.context.scene.collection.objects.link(q);q.matrix_world=o.matrix_world.copy();q.select_set(True);items.append(q)
bpy.context.view_layer.objects.active=items[0];bpy.ops.object.join();o=bpy.context.object;o.name='NR700 Body Stage20'
# Reset baked local origin to original asset pivot.
bpy.context.scene.cursor.location=(0,0,0);bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
bpy.ops.export_scene.gltf(filepath=str(P/'game/assets/nr700_body_stage20.glb'),export_format='GLB',use_selection=True,export_apply=True,export_materials='EXPORT')
print('BODY_STAGE20',len(objs),len(o.data.vertices),len(o.data.polygons),'bounds',o.dimensions[:])
