"""NR700 running gear, dimensions in metres; local Godot coordinates map (x,y,z)->(x,-z,y)."""
import bpy, math, json, os
from pathlib import Path
from mathutils import Vector
P=Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
def V(q):return Vector((q[0],-q[2],q[1]))
def mat(n,c,r,m=0):
 a=bpy.data.materials.new(n);a.diffuse_color=(*c,1);a.use_nodes=True;s=a.node_tree.nodes.get('Principled BSDF');s.inputs['Base Color'].default_value=(*c,1);s.inputs['Roughness'].default_value=r;s.inputs['Metallic'].default_value=m;return a
rub=mat('01 EPDM grip / track',(.024,.028,.031),.84);ski=mat('02 sintered UHMW polyethylene',(.035,.044,.052),.71);rail=mat('03 brushed carbon steel',(.20,.24,.28),.41,.84);dark=mat('04 oxide steel',(.049,.057,.063),.52,.72);yellow=mat('05 utility safety yellow molded polymer',(.86,.61,.018),.34);plastic=mat('06 injection molded nylon',(.043,.047,.051),.6);metal=mat('07 zinc plated hardware',(.36,.39,.42),.34,.88);red=mat('08 engine stop cap',(.43,.012,.008),.45);canvas=mat('09 belt carcass',(.045,.047,.045),.86)
parts={};curr=[]
def add(o,n,m):
 o.name=n;o.data.materials.append(m);curr.append(o);return o
def mesh(n,vs,fs,m,bev=0,smooth=False):
 me=bpy.data.meshes.new(n);me.from_pydata([V(v) for v in vs],[],fs);me.update();o=bpy.data.objects.new(n,me);bpy.context.scene.collection.objects.link(o);add(o,n,m)
 if bev: b=o.modifiers.new('Mold edge radius','BEVEL');b.width=bev;b.segments=2
 if smooth:
  for p in me.polygons:p.use_smooth=True
 return o
def tube(n,pts,r,m,sides=12,radii=None):
 vs=[];fs=[]
 for i,p in enumerate(pts):
  p=Vector(p);t=(Vector(pts[min(i+1,len(pts)-1)])-Vector(pts[max(0,i-1)])).normalized();a=t.cross(Vector((0,1,0)))
  if a.length<.05:a=t.cross(Vector((1,0,0)))
  a.normalize();b=t.cross(a);rad=r if radii is None else radii[i]
  for j in range(sides):ang=j*math.tau/sides;vs.append(tuple(p+rad*(a*math.cos(ang)+b*math.sin(ang))))
 for i in range(len(pts)-1):
  for j in range(sides):k=i*sides+j;l=i*sides+(j+1)%sides;fs.append((k,l,l+sides,k+sides))
 fs += [tuple(reversed(range(sides))),tuple(range((len(pts)-1)*sides,len(pts)*sides))]
 return mesh(n,vs,fs,m,0,True)
