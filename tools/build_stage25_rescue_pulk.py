"""Original fictional rescue pulk. Blender 4.3+, no downloaded data or textures.
Run: blender -b --python tools/build_stage25_rescue_pulk.py
Units in metres, Godot axes in the construction functions (-Z toward the tractor).
The editable source keeps separate panels/hardware; only the GLB is joined.
"""
from pathlib import Path
import math, bpy
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'game/assets/rescue_pulk25.glb'
SRC=ROOT/'art_source/OutpostSeven_RescuePulk_Stage25.blend'
OUT.parent.mkdir(parents=True,exist_ok=True);SRC.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
def v(p): return Vector((p[0],-p[2],p[1]))
def material(name,rgb,metal,rough):
 m=bpy.data.materials.new(name);m.diffuse_color=(*rgb,1);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*rgb,1)
 p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=rough;return m
shell=material('01 | high visibility rescue shell',(0.78,.125,.027),.02,.37)
rim=material('02 | edge extrusion and UHMW runners',(.029,.049,.058),.07,.42)
alloy=material('03 | satin aluminium hardware',(.39,.46,.49),.72,.34)
bed=material('04 | dark teal closed-cell mattress',(.055,.105,.113),.0,.73)
tape=material('05 | reflective ice-white film',(.82,.88,.86),.18,.27)
web=material('06 | woven charcoal webbing',(.047,.054,.050),.0,.88)
objects=[]
def keep(o,name,m):
 o.name=name;o.data.materials.append(m);objects.append(o);return o
def mesh(name,verts,faces,m):
 d=bpy.data.meshes.new(name);d.from_pydata([v(p) for p in verts],[],faces);d.update()
 o=bpy.data.objects.new(name,d);bpy.context.collection.objects.link(o);return keep(o,name,m)
def bevel(o,r,segments=2):
 md=o.modifiers.new('Mould / machined radius','BEVEL');md.width=r;md.segments=segments
 md=o.modifiers.new('Face weighted normals','WEIGHTED_NORMAL');md.keep_sharp=True
 return o
