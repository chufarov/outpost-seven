# Original editable environment and stationary NR-700 art study. Blender 4.3.2.
import bpy,math,random
from mathutils import Vector
from pathlib import Path
P=Path(__file__).resolve().parents[1];A=P/'game/assets'
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
for m in list(bpy.data.materials):bpy.data.materials.remove(m)
random.seed(72)
def B(p):return (p[0],-p[2],p[1])
def mat(n,c,rough=.7,metal=0,alpha=1):
 m=bpy.data.materials.new(n);m.use_nodes=True;m.diffuse_color=(*c,alpha);b=m.node_tree.nodes.get('Principled BSDF');b.inputs['Base Color'].default_value=(*c,1);b.inputs['Roughness'].default_value=rough;b.inputs['Metallic'].default_value=metal;b.inputs['Alpha'].default_value=alpha;return m
snow=mat('Snow cover',(.80,.86,.92),.88);snow_shadow=mat('Windpacked snow',(.65,.73,.81),.9);rock=mat('Granite outcrop',(.24,.28,.32),.94);bark=mat('Spruce bark',(.11,.078,.048),.98);needles=[mat('Needles '+str(i),c,.94) for i,c in enumerate([(.022,.055,.042),(.035,.087,.063),(.06,.13,.09),(.084,.17,.12)])];body=mat('NR-700 graphite',(.028,.036,.043),.43);panel=mat('Matte polymer',(.061,.074,.083),.65);rubber=mat('Track rubber',(.013,.016,.018),.93);seat=mat('Seat vinyl',(.025,.027,.028),.74);yellow=mat('Powder coated yellow',(.92,.56,.035),.5,.2);steel=mat('Brushed metal',(.28,.31,.34),.27,.85);lens=mat('Windscreen',(.58,.71,.79),.13,0,.24);optic=mat('Headlight optic',(.74,.82,.86),.14,.28);amber=mat('Reflective amber',(.84,.24,.035),.41);pale=mat('Service lettering',(.78,.82,.85),.7)
C=None

def coll(n):
 global C;C=bpy.data.collections.new(n);bpy.context.scene.collection.children.link(C);return C

def reg(n,o,m):
 o.name=n
 for c in list(o.users_collection):c.objects.unlink(o)
 C.objects.link(o)
 if m:o.data.materials.append(m)
 return o