def block(n,loc,dimensions,m,bevel=.004):
 bpy.ops.mesh.primitive_cube_add(size=1,location=V(loc));o=bpy.context.object;o.dimensions=(dimensions[0],dimensions[2],dimensions[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);add(o,n,m)
 if bevel:mod=o.modifiers.new('Radiused edges','BEVEL');mod.width=bevel;mod.segments=2
 return o
def pin(n,a,b,r,m,sides=12):return tube(n,[a,b],r,m,sides)
def export(n):
 global curr
 parts[n]=list(curr);bpy.ops.object.select_all(action='DESELECT');dg=bpy.context.evaluated_depsgraph_get();tmp=[]
 for o in curr:
  me=bpy.data.meshes.new_from_object(o.evaluated_get(dg));q=bpy.data.objects.new(o.name+'.game',me);bpy.context.scene.collection.objects.link(q);q.matrix_world=o.matrix_world.copy();q.select_set(True);tmp.append(q)
 bpy.context.view_layer.objects.active=tmp[0];bpy.ops.object.join();o=bpy.context.object;o.name=n;bpy.context.scene.cursor.location=(0,0,0);bpy.ops.object.origin_set(type='ORIGIN_CURSOR');bpy.ops.object.transform_apply(location=True,rotation=True,scale=True);o.data.calc_loop_triangles();print(n,'triangles',len(o.data.loop_triangles),'materials',len(o.data.materials));bpy.ops.export_scene.gltf(filepath=str(P/'game/assets'/f'{n}.glb'),export_format='GLB',use_selection=True,export_apply=True);bpy.data.objects.remove(o,do_unlink=True);curr=[]
# Local bar pivot (0,1.04,.33). Exact original rubber centres +/- .37, +.02, -.09.
tube('Bent steel handlebar', [(-.475,.02,-.09),(-.28,.02,-.09),(-.245,.071,-.046),(-.19,.079,-.004),(-.12,-.01,.06),(.12,-.01,.06),(.19,.079,-.004),(.245,.071,-.046),(.28,.02,-.09),(.475,.02,-.09)],.021,rail,16)
block('Steering bridge', (0,-.025,.06),(.17,.064,.10),dark,.014)
for x in [-.062,.062]:
 block('Bar half-clamp',(x,.004,.06),(.035,.035,.086),rail,.007)
 for z in [.031,.087]:pin('Clamp socket fastener',(x,.024,z),(x,.028,z),.008,metal,6)
for sign in [-1,1]:
 a,b=sorted((sign*.265,sign*.475));pin('Grip rubber body',(a,.02,-.09),(b,.02,-.09),.032,rub,20)
 for j in range(13):
  x=a+.013+j*.015;pin('Grip molded circumferential rib',(x,.02,-.09),(x+.004,.02,-.09),.034,rub,16)
 for x in [a+.006,b-.006]:pin('Grip retaining flange',(x-.004,.02,-.09),(x+.004,.02,-.09),.036,plastic,16)
 x=sign*.245;block('Switch housing',(x,.024,-.085),(.046,.070,.080),plastic,.009)
 pin('Housing screw',(x,.061,-.078),(x,.065,-.078),.006,metal,6)
# Brake lever (left). The glove anchor remains unobstructed; lever forward of rubber.
block('Master cylinder',(-.25,.04,-.015),(.064,.062,.105),dark,.009)
block('Reservoir cap',(-.25,.077,-.012),(.055,.014,.078),plastic,.003)
tube('Forged brake lever',[(-.252,.035,-.028),(-.300,.025,.004),(-.36,.017,.013),(-.415,.019,-.002),(-.444,.024,-.006)],.008,rail,10,[.012,.011,.009,.008,.012]);pin('Brake pivot screw',(-.252,.009,-.028),(-.252,.059,-.028),.009,metal,8)
tube('Brake hydraulic line',[(-.25,.035,.043),(-.16,-.024,.095),(-.10,-.087,.097),(-.04,-.13,.07)],.007,rub,8)
# Right thumb throttle behind grip at inner edge; no overlap of gripping surface.
block('Throttle pivot shell',(.245,.001,-.125),(.044,.045,.047),plastic,.008)
tube('Thumb throttle paddle',[(.242,-.008,-.132),(.262,-.013,-.156),(.284,-.014,-.164)],.013,plastic,10,[.010,.012,.013]);block('Throttle pad',(.285,-.011,-.163),(.034,.013,.028),rub,.004)
block('Emergency cutoff',(.245,.068,-.118),(.031,.023,.032),red,.007)
for s in [-1,1]:tube('Control harness',[(s*.245,-.005,-.05),(s*.17,-.04,.07),(s*.07,-.105,.09)],.006,rub,8)
export('nr700_bar_stage20')
# Ski local pivot +/- .42,.20,.73. Original track begins z=-.50, tip z=.91; ground base y=-.165.
for side in ['l','r']:
 sections=[(-.51,.114,-.115),(-.45,.150,-.145),(-.33,.174,-.165),(-.15,.184,-.166),(.10,.187,-.166),(.32,.180,-.161),(.50,.166,-.135),(.65,.142,-.071),(.76,.106,.005),(.84,.060,.075),(.90,.024,.115)]
 vs=[];f=[]
 # Eight-sided molded cross section, centre keel and side lips
 for z,w,y in sections:
  vs.extend([(-w*.5,y+.016,z),(-w*.38,y+.003,z),(-w*.12,y-.006,z),(w*.12,y-.006,z),(w*.38,y+.003,z),(w*.5,y+.016,z),(w*.47,y+.045,z),(0,y+.031,z),(-w*.47,y+.045,z)])
 for i in range(len(sections)-1):
  for j in range(9):k=i*9+j;l=i*9+(j+1)%9;f.append((k,l,l+9,k+9))
 f.extend([tuple(reversed(range(9))),tuple(range((len(sections)-1)*9,len(sections)*9))]);mesh('Ski molded hull',vs,f,ski,.003,True)
 for sx in [-1,1]:
  tube('Raised ski lip',[(sx*w*.45,y+.046,z) for z,w,y in sections],.006,ski,8)
  tube('Longitudinal top rib',[(sx*w*.31,y+.035,z) for z,w,y in sections[1:-2]],.005,plastic,8)
 tube('Replaceable steel runner',[(0,-.159,-.40),(0,-.175,-.30),(0,-.177,.30),(0,-.147,.49),(0,-.10,.60)],.009,rail,8)
 # Spindle y=0 local. Attachment plates accommodate existing suspension axes.
 for sx in [-1,1]:
  mesh('Molded pedestal cheek',[(sx*.055,-.122,-.145),(sx*.055,-.122,.15),(sx*.055,.034,.022),(sx*.055,.034,-.037),(sx*.043,-.122,-.145),(sx*.043,-.122,.15),(sx*.043,.034,.022),(sx*.043,.034,-.037)],[(0,1,2,3),(7,6,5,4),(0,4,5,1),(3,2,6,7),(0,3,7,4),(1,5,6,2)],plastic,.003)
 pin('Ski axle pin',(-.066,0,0),(.066,0,0),.018,rail,12)
 for sx in [-1,1]:pin('Ski axle hex',(sx*.066,0,0),(sx*.074,0,0),.024,metal,6)
 # Broad U-loop follows original height +.17 and attaches at nose/tip. Twin legs and cross grip.
 pts=[(0,-.039,.44),(0,.055,.49),(0,.141,.56),(0,.183,.64),(0,.182,.71),(0,.145,.78),(0,.093,.82),(0,.066,.84)]
 tube('Utility loop',pts,.022,yellow,14,[.028,.024,.023,.023,.023,.021,.022,.026])
 for z,y in [(.44,-.09),(.84,.069)]:
  block('Loop reinforced base',(0,y+.025,z),(.070,.028,.077),yellow,.012)
  for x in [-.021,.021]:pin('Loop fastener',(x,y+.037,z),(x,y+.042,z),.007,metal,6)
 export('nr700_ski_'+side+'_stage20')
# Outward is negative Y at bottom of oval; shared mesh budget under 500 triangles per instance.
# Full belt width 0.55 and pitch 0.066. Chevron traction bars are segmented for flexibility.
block('Flexible tread pad',(0,-.002,0),(.548,.014,.051),canvas,.002)
for x,z,ang in [(-.195,-.004,-1),(-.067,.006,-1),(.067,.006,1),(.195,-.004,1)]:
 vs=[(x-.058,-.009,z-.014),(x+.058,-.009,z-.014+ang*.013),(x+.058,-.009,z+.014+ang*.013),(x-.058,-.009,z+.014),(x-.052,-.030,z-.008),(x+.052,-.030,z-.008+ang*.013),(x+.052,-.030,z+.008+ang*.013),(x-.052,-.030,z+.008)]
 mesh('Chevron grouser',vs,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],rub)
