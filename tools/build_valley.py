import bpy, math, json,random
from mathutils import Vector
from pathlib import Path
import numpy as np
P=Path(__file__).resolve().parents[1];A=P/'game/assets';D=P/'game/data';D.mkdir(exist_ok=True)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
for m in list(bpy.data.materials):bpy.data.materials.remove(m)
# Coordinates are Godot local to the cabin. Add 37 to y for document/world elevation.
control=np.array([[10,7],[36,57],[145,180],[-95,365],[160,575],[22,790],[-6,825]],dtype=np.float64)
zs=np.array([-100,60,180,365,575,790,825,850,1050],dtype=np.float64);hs=np.array([-.68,-.68,-8,-19,-30,-35,-36.1,-37,-37],dtype=np.float64)
route=[]
for i in range(len(control)-1):
 p0=control[max(i-1,0)];p1=control[i];p2=control[i+1];p3=control[min(i+2,len(control)-1)]
 for t in np.linspace(0,1,25,endpoint=False):route.append(((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t*t*t)*.5)
route.append(control[-1]);route=np.array(route);a=route[:-1];b=route[1:];ab=b-a;den=np.sum(ab*ab,axis=1)
def nearest(x,z):
 q=np.array([x,z]);t=np.clip(np.sum((q-a)*ab,axis=1)/np.maximum(den,1e-8),0,1);d=q-(a+t[:,None]*ab);return float(np.sqrt(np.min(np.sum(d*d,axis=1))))
def near_height(x,z):return -.68+min(1,math.hypot(x,z)/15)*(.45*math.sin(x*.15)*math.cos(z*.13)+.2*math.sin(z*.25))
def height(x,z):
 # Flatten directly on the road, preserve exact local patch perimeter at |coord|=60.
 baseline=float(np.interp(z,zs,hs));dist=nearest(x,z);rim=max(0,min(1,(max(abs(x),abs(z))-60)/18));off=max(0,min(1,(dist-5)/35));shape=(4.5*math.sin(x*.027+z*.008)*math.cos(z*.013)+13*math.exp(-((x-185)**2+(z-100)**2)/8600)+25*math.exp(-((x+180)**2+(z-420)**2)/8200)+20*math.exp(-((x-210)**2+(z-650)**2)/10000));lake=max(0,min(1,(850-z)/25));return near_height(x,z)*(1-rim)+(baseline+off*shape*lake)*rim
# Curve points anchored to actual ground.
points=[[round(float(x),4),round(height(float(x),float(z)),4),round(float(z),4)] for x,z in route];length=sum(math.dist(points[i],points[i-1]) for i in range(1,len(points)))
# Round sample to positions, preserve exact points for game tests.
report={'origin_document_height':37,'route_length_m':length,'points':points,'control_points':[[float(x),height(float(x),float(z)),float(z)] for x,z in control],'height_knots_z':zs.tolist(),'height_knots_y':hs.tolist(),'units':'metres','note':'Prototype valley sculpt, local cabin elevation zero, not real terrain data.'};(D/'valley_route.json').write_text(json.dumps(report,indent=2));print('ROUTE_LENGTH',length,flush=True)
def B(p):return (p[0],-p[2],p[1])
def mat(n,c,rough=.9,em=0):
 m=bpy.data.materials.new(n);m.use_nodes=True;m.diffuse_color=(*c,1);b=m.node_tree.nodes.get('Principled BSDF');b.inputs['Base Color'].default_value=(*c,1);b.inputs['Roughness'].default_value=rough
 if em:b.inputs['Emission Color'].default_value=(*c,1);b.inputs['Emission Strength'].default_value=em
 return m
snow=mat('Packed fresh snow',(.78,.84,.91));shade=mat('Windblown snow',(.69,.77,.85));rock=mat('Bare rock',(.24,.27,.31));road=mat('Firm snow route',(.69,.76,.83));ice=mat('Frozen lake',(.56,.72,.83),.47);blue=mat('Trail marker blue',(.026,.13,.42),.6);reflect=mat('Reflective stripe',(.85,.89,.92),.48,.08);stampmat=mat('Compressed track snow',(.56,.66,.76),.9)
def texture_pbr(material,name):
 nodes=material.node_tree.nodes;links=material.node_tree.links;bs=nodes.get('Principled BSDF');t=nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(P/'art_source/textures'/f'{name}_albedo.png'),check_existing=True);links.new(t.outputs['Color'],bs.inputs['Base Color'])
 nt=nodes.new('ShaderNodeTexImage');nt.image=bpy.data.images.load(str(P/'art_source/textures'/f'{name}_normal.png'),check_existing=True);nt.image.colorspace_settings.name='Non-Color';normal=nodes.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=.28;links.new(nt.outputs['Color'],normal.inputs['Color']);links.new(normal.outputs['Normal'],bs.inputs['Normal'])