def box(n,p,d,m,bevel=.018):
 bpy.ops.mesh.primitive_cube_add(size=1,location=B(p));o=bpy.context.object;o.dimensions=(d[0],d[2],d[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 if bevel:mod=o.modifiers.new('Rounded edges','BEVEL');mod.width=bevel;mod.segments=3; o.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
 return reg(n,o,m)
def mesh(n,v,faces,mats,inds=None):
 d=bpy.data.meshes.new(n);d.from_pydata([B(p) for p in v],[],faces);d.update();o=bpy.data.objects.new(n,d);C.objects.link(o)
 for m in mats:d.materials.append(m)
 if inds:
  for p,i in zip(d.polygons,inds):p.material_index=i
 return o

def tube(n,points,r,m):
 d=bpy.data.curves.new(n,'CURVE');d.dimensions='3D';d.resolution_u=12;d.bevel_depth=r;d.bevel_resolution=3;s=d.splines.new('POLY');s.points.add(len(points)-1)
 for a,b in zip(s.points,points):a.co=(*B(b),1)
 o=bpy.data.objects.new(n,d);C.objects.link(o);o.data.materials.append(m);return o

def cylinder(n,p,r,depth,m,axis='x'):
 bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=r,depth=depth,location=B(p));o=bpy.context.object
 if axis=='x':o.rotation_euler[1]=math.pi/2
 elif axis=='z':o.rotation_euler[0]=math.pi/2
 for f in o.data.polygons:f.use_smooth=True
 return reg(n,o,m)

def export(c,n,merged=False,offset=(0,0,0)):
 bpy.ops.object.select_all(action='DESELECT')
 if merged:
  dg=bpy.context.evaluated_depsgraph_get();tmp=[]
  for o in c.objects:
   m=bpy.data.meshes.new_from_object(o.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg);q=bpy.data.objects.new('_tmp',m);bpy.context.scene.collection.objects.link(q);q.matrix_world=o.matrix_world.copy();q.select_set(True);tmp.append(q)
  bpy.context.view_layer.objects.active=tmp[0];bpy.ops.object.join();o=bpy.context.object;o.name=n
 else:
  for o in c.objects:o.select_set(True)
  bpy.context.view_layer.objects.active=next(iter(c.objects))
 bpy.ops.export_scene.gltf(filepath=str(A/(n+'.glb')),export_format='GLB',use_selection=True,export_apply=True,export_normals=True,export_materials='EXPORT')
 if merged:bpy.data.objects.remove(bpy.context.object,do_unlink=True)
 for o in c.objects:o.location+=Vector(B(offset))

# Three irregular conifer meshes; independently modelled boughlets and snowy needles.
for variant in range(3):
 c=coll('ENV_spruce_'+str(variant));rng=random.Random(900+variant);height=7.6+variant*.4;v=[];f=[];ids=[]
 def poly(points,idx):
  at=len(v);v.extend(points);f.append(tuple(range(at,len(v))));ids.append(idx)
 def leaflet(a,b,width,idx):
  dx=b[0]-a[0];dz=b[2]-a[2];ln=max(.001,math.hypot(dx,dz));px=-dz/ln;pz=dx/ln
  # jagged planar needles, plus crossed vertical profile, natural pointed ends.
  for j in range(5):
   t=(j+.26)/5.5;s=(1-t)*width;center=tuple(a[k]+(b[k]-a[k])*t for k in range(3));tip=tuple(a[k]+(b[k]-a[k])*(t+.25) for k in range(3));
   poly([center,(center[0]+px*s,center[1]-.03,center[2]+pz*s),tip,(center[0]-px*s,center[1]-.03,center[2]-pz*s)],idx)
   poly([center,(center[0],center[1]+s*.70,center[2]),tip,(center[0],center[1]-s*.3,center[2])],idx)
  if rng.random()<.78:
   t=.26;z=tuple(a[k]+(b[k]-a[k])*t for k in range(3));q=tuple(a[k]+(b[k]-a[k])*.83 for k in range(3));w=width*.69
   poly([(z[0],z[1]+.06,z[2]),(z[0]+px*w,z[1]+.01,z[2]+pz*w),(q[0],q[1]+.035,q[2]),(z[0]-px*w,z[1]+.01,z[2]-pz*w)],4)
 # tapering trunk, bark cylinder
 tube('Trunk',[(0,0,0),(.025,height*.45,-.04),(0,height,.04)],.092,bark)
 for layer in range(16):
  y=.9+layer*(height-1.10)/16;rad=1.65*(1-layer/17)**.78;branches=7+(layer%3)
  for j in range(branches):
   ang=j*math.tau/branches+layer*.73+rng.uniform(-.24,.24);dx,dz=math.cos(ang),math.sin(ang);length=rad*rng.uniform(.72,1.22);a=(0,y,0);b=(dx*length,y-rng.uniform(.13,.35),dz*length)
   # bark twig silhouette is represented within the needle mesh.
   idx=rng.randint(0,3)
   for k in range(4):
    t=.22+k*.18;center=tuple(a[i]+(b[i]-a[i])*t for i in range(3));l=(1-t)*length*.46
    for side in [-1,1]:
     end=(center[0]+dx*l*.52-dz*l*side,center[1]-rng.uniform(.02,.13),center[2]+dz*l*.52+dx*l*side);leaflet(center,end,.13*(1-layer/22)+.04,idx)
   leaflet(a,b,.13,idx)
 mesh('Needles and snow caps',v,f,needles+[snow],ids);export(c,'spruce_detail_'+str(variant),True,(variant*6,0,0))
# Distant continuous snow valley. Near mesh coordinates frozen in previous stage.
c=coll('ENV_distant_valley');N=61;step=6;v=[];f=[];ids=[]
def localheight(x,z):return -.68+min(1,math.hypot(x,z)/15)*(.45*math.sin(x*.15)*math.cos(z*.13)+.2*math.sin(z*.25))
def hills(x,z):
 # large sloping ridges and snow line; fade exactly at near map border
 d=max(abs(x),abs(z));blend=max(0,min(1,(d-60)/65));
 h=8*math.sin(x*.021+1)*math.cos(z*.019)+14*math.exp(-((x-86)**2+(z-100)**2)/4300)+25*math.exp(-((x+120)**2+(z-135)**2)/3600)+14*math.exp(-((x-130)**2+(z+100)**2)/3000)
 return localheight(x,z)+blend*(h+9+2*math.sin(x*.08)*math.cos(z*.071))
for j in range(N):
 for i in range(N):
  x=(i-N//2)*step;z=(j-N//2)*step;v.append((x,hills(x,z),z))
for j in range(N-1):
 for i in range(N-1):
  x=(i-N//2)*step;z=(j-N//2)*step
  if x>=-60 and x<60 and z>=-60 and z<60:continue
  a=j*N+i;f.append((a,a+N,a+N+1,a+1));ids.append(2 if hills(x,z)>25 and math.sin(x*.22)*math.cos(z*.13)>.55 else (1 if math.sin(x*.04+z*.035)>.85 else 0))
o=mesh('Snow valley mountain shapes',v,f,[snow,snow_shadow,rock],ids)
for q in o.data.polygons:q.use_smooth=True
export(c,'terrain_distant',True,(0,0,0))
# NR-700: local +Z forward. Hero drives later; each moving part is independent.
c=coll('VEH_NR700_static_art')
# central hull sculpted as cross-section loft
sections=[(-1.48,.24,.44,.49),(-1.15,.42,.52,.62),(-.32,.48,.52,.75),(.28,.49,.59,.95),(.80,.46,.64,.99),(1.30,.33,.52,.69),(1.48,.19,.44,.53)]
v=[];f=[]
for z,w,lo,hi in sections:v.extend([(-w*.74,lo,z),(-w,lo+.09,z),(-w*.86,hi-.07,z),(-w*.52,hi,z),(w*.52,hi,z),(w*.86,hi-.07,z),(w,lo+.09,z),(w*.74,lo,z)])
for j in range(len(sections)-1):
 for i in range(8):f.append((j*8+i,j*8+(i+1)%8,(j+1)*8+(i+1)%8,(j+1)*8+i))
f.extend([tuple(reversed(range(8))),tuple(range((len(sections)-1)*8,len(sections)*8))]);o=mesh('Sculpted body hull',v,f,[body]);mod=o.modifiers.new('Injection moulded edge','BEVEL');mod.width=.027;mod.segments=3;o.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
box('Seat', (0,.79,-.56),(.52,.19,1.13),seat,.075);box('Passenger rest',(0,.86,-1.03),(.44,.16,.28),seat,.06);box('Cargo deck',(0,.57,-1.30),(.63,.095,.48),panel,.03)
for x in [-.42,.42]:
 box('Running board',(x,.46,-.20),(.27,.045,1.48),steel,.026)
 for z in [-.84,-.61,-.38,-.15,.08,.31]:box('Perforation dark recess',(x,.485,z),(.15,.009,.12),rubber,.008)
 # black ski loft; raised nose and rear tail
 sv=[];sf=[];cross=[(-.57,.14,.08),(-.38,.16,.035),(.10,.18,.035),(.53,.17,.085),(.77,.09,.19),(.84,.04,.24)]
 for z,w,y in cross:sv.extend([(x-w/2,y,z+.80),(x+w/2,y,z+.80),(x+w/2,y+.037,z+.80),(x-w/2,y+.037,z+.80)])
 for j in range(len(cross)-1):
  for i in range(4):sf.append((j*4+i,j*4+(i+1)%4,(j+1)*4+(i+1)%4,(j+1)*4+i))
 sf.extend([tuple(reversed(range(4))),tuple(range((len(cross)-1)*4,len(cross)*4))]);mesh('Ski '+str(x),sv,sf,[rubber]);tube('Yellow ski loop',[(x,.13,1.17),(x,.37,1.39),(x,.36,1.53),(x,.24,1.58)],.022,yellow)
 tube('A-arm upper',[(x*.48,.66,.42),(x,.24,.73)],.04,steel);tube('A-arm lower',[(x*.48,.47,.40),(x,.20,.73)],.036,black if False else body);tube('Damper',[(x*.59,.79,.38),(x,.24,.73)],.042,steel)
 # Actual spring helix along damper approx
 pts=[]
 for i in range(110):
  t=i/109;cx=x*.59+(x-x*.59)*t;cy=.79-(.79-.24)*t;cz=.38+(.73-.38)*t;ang=t*9*math.tau;pts.append((cx+.055*math.cos(ang),cy,cz+.055*math.sin(ang)))
 tube('Coil spring',pts,.009,yellow)
# rear track belt and rollers
for x in [-.22,.22]:
 for z in [-1.12,-.78,-.44,-.09]:cylinder('Idler roller',(x,.20,z),.16,.065,body)
 for z in [-1.12,-.78,-.44,-.09]:cylinder('Hub',(x,.20,z),.060,.073,steel)
# continuous belt extruded stadium profile (XZ orientation via positions)
track=[]
for k in range(17):
 a=math.pi/2+k*math.pi/16;track.append((-.12+.18*math.cos(a),.21+.18*math.sin(a)))
# better explicit bottom/front/rear oval around rear 1.18m
track=[]
for k in range(15):
 a=math.pi/2-k*math.pi/14;track.append((-.10+.18*math.cos(a),.22+.18*math.sin(a)))
for k in range(15):
 a=-math.pi/2-k*math.pi/14;track.append((-1.15+.18*math.cos(a),.22+.18*math.sin(a)))
v=[];f=[]
for z,y in track:v.extend([(-.27,y,z),(.27,y,z)])
for i in range(len(track)):j=(i+1)%len(track);f.append((2*i,2*i+1,2*j+1,2*j))
mesh('Continuous track belt',v,f,[rubber]);
for i in range(26):
 z=-1.24+i*.047;box('Lower tread',(0,.044,z),(.55,.027,.027),rubber,.004);box('Upper tread',(0,.408,z),(.54,.022,.027),rubber,.004)
# Cockpit, front optics, handlebar, windshield
box('Dashboard angled',(0,.98,.46),(.44,.11,.26),panel,.045);box('Speed display',(0,1.045,.43),(.23,.015,.12),optic,.015)
tube('Handlebar',[(-.39,1.06,.24),(-.24,1.12,.28),(-.12,1.03,.39),(.12,1.03,.39),(.24,1.12,.28),(.39,1.06,.24)],.029,steel)
for x in [-.37,.37]:tube('Rubber grip',[(x-.105,1.06,.24),(x+.105,1.06,.24)],.034,rubber)
mesh('Windscreen', [(-.32,1.01,.57),(.32,1.01,.57),(.27,1.40,.36),(.19,1.48,.32),(-.19,1.48,.32),(-.27,1.40,.36)],[(0,1,2,3,4,5)],[lens]);tube('Weather seal',[(-.32,1.01,.57),(.32,1.01,.57)],.014,body)
for x in [-.20,.20]:box('Headlight',(x,.72,1.31),(.26,.17,.066),optic,.04);box('Signal marker',(x,.53,1.35),(.11,.044,.026),amber,.009)
tube('Front bumper',[(-.39,.44,1.25),(-.37,.43,1.52),(0,.43,1.60),(.37,.43,1.52),(.39,.44,1.25)],.029,body)
for x in [-.29,.29]:tube('Cargo rail',[(x,.59,-1.49),(x,.72,-1.49),(x,.72,-1.06)],.022,body)
export(c,'nr700_stationary',True,(10,0,7));bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source'/'OutpostSeven_Exterior_Study.blend'));print('EXTERIOR_ART_OK')