export('nr700_tread_stage20')
# Reference 1m normalized shock, local Y, lower -0.5 upper +0.5; Godot scales longitudinally to actual link distance.
# Physical X/Z radii are retained by a nonuniform Y scale; no duplicate chassis geometry.
for end in [-.5,.5]:
 pin('Forged shock eye transverse bushing',(-.036,end,0),(.036,end,0),.030,dark,16)
 pin('Shock eye axle',(-.043,end,0),(.043,end,0),.016,metal,12)
 for x in [-.044,.044]:pin('Shock eye axle hex',(x,end,0),(x*1.14,end,0),.023,metal,6)
pin('Polished piston shaft',(0,-.46,0),(0,.22,0),.014,metal,16)
pin('Damper main cylinder',(0,-.03,0),(0,.46,0),.028,rail,16)
for y in [-.26,.34]:pin('Spring seat',(0,y-.018,0),(0,y+.018,0),.052,dark,20)
pts=[]
for i in range(145):
 t=i/144; ang=t*8*math.tau; pts.append((.047*math.cos(ang),-.25+.58*t,.047*math.sin(ang)))
tube('Powder coated helical suspension spring',pts,.0085,yellow,9)
pin('Adjuster collar',(0,.30,0),(0,.345,0),.035,plastic,14)
export('nr700_strut_stage20')
# A-arm link mesh in normalized Y. End-to-end bushing centers at +/- .5 for both upper and lower arms.
for end in [-.5,.5]:
 pin('Control arm forged end bushing',(-.036,end,0),(.036,end,0),.027,dark,16)
 pin('Control arm fastener',(-.041,end,0),(.041,end,0),.012,metal,12)
 for x in [-.042,.042]:pin('Control arm axle hex',(x,end,0),(x*1.14,end,0),.019,metal,6)
tube('Press formed control arm body',[(0,-.48,0),(0,-.32,0),(0,0,.012),(0,.32,0),(0,.48,0)],.024,dark,12,[.021,.028,.030,.028,.021])
tube('Rear stiffening rib',[(0,-.32,.014),(0,0,.040),(0,.32,.014)],.009,rail,8)
export('nr700_link_stage20')
# Editable separate components; collection transforms position them for studio preview, original origins unchanged in GLBs.
positions={'nr700_bar_stage20':(0,1.04,.33),'nr700_ski_l_stage20':(-.42,.20,.73),'nr700_ski_r_stage20':(.42,.20,.73),'nr700_tread_stage20':(0,.044,-.4),'nr700_strut_stage20':(.65,.45,.45),'nr700_link_stage20':(-.65,.45,.45)}
for n,objects in parts.items():
 c=bpy.data.collections.new(n);bpy.context.scene.collection.children.link(c)
 for o in objects:
  for uc in list(o.users_collection):uc.objects.unlink(o)
  c.objects.link(o);o.location+=V(positions[n])
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_NR700_Stage20_RunningGear.blend'))
