"""Rebuild sector geometry at the original 4 m spacing. Same route, same cabin
perimeter, same lake. Authored elliptical landforms in untraversed margins.
Only a single glTF primitive/material per sector (common runtime snow shader).
Data source for both Blender and Godot: game/data/stage18_landforms.json.
"""
import bpy
import json
from pathlib import Path
import math
import numpy as np
P=Path(__file__).resolve().parents[1]
A=P/'game/assets'
D=P/'game/data'
route=np.array(json.loads((D/'valley_route.json').read_text())['points'])[:,[0,2]]
features=json.loads((D/'stage18_landforms.json').read_text())['features']
def smooth(lo,hi,t):
    f=np.clip((t-lo)/(hi-lo),0.,1.);return f*f*(3.-2.*f)
def height(x,z):
    # Identical height contract to ValleySurface in game/world/surface_service.gd.
    dist2=np.full_like(x,1e12)
    for a,b in zip(route[:-1],route[1:]):
        d=b-a;t=np.clip(((x-a[0])*d[0]+(z-a[1])*d[1])/np.dot(d,d),0.,1.)
        dist2=np.minimum(dist2,(x-a[0]-t*d[0])**2+(z-a[1]-t*d[1])**2)
    d=np.sqrt(dist2)
    near=-.68+np.minimum(1,np.hypot(x,z)/15)*(.45*np.sin(x*.15)*np.cos(z*.13)+.2*np.sin(z*.25))
    baseline=np.interp(z,[-100,60,180,365,575,790,825,850,1050],[-.68,-.68,-8,-19,-30,-35,-36.1,-37,-37])
    rim=np.clip((np.maximum(np.abs(x),np.abs(z))-60)/18,0,1)
    off=np.clip((d-5)/35,0,1)
    shape=4.5*np.sin(x*.027+z*.008)*np.cos(z*.013)+13*np.exp(-((x-185)**2+(z-100)**2)/8600)+25*np.exp(-((x+180)**2+(z-420)**2)/8200)+20*np.exp(-((x-210)**2+(z-650)**2)/10000)
    lake=np.clip((850-z)/25,0,1)
    sculpt=np.zeros_like(x)
    for fx,fz,sx,sz,deg,amp in features:
        a=math.radians(deg);c=math.cos(a);s=math.sin(a);dx=x-fx;dz=z-fz
        u=(dx*c+dz*s)/sx;v=(-dx*s+dz*c)/sz
        sculpt+=amp*np.exp(-(u*u+v*v))
    sculpt*=smooth(7,22,d)*smooth(80,115,z)*(1.-smooth(770,820,z))
    return near*(1-rim)+(baseline+off*shape*lake+sculpt)*rim
xs=np.arange(-320,321,4.);zs=np.arange(-120,961,4.)
xx,zz=np.meshgrid(xs,zs)
yy=height(xx,zz)
dx=height(xx+.5,zz)-height(xx-.5,zz)
dz=height(xx,zz+.5)-height(xx,zz-.5)
norm=np.stack([-dx,dz,np.ones_like(dx)],axis=-1)
norm/=np.linalg.norm(norm,axis=-1,keepdims=True)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
mat=bpy.data.materials.new('Snow inspection preview');mat.use_nodes=True;m=mat.node_tree
bs=m.nodes.get('Principled BSDF');t=m.nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(P/'art_source/textures/snow_albedo.png'),check_existing=True);t.image.pack();m.links.new(t.outputs['Color'],bs.inputs['Base Color']);bs.inputs['Roughness'].default_value=.9
C=bpy.data.collections.new('Stage18 sculpted valley sectors');bpy.context.scene.collection.children.link(C)
count=0;faces_total=0
for z0 in range(-120,960,80):
    for x0 in range(-320,320,80):
        verts=[];faces=[];normals=[];lookup={}
        def add(x,z):
            if (x,z) not in lookup:
                i=(x+320)//4;j=(z+120)//4
                lookup[(x,z)]=len(verts);verts.append((x,-z,float(yy[j,i])));normals.append(tuple(norm[j,i]))
            return lookup[(x,z)]
        for z in range(z0,min(z0+80,960),4):
            for x in range(x0,min(x0+80,320),4):
                if -60<=x<60 and -60<=z<60:continue
                faces.append((add(x,z),add(x,z+4),add(x+4,z+4),add(x+4,z)))
        if not faces:continue
        name=f'Sector_{x0}_{z0}'
        mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
        obj=bpy.data.objects.new(name,mesh);C.objects.link(obj)
        mesh.materials.append(mat)
        for f in mesh.polygons:f.use_smooth=True
        uv=mesh.uv_layers.new(name='WorldTile')
        for l in mesh.loops:
            x,y,z=verts[l.vertex_index];uv.data[l.index].uv=(x/3.,-y/3.)
        mesh.normals_split_custom_set_from_vertices(normals)
        obj.select_set(True);count+=1;faces_total+=len(faces)
bpy.context.view_layer.objects.active=next(iter(C.objects))
bpy.ops.export_scene.gltf(filepath=str(A/'valley_ground_stage18.glb'),export_format='GLB',use_selection=True,export_normals=True,export_materials='NONE')
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_Valley_Stage18.blend'))
print("STAGE18_VALLEY",count,"sectors",faces_total,"quads","min/max",yy.min(),yy.max())
