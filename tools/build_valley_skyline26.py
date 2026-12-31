"""Build the original, non-colliding foothills and mountain skyline in metres.
The slopes wrap the valley; radial strips follow three irregular ridge lines.
No DEM, photos, external textures, or third-party assets are used here.
Run: blender -b -t 2 -P tools/build_valley_skyline26.py
"""
from pathlib import Path
import math
import bpy
from mathutils import Vector
from mathutils.noise import noise, fractal

ROOT = Path(__file__).resolve().parents[1]
ASSET = ROOT / "game/assets/alpine_backdrop.glb"
SOURCE = ROOT / "art_source/OutpostSeven_ValleySkyline_26.blend"
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
N0, STRIPS = 192, 32
# Ordered sampling across accessible basin, shore, moraine, high ridge and reverse slope.
depths = [-20, 0, 20, 32, 45, 59, 74, 90, 106, 123, 142, 163, 186, 212, 240,
          270, 300, 330, 363, 398, 435, 474, 515, 558, 603, 650, 699, 750,
          803, 858, 915, 974, 1100]
# Mountain groups (bearing, angular half-width, relief, ridge distance), between low passes.
massifs = [(.15,.26,116,318),(.56,.19,153,366),(.99,.23,128,304),
           (1.32,.13,141,336),(1.54,.18,60,395),(1.82,.18,165,343),
           (2.03,.12,137,311),(2.38,.22,181,390),(2.92,.17,140,321),
           (3.40,.23,180,368),(3.83,.19,118,328),(4.20,.16,192,365),
           (4.62,.20,143,324),(5.04,.23,156,433),(5.48,.21,162,352),(5.93,.23,113,333)]
def fb(x,z,seed):
    return noise(Vector((x,z,seed)),noise_basis='PERLIN_ORIGINAL')
def dist(a,b): return abs((a-b+math.pi)%math.tau-math.pi)
def smooth(a,b,x):
    t=min(1.,max(0.,(x-a)/(b-a))); return t*t*(3-2*t)
verts=[]; faces=[]
angles = []
for k in range(N0):
    base = math.tau*k/N0; angles.append(base)
    if dist(base,math.pi*.5) < 1.02: angles.append(base+math.pi/N0)
N=len(angles)
for a in angles:
    cx,cz=math.cos(a),math.sin(a)
    # A rounded rectangular basin, not the first prototype's ellipse intersecting the lake.
    edge=(abs(cx/333)**6+abs(cz/535)**6)**(-1/6)
    edge+=6*math.sin(5*a+.4)+4*math.sin(9*a+2.2)
    for j,d in enumerate(depths):
        x=cx*(edge+d); z=419+cz*(edge+d)
        # Keep the inner toe below the terrain and lake. All offsets ramp from zero.
        toe=-51+smooth(0,116,d)*19
        relief=smooth(2,95,d)
        front_d=109+25*math.sin(5*a+.6)+18*math.sin(9*a+1.4)+9*math.sin(15*a)
        front=(28+10*math.sin(4*a+2.2)+12*math.sin(8*a+.1))*math.exp(-((d-front_d)/56)**2)
        middle=0
        for bearing,width,height,ridge_d in massifs:
            w=math.exp(-(dist(a,bearing)/width)**2)
            offset=(30*math.sin(a*7+.6)+14*math.sin(a*17-1.6))
            # The summit tapers into an asymmetric front spur.
            radial=(d-ridge_d-offset)/(106 if d<ridge_d+offset else 81)
            base=w*math.exp(-radial*radial)
            middle+=height*base
            # A sharp arête and offset shoulder, eroded across two differently
            # oriented fold systems rather than a row of identical soft humps.
            axial=(a-bearing+math.pi)%math.tau-math.pi
            signed=axial+.00030*(d-ridge_d)
            shoulder=math.exp(-abs(signed)*2.1/width)
            knife=max(0.,1.-abs(d-ridge_d+24*math.sin(a*7))/(92 if d<ridge_d else 63))
            middle+=height*.46*shoulder*knife
            cross=abs(math.sin(axial*54+d*.017+1.6*fb(x*.009,z*.007,8.2)))
            middle+=base*(8*cross-6)*smooth(70.,160.,height)
        # Fold/recess forms depend on world position, not regularly spaced elevation bands.
        rock=fb(x*.009,z*.009,4.2)*12+fb(x*.020,z*.020,7.3)*4
        gullies=abs(fb(x*.005+z*.002,z*.010,5.1))*17
        distal=(88+29*math.sin(a*7+.8)+20*math.sin(a*15))*math.exp(-((d-617-47*math.sin(a*5))/135)**2)
        y=toe+relief*(front+middle+distal+rock-gullies
                            +14*abs(fb(x*.011+z*.007,z*.006,1.3))*smooth(45,150,d))+smooth(150,330,d)*18
        # Keep the original authored west, south and east vistas. Only the
        # defective head of the valley is rebuilt; swell between equal-index strips.
        u=j/STRIPS
        old_x=cx*(340+u*520);old_z=350+cz*(520+u*470)
        n1=fractal(Vector((old_x*.009,old_z*.009,1.23)),1.0,2.1,4)
        n2=fractal(Vector((old_x*.035,old_z*.035,3.8)),1.0,2.0,3)
        ridges=.52+.22*math.sin(5*a+2)+.18*math.sin(11*a+.7)+.09*math.sin(19*a)
        old_y=-43+math.sin(math.pi*u)**1.15*(100+140*ridges+55*n1+22*n2)
        blend=1.-smooth(.61,1.04,dist(a,math.pi*.5))
        x=old_x+(x-old_x)*blend;z=old_z+(z-old_z)*blend;y=old_y+(y-old_y)*blend
        verts.append((x,-z,y))
for i in range(N):
    for j in range(STRIPS):
        p=i*len(depths)+j;q=(i+1)%N*len(depths)+j
        faces.append((p,q,q+1,p+1))
mesh=bpy.data.meshes.new("Three ridge valley bowl"); mesh.from_pydata(verts,[],faces); mesh.update()
obj=bpy.data.objects.new("Valley Skyline",mesh);sc.collection.objects.link(obj)
for poly in mesh.polygons: poly.use_smooth=True
mat=bpy.data.materials.new("Snow over slate • runtime alpine material");mat.diffuse_color=(.54,.61,.66,1)
mesh.materials.append(mat)
obj.select_set(True);bpy.context.view_layer.objects.active=obj
bpy.ops.export_scene.gltf(filepath=str(ASSET),export_format="GLB",use_selection=True,
                          export_normals=True,export_materials="NONE")
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE),compress=True)
print("VALLEY_SKYLINE_26",len(verts),"vertices,",len(faces)*2,"triangles")