texture_pbr(snow,'snow');texture_pbr(shade,'snow');texture_pbr(road,'packed')
C=bpy.data.collections.new('VALLEY_SECTORS');bpy.context.scene.collection.children.link(C)
def mesh(n,v,f,mats,inds=None):
 d=bpy.data.meshes.new(n);d.from_pydata([B(p) for p in v],[],f);d.update();o=bpy.data.objects.new(n,d);C.objects.link(o)
 for m in mats:d.materials.append(m)
 if inds:
  for p,i in zip(d.polygons,inds):p.material_index=i
 uv=d.uv_layers.new(name="WorldTile")
 for loop in d.loops:
  x,y,z=v[loop.vertex_index];uv.data[loop.index].uv=(x/3.,z/3.)
 return o
# Sector grid 80x80m, step 4, excludes 120m square immediate cabin ground exactly.
step=4;positions={}
for z in range(-120,961,step):
 for x in range(-320,321,step):positions[(x,z)]=height(x,z)
sectors=[]
for z0 in range(-120,960,80):
 for x0 in range(-320,320,80):
  faces=[];verts=[];idx=[];lookup={}
  for z in range(z0,min(z0+80,960),step):
   for x in range(x0,min(x0+80,320),step):
    if -60<=x<60 and -60<=z<60:continue
    corners=[(x,z),(x,z+step),(x+step,z+step),(x+step,z)];face=[]
    for key in corners:
     if key not in lookup:lookup[key]=len(verts);verts.append((key[0],positions[key],key[1]))
     face.append(lookup[key])
    faces.append(face);y=positions[(x,z)];idx.append(2 if y>11 and math.sin(x*.19+z*.15)>.55 else (1 if math.cos(x*.04+z*.035)>.85 else 0))
  if not faces:continue
  o=mesh(f'Sector_{x0}_{z0}',verts,faces,[snow,shade,rock],idx)
  for poly in o.data.polygons:poly.use_smooth=True
  normals=[]
  for x,y,z in verts:
   dx=(height(x+.5,z)-height(x-.5,z));dz=(height(x,z+.5)-height(x,z-.5));n=np.array([-dx,1,-dz]);n/=np.linalg.norm(n);normals.append(B(n))
  try:o.data.normals_split_custom_set_from_vertices(normals)
  except Exception:pass
  sectors.append(o)
bpy.ops.object.select_all(action='DESELECT')
for o in sectors:o.select_set(True)
bpy.context.view_layer.objects.active=sectors[0];bpy.ops.export_scene.gltf(filepath=str(A/'valley_ground.glb'),export_format='GLB',use_selection=True,export_apply=True,export_normals=True);print('SECTORS',len(sectors),flush=True)
# Thin longitudinal road ribbon conforms to the same height field, actual geometry.
C=bpy.data.collections.new('VALLEY_ROAD');bpy.context.scene.collection.children.link(C);v=[];f=[]
for i,(x,z) in enumerate(route):
 tangent=route[min(i+1,len(route)-1)]-route[max(i-1,0)];norm=np.linalg.norm(tangent);px=-tangent[1]/norm;pz=tangent[0]/norm
 for side in [-1,1]:
  xx=float(x+px*2.7*side);zz=float(z+pz*2.7*side);v.append((xx,height(xx,zz)+.04,zz))
