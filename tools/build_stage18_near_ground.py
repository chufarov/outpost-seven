"""Blender source for the stitched close-ground surface; preserves every 3 m
interior node inside |x/z| <= 57 m. A transition ring joins that grid to the
adjacent original 4 m valley perimeter exactly. No road overlay, no physics
height/route changes. Run with blender --background --python <script>.
"""
import bpy
import math
import json
from pathlib import Path
import numpy as np

P = Path(__file__).resolve().parents[1]
route = np.array(json.loads((P/'game/data/valley_route.json').read_text())['points'])[:,[0,2]]
A = route[:-1]; B = route[1:]; AB = B-A; denominator = np.sum(AB**2,axis=1)
zs = [-100,60,180,365,575,790,825,850,1050]
hs = [-.68,-.68,-8,-19,-30,-35,-36.1,-37,-37]
def clamp(v):return max(0.,min(1.,v))
def near_height(x,z):return -.68+min(1,math.hypot(x,z)/15)*(.45*math.sin(x*.15)*math.cos(z*.13)+.2*math.sin(z*.25))
def h(x,z):
	q=np.array([x,z]);t=np.clip(np.sum((q-A)*AB,axis=1)/np.maximum(denominator,1e-8),0,1)
	dist=float(np.min(np.linalg.norm(q-(A+t[:,None]*AB),axis=1)))
	rim=clamp((max(abs(x),abs(z))-60)/18)
	off=clamp((dist-5)/35)
	shape=4.5*math.sin(x*.027+z*.008)*math.cos(z*.013)+13*math.exp(-((x-185)**2+(z-100)**2)/8600)+25*math.exp(-((x+180)**2+(z-420)**2)/8200)+20*math.exp(-((x-210)**2+(z-650)**2)/10000)
	return near_height(x,z)*(1-rim)+(float(np.interp(z,zs,hs))+off*shape*clamp((850-z)/25))*rim

bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
vertices=[];faces=[];lookup={}
def v(x,z):
	key=(x,z)
	if key not in lookup:
		lookup[key]=len(vertices)
		vertices.append((x,-z,near_height(x,z)))
	return lookup[key]
for z in range(-57,57,3):
	for x in range(-57,57,3):
		faces.append((v(x,z),v(x,z+3),v(x+3,z+3),v(x+3,z)))
# Perimeter clockwise in Godot x/z; each strip triangulated monotonically.
def side_points(radius,step):
	s=list(range(-radius,radius+1,step))
	return [[(-radius,z) for z in s],[(x,radius) for x in s],[(radius,z) for z in reversed(s)],[(x,-radius) for x in reversed(s)]]
for outer,inner in zip(side_points(60,4),side_points(57,3)):
	o=[v(*p) for p in outer]; i=[v(*p) for p in inner];a=b=0
	while a<len(o)-1 or b<len(i)-1:
		if b==len(i)-1 or (a<len(o)-1 and (a+1)/(len(o)-1)<=(b+1)/(len(i)-1)):
			faces.append((o[a],o[a+1],i[b]));a+=1
		else:
			faces.append((o[a],i[b+1],i[b]));b+=1

mesh=bpy.data.meshes.new("Near ground welded perimeter")
mesh.from_pydata(vertices,[],faces);mesh.update()
obj=bpy.data.objects.new("Terrain near - stitched 4m edge",mesh);bpy.context.collection.objects.link(obj)
uv=mesh.uv_layers.new(name="WorldTile")
for l in mesh.loops:
	x, by, _=vertices[l.vertex_index];uv.data[l.index].uv=(x/3.,-by/3.)
for f in mesh.polygons:f.use_smooth=True
normals=[]
for x,by,y in vertices:
	z=-by;dx=h(x+.5,z)-h(x-.5,z);dz=h(x,z+.5)-h(x,z-.5)
	n=np.array([-dx,dz,1.]);n/=np.linalg.norm(n);normals.append(tuple(n))
mesh.normals_split_custom_set_from_vertices(normals)
# Working Blender inspection material; runtime Godot shader uses shared existing maps.
mat=bpy.data.materials.new("Snow surface preview");mat.use_nodes=True
nodes=mat.node_tree.nodes;links=mat.node_tree.links;bs=nodes.get("Principled BSDF")
tex=nodes.new("ShaderNodeTexImage");tex.image=bpy.data.images.load(str(P/"art_source/textures/snow_albedo.png"),check_existing=True);links.new(tex.outputs["Color"],bs.inputs["Base Color"]);tex.image.pack()
norm=nodes.new("ShaderNodeTexImage");norm.image=bpy.data.images.load(str(P/"art_source/textures/snow_normal.png"),check_existing=True);norm.image.colorspace_settings.name="Non-Color";norm.image.pack()
nmap=nodes.new("ShaderNodeNormalMap");nmap.inputs["Strength"].default_value=.36;links.new(norm.outputs["Color"],nmap.inputs["Color"]);links.new(nmap.outputs["Normal"],bs.inputs["Normal"])
bs.inputs["Roughness"].default_value=.89;mesh.materials.append(mat)
bpy.context.view_layer.objects.active=obj;obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(P/"game/assets/terrain_near_stage18.glb"),export_format="GLB",use_selection=True,export_normals=True,export_materials='NONE')
bpy.ops.wm.save_as_mainfile(filepath=str(P/"art_source/OutpostSeven_NearGround_Stage18.blend"))
print("STITCHED",len(vertices),len(faces),"outer perimeter",sum(max(abs(x),abs(z))==60 for x,z in lookup))
