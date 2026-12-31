"""Original distant-only valley art. Rebuild with Blender; no external resources.

The unchanged Stage 26 layout protects the toe and the existing lake/road
clearance. New higher bands provide asymmetric crests, tributary couloirs and a
separate, farther crest on the very same one-surface triangle lattice.
"""
from pathlib import Path
import math
import bpy
from mathutils import Vector
from mathutils.noise import noise, fractal

ROOT = Path(__file__).resolve().parents[1]
ASSET = ROOT / "game/assets/alpine_backdrop.glb"
SOURCE = ROOT / "art_source/OutpostSeven_ValleySkyline_33.blend"
N0, STRIPS = 192, 32
DEPTHS = (-20, 0, 20, 32, 45, 59, 74, 90, 106, 123, 142, 163, 186, 212,
          240, 270, 300, 330, 363, 398, 435, 474, 515, 558, 603, 650, 699,
          750, 803, 858, 915, 974, 1100)
# bearing, width, ridge relief, depth, diagonal bedding dip. Some crests share a
# massif, but the close and farther crests are deliberately not concentric.
MASSIFS = ((.18,.19,146,330, .44),(.37,.10,113,359,-.31),
           (.62,.21,171,380,-.44),(1.02,.19,134,303,.25),
           (1.33,.14,157,355,-.31),(1.57,.13,58,396,.32),
           (1.86,.18,174,344,-.48),(2.02,.11,126,298,.27),
           (2.36,.21,173,366,.36),(2.72,.16,89,311,-.27),
           (3.02,.19,139,342,-.39),(3.44,.22,181,374,.45),
           (3.91,.21,135,312,-.29),(4.18,.17,176,369,.49),
           (4.55,.21,142,330,-.44),(4.88,.18,116,380,.32),
           (5.12,.17,176,358,-.40),(5.44,.18,149,330,.29),
           (5.89,.22,132,364,-.38),(6.10,.14,107,321,.30))
BACK = ((.21, .28, 229, 614),(.81,.28,254,633),(1.43,.16,207,605),
        (1.95,.20,164,633),(2.60,.24,241,617),(3.28,.24,200,642),
        (3.85,.25,242,628),(4.47,.21,207,628),(4.94,.18,249,665),
        (5.69,.27,247,649))
def signed(a,b):
    return (a-b+math.pi)%math.tau-math.pi
def smooth(a,b,x):
    t=min(1.,max(0.,(x-a)/(b-a)))
    return t*t*(3.-2.*t)
def fb(x,z,seed):
    return noise(Vector((x,z,seed)),noise_basis='PERLIN_ORIGINAL')
def gauss(x):
    return math.exp(-x*x)
def legacy(a,j,x,z):
    u=j/STRIPS
    n1=fractal(Vector((x*.009,z*.009,1.23)),1.,2.1,4)
    n2=fractal(Vector((x*.035,z*.035,3.8)),1.,2.,3)
    ridges=.52+.22*math.sin(5*a+2)+.18*math.sin(11*a+.7)+.09*math.sin(19*a)
    return -43+math.sin(math.pi*u)**1.15*(100+140*ridges+55*n1+22*n2)
def existing_north(a,d,x,z):
    # This is the Stage 26 toe formula. The first six radial rows are unchanged;
    # its far end fades out before the new shoulders reach skyline height.
    toe=-51+smooth(0,116,d)*19
    front_d=109+25*math.sin(5*a+.6)+18*math.sin(9*a+1.4)+9*math.sin(15*a)
    front=(28+10*math.sin(4*a+2.2)+12*math.sin(8*a+.1))*gauss((d-front_d)/56)
    rock=fb(x*.009,z*.009,4.2)*12+fb(x*.020,z*.020,7.3)*4
    gullies=abs(fb(x*.005+z*.002,z*.010,5.1))*17
    low=toe+smooth(2,95,d)*(front+rock-gullies+14*abs(fb(x*.011+z*.007,z*.006,1.3))*smooth(45,150,d))
    m=0.
    for b,w,h,r in ((.15,.26,116,318),(.56,.19,153,366),(.99,.23,128,304),
           (1.32,.13,141,336),(1.54,.18,60,395),(1.82,.18,165,343),
           (2.03,.12,137,311),(2.38,.22,181,390),(2.92,.17,140,321),
           (3.40,.23,180,368),(3.83,.19,118,328),(4.20,.16,192,365),
           (4.62,.20,143,324),(5.04,.23,156,433),(5.48,.21,162,352),(5.93,.23,113,333)):
        offset=30*math.sin(a*7+.6)+14*math.sin(a*17-1.6)
        base=gauss(signed(a,b)/w)*gauss((d-r-offset)/(106 if d<r+offset else 81))
        axial=signed(a,b)
        shoulder=math.exp(-abs(axial+.00030*(d-r))*2.1/w)
        knife=max(0.,1.-abs(d-r+24*math.sin(a*7))/(92 if d<r else 63))
        cross=abs(math.sin(axial*54+d*.017+1.6*fb(x*.009,z*.007,8.2)))
        m+=h*base+h*.46*shoulder*knife+base*(8*cross-6)*smooth(70,160,h)
    back=(88+29*math.sin(a*7+.8)+20*math.sin(a*15))*gauss((d-617-47*math.sin(a*5))/135)
    return low+smooth(2,95,d)*(m+back)+smooth(150,330,d)*18