for i in range(len(route)-1):f.append((i*2,i*2+1,i*2+3,i*2+2))
o=mesh('Snowmobile route ribbon',v,f,[road]);o.select_set(True);bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o;bpy.ops.export_scene.gltf(filepath=str(A/'valley_road.glb'),export_format='GLB',use_selection=True,export_apply=True)
# Near patch matches stage01 exactly, with the same original snow PBR material.
C=bpy.data.collections.new('NEAR_SNOW');bpy.context.scene.collection.children.link(C);v=[];f=[];N=41
for j in range(N):
 for i in range(N):
  x=(i-N//2)*3;z=(j-N//2)*3;v.append((x,near_height(x,z),z))
for j in range(N-1):
 for i in range(N-1):a0=j*N+i;f.append((a0,a0+N,a0+N+1,a0+1))
o=mesh('Near terrain snow PBR',v,f,[snow]);
for q in o.data.polygons:q.use_smooth=True
bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o;bpy.ops.export_scene.gltf(filepath=str(A/'terrain_near.glb'),export_format='GLB',use_selection=True,export_apply=True,export_normals=True)
# Separate visible lake, not an actual rescue yet.
C=bpy.data.collections.new('LAKE_SURFACE');bpy.context.scene.collection.children.link(C);o=mesh('Distant lake ice',[(-145,-36.89,842),(145,-36.89,842),(145,-36.89,1040),(-145,-36.89,1040)],[(0,3,2,1)],[ice]);bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o;bpy.ops.export_scene.gltf(filepath=str(A/'lake_ice_preview.glb'),export_format='GLB',use_selection=True,export_apply=True)
# Marker and footprint assets; simple physical dimensions, original shapes.
def box(n,p,d,m):
 bpy.ops.mesh.primitive_cube_add(size=1,location=B(p));o=bpy.context.object;o.dimensions=(d[0],d[2],d[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.name=n;mod=o.modifiers.new('Edges','BEVEL');mod.width=.008;mod.segments=2;o.data.materials.append(m)
 for cc in list(o.users_collection):cc.objects.unlink(o)
 C.objects.link(o);return o
def exp(name):
 bpy.ops.object.select_all(action='DESELECT');
 for o in C.objects:o.select_set(True)
 bpy.context.view_layer.objects.active=next(iter(C.objects));bpy.ops.export_scene.gltf(filepath=str(A/(name+'.glb')),export_format='GLB',use_selection=True,export_apply=True)
C=bpy.data.collections.new('MARKER');bpy.context.scene.collection.children.link(C);box('Marker shaft',(0,.64,0),(.085,1.28,.085),blue);box('Reflective belt',(0,1.15,0),(.09,.10,.09),reflect);exp('blue_marker')
for o in C.objects:o.location+=Vector(B((8,0,0)))
C=bpy.data.collections.new('TRACK_STAMP');bpy.context.scene.collection.children.link(C);mesh('Ski compaction',[(-.045,0,-.43),(.045,0,-.43),(.045,0,.43),(-.045,0,.43)],[(0,3,2,1)],[stampmat]);exp('ski_stamp');
C=bpy.data.collections.new('TREAD_STAMP');bpy.context.scene.collection.children.link(C)
for j in range(5):
 z=-.34+j*.17;mesh('Track lug impression',[(-.215,0,z-.035),(.215,0,z-.035),(.215,0,z+.035),(-.215,0,z+.035)],[(0,3,2,1)],[stampmat])
exp('track_stamp')
for im in bpy.data.images:
 if im.source=='FILE':
  try:im.pack()
  except:pass
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source'/'OutpostSeven_Valley_Stage02.blend'));print('VALLEY_ART_OK')