def box(name,p,sz,m,r=0):
 bpy.ops.mesh.primitive_cube_add(size=1,location=v(p));o=bpy.context.object;o.dimensions=(sz[0],sz[2],sz[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);keep(o,name,m)
 if r:bevel(o,r,3)
 return o
def tube(name,points,r,m,sides=8):
 # Form a round extrusion along the line; joints share loops, no overlapping pipe segments.
 verts=[];faces=[]
 pts=[v(p) for p in points]
 for i,p in enumerate(pts):
  f=(pts[min(len(pts)-1,i+1)]-pts[max(i-1,0)]).normalized()
  ref=Vector((1,0,0)) if abs(f.x)<.85 else Vector((0,0,1))
  ax=f.cross(ref).normalized();ay=f.cross(ax).normalized()
  for k in range(sides):
   a=math.tau*k/sides;loc=p+r*(ax*math.cos(a)+ay*math.sin(a))
   verts.append((loc.x,loc.z,-loc.y))
  if i:
   for k in range(sides):faces.append(((i-1)*sides+k,(i-1)*sides+(k+1)%sides,i*sides+(k+1)%sides,i*sides+k))
 faces.extend([tuple(reversed(range(sides))),tuple((len(pts)-1)*sides+k for k in range(sides))])
 o=mesh(name,verts,faces,m)
 for p in o.data.polygons[:-2]:p.use_smooth=True
 return o
# Hemmed monocoque: S-shaped lipped bow, nearly flat loading sill, radiused lower chine.
# Stations describe z, width, floor height, rim height; closed material thickness, inner and outer walls.
stations=[(2.07,.105,.324,.398),(2.12,.205,.251,.409),(2.20,.303,.161,.405),(2.34,.378,.090,.397),(2.60,.412,.060,.386),(2.86,.423,.052,.377),(3.36,.428,.050,.368),(4.00,.425,.052,.362),(4.33,.409,.067,.335),(4.50,.386,.092,.290),(4.62,.341,.134,.261)]
vs=[];faces=[]
for z,w,b,t in stations:
 ring=[(-w,t),(-w+.012,b+(t-b)*.58),(-w+.060,b+.032),(-w+.105,b),(w-.105,b),(w-.060,b+.032),(w-.012,b+(t-b)*.58),(w,t),(w-.018,t+.001),(w-.031,b+(t-b)*.58),(w-.074,b+.049),(w-.112,b+.022),(-w+.112,b+.022),(-w+.074,b+.049),(-w+.031,b+(t-b)*.58),(-w+.018,t+.001)]
 vs.extend((x,y,z) for x,y in ring)
N=len(ring)
for j in range(len(stations)-1):
 for k in range(N): faces.append((j*N+k,(j+1)*N+k,(j+1)*N+(k+1)%N,j*N+(k+1)%N))
faces.extend([tuple(reversed(range(N))),tuple((len(stations)-1)*N+k for k in range(N))])
m=mesh('Double wall formed rescue shell',vs,faces,shell)
for p in m.data.polygons:p.use_smooth=True
# End panels seal tub; only accent lip protrudes above bow. Radii continue the sidewall.
for z,w,b,t in [stations[0],stations[-1]]:
 box('End closure',(0,(b+t)/2,z),(2*w-.029,t-b,.024),shell,.010)
for s in [-1,1]:
 tube('Continuous edge protector',[(s*(w-.009),t+.004,z) for z,w,b,t in stations],.014,rim)
 tube('Front tow yoke',[(s*.055,.43,1.48),(s*.058,.417,1.54),(s*.132,.345,1.91),(s*.29,.276,2.25),(s*.31,.273,2.29)],.020,alloy,10)
 tube('Lower runner',[(s*.225,.135,2.25),(s*.23,.061,2.46),(s*.235,.022,2.70),(s*.238,.022,4.27),(s*.227,.061,4.49)],.020,rim,10)
 # External grab handles mount above wall, independent from tow arms.
 for z in [2.78,3.98]:
  tube('Lifting handle',[(s*.409,.362,z-.155),(s*.449,.408,z-.119),(s*.456,.415,z-.086),(s*.456,.415,z+.086),(s*.449,.408,z+.119),(s*.412,.36,z+.155)],.014,alloy)
 for z in [2.87,3.20,3.84,4.12]:
  # Decal faces integrated as slim strips standing off sloped outer side by a few mm.
  w=next(w for zz,w,b,t in stations if zz>=z)
  xx=.429 if z<4 else .423
  verts=[(s*xx,.255,z-.095),(s*(xx+.004),.296,z-.075),(s*(xx+.004),.296,z+.095),(s*xx,.255,z+.075)]
  mesh('Reflective segmented strip',verts,[(0,1,2,3) if s<0 else (3,2,1,0)],tape)
# Front tow coupler, horizontal hinge bar and clevis.
tube('Closed coupling',[(0,.43,1.43),(-.052,.43,1.445),(-.065,.43,1.487),(-.038,.43,1.523),(0,.43,1.531),(.038,.43,1.523),(.065,.43,1.487),(.052,.43,1.445),(0,.43,1.43)],.013,alloy,10)
tube('Cross brace',[(-.21,.295,2.10),(.21,.295,2.10)],.014,alloy)
for s in [-1,1]:
 box('Hinge cleat',(s*.30,.27,2.27),(.089,.075,.137),rim,.01)
 tube('Pin axle',[(s*.249,.283,2.257),(s*.353,.283,2.257)],.017,alloy)
# Three contoured mattress pads supported on tray, edges separate materials.
box('Stretcher platform',(0,.238,3.466),(.680,.103,2.035),rim,.044)
def pad(name,z,length,width,y):
 # rounded outline + inset top gives sewn padded seam, rather than stacked cuboids
 corner=.071;ring=[]
 for cx,cz,start in [(width/2-corner,length/2-corner,0),(-width/2+corner,length/2-corner,90),(-width/2+corner,-length/2+corner,180),(width/2-corner,-length/2+corner,270)]:
  for t in range(5):
   a=math.radians(start+t*22.5);ring.append((cx+corner*math.cos(a),cz+corner*math.sin(a)))
 pts=[];fs=[];n=len(ring)
 for sc,h in [(0.96,.270),(1.,y-.023),(.94,y)]:
  pts += [(x*sc,h,z+zz*sc) for x,zz in ring]
 for j in range(2):
  for k in range(n):fs.append((j*n+k,(j+1)*n+k,(j+1)*n+(k+1)%n,j*n+(k+1)%n))
 fs.extend([tuple(range(n)),tuple(reversed([2*n+k for k in range(n)]))])
 o=mesh(name,pts,fs,bed)
 for p in o.data.polygons[:-2]:p.use_smooth=True
pad('Raised head bolster',2.62,.32,.570,.365)
pad('Torso and arms support',3.159,.731,.637,.334)
pad('Pelvis and lower pads',3.993,.903,.604,.333)
# Rails and spreaders suspended under stretcher.
for s in [-1,1]:
 tube('Stretcher rail',[(s*.309,.216,2.42),(s*.338,.197,2.49),(s*.338,.188,4.40),(s*.302,.213,4.48)],.018,alloy)
 for z in [2.60,3.22,4.18]:
  tube('Rail pedestal',[(s*.267,.074,z),(s*.312,.202,z+.034)],.014,alloy)
 # Three stowed straps fixed to sides; never draw bound straps across an empty bed/patient.
 for z in [2.98,3.44,4.09]:
  box('Stowed webbing',(s*.347,.331,z),(.065,.039,.096),web,.012)
  box('Quick-release tongue',(s*.357,.351,z+.009),(.036,.015,.025),alloy,.004)
# Maintenance plate/rear conspicuity panel, with embedded markings flush to aft sill.
box('Retroreflective stern plate',(0,.211,4.636),(.31,.045,.009),tape,.003)
for x in [-.11,0,.11]:box('Aft safety stripes',(x,.214,4.642),(.040,.034,.007),shell,.002)
# Save actual independent editable CAD-like assembly. Objects have descriptive names.
bpy.context.scene.unit_settings.system='METRIC';bpy.context.scene.unit_settings.scale_length=1
bpy.ops.wm.save_as_mainfile(filepath=str(SRC),compress=True)
# Keep single shared mesh and six material surfaces at runtime, bake non-destructively.
bpy.ops.object.select_all(action='DESELECT')
for o in objects:
 bpy.context.view_layer.objects.active=o;o.select_set(True)
 bpy.ops.object.convert(target='MESH');o.select_set(False)
for o in objects:o.select_set(True)
bpy.context.view_layer.objects.active=objects[0];bpy.ops.object.join();o=bpy.context.object;o.name='RK25 modular rescue pulk'
# Ensure physically sound vertex normals after sections constructed in Game coordinates.
import bmesh
bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(o.data);bm.free()
bpy.ops.export_scene.gltf(filepath=str(OUT),export_format='GLB',use_selection=True,export_yup=True,export_normals=True,export_materials='EXPORT',export_tangents=False,export_texcoords=False,export_animations=False)
print('PULK25',len(objects),'parts;',OUT.stat().st_size,'bytes',SRC.stat().st_size,'editable')