def art(a,d,x,z):
    # Asymmetric erosional cross-section across the ridge. Curved glacial
    # gullies and oriented local spur tips create relief, not horizontal stripes.
    ne=fb(x*.006,z*.006,4.7)
    nw=fb(x*.014,z*.013,8.7)
    mid_terms=[]
    for b,w,h,r,dip in MASSIFS:
        a0=signed(a,b)
        delta=d-r
        kappa=(a0+dip*delta/1250.+.024*ne)/w
        flank=gauss(kappa)
        dr=delta-(26*math.sin(a0*10)+12*ne)
        slope=gauss(dr/(114 if dr<0 else 68))
        blade=math.exp(-abs(kappa+.11*nw)*3.1)*max(0.,1.-abs(dr)/(148 if dr<0 else 57))
        cut=gauss((abs(kappa)-(.48+ne*.17))/.15)*flank*gauss((d-240.)/131.)
        mid_terms.append(h*(.76*flank*slope+.30*blade-.12*cut))
    highest=max(mid_terms)
    mid=highest+.29*(sum(mid_terms)-highest)
    back=max(h*gauss((signed(a,b)+.031*ne)/w)*gauss((d-r-(28*ne))/(146 if d<r else 103))
             for b,w,h,r in BACK)
    lower_d=147+27*math.sin(a*5+.7)+21*math.sin(a*9+1.8)
    lower=(34+17*math.sin(a*7+1.2)+8*math.sin(a*13))*gauss((d-lower_d)/61)
    relief=smooth(72,173,d)
    # Lower foothills remain softer. Smaller-scale cuts only enter the rock mass.
    # Fine branching incision follows the fall line; its displacement is
    # smaller than each geometric fold and attenuated away from the rock mass.
    cuts=1.-abs(fb(x*.014+z*.004, z*.009, 2.1))
    stone=smooth(23.,150.,max(mid,back))
    fine=stone*(6.*nw-10.*cuts*cuts*cuts+7.*ne)
    return -44+smooth(70,174,d)*22+lower+mid+back+relief*(12*ne+5*nw+fine)
def make():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    angles=[]
    for i in range(N0):
        a=math.tau*i/N0
        angles.append(a)
        if abs(signed(a,math.pi*.5))<1.02:
            angles.append(a+math.pi/N0)
    verts=[];faces=[]
    for a in angles:
        cx,cz=math.cos(a),math.sin(a)
        edge=(abs(cx/333)**6+abs(cz/535)**6)**(-1/6)
        edge+=6*math.sin(5*a+.4)+4*math.sin(9*a+2.2)
        north=1.-smooth(.61,1.04,abs(signed(a,math.pi*.5)))
        for j,d in enumerate(DEPTHS):
            u=j/STRIPS
            old_x=cx*(340+u*520);old_z=350+cz*(520+u*470)
            nx=cx*(edge+d);nz=419+cz*(edge+d)
            x=old_x+(nx-old_x)*north
            z=old_z+(nz-old_z)*north
            y0=legacy(a,j,old_x,old_z)
            if north>0.:
                y0+=(existing_north(a,d,nx,nz)-y0)*north
            # Preserve layout and near toe exactly, or land rays change.
            sculpt=smooth(59,176,d)
            y=y0+(art(a,d,x,z)-y0)*sculpt
            verts.append((x,-z,y))
    for i in range(len(angles)):
        for j in range(STRIPS):
            p=i*len(DEPTHS)+j;q=(i+1)%len(angles)*len(DEPTHS)+j
            faces.append((p,q,q+1,p+1))
    mesh=bpy.data.meshes.new("Layered arêtes, couloirs and foothills")
    mesh.from_pydata(verts,[],faces);mesh.update()
    obj=bpy.data.objects.new("Valley Skyline",mesh)
    scene.collection.objects.link(obj)
    for poly in mesh.polygons:
        poly.use_smooth=True
    mat=bpy.data.materials.new("Wind-packed snow over alpine slate")
    mat.diffuse_color=(.54,.61,.66,1.)
    mesh.materials.append(mat)
    obj.select_set(True);bpy.context.view_layer.objects.active=obj
    bpy.ops.export_scene.gltf(filepath=str(ASSET),export_format="GLB",use_selection=True,
                              export_normals=True,export_materials="NONE")
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE),compress=True)
    print("STAGE33_MESH",len(verts),"vertices",len(faces)*2,"triangles",
          min(y for _,_,y in verts), max(y for _,_,y in verts))
make()
