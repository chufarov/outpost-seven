"""Original winter dwarf willow and alder brush. Real tapered branching geometry and partly buried stones.
Meter scale, leafless stems emerge from snow; authored materials use vertex
colors, no new image textures. Runtime clusters are off the traveled route.
Run: blender -b -t 2 -P tools/build_stage30_winter_scrub.py
"""
from pathlib import Path
from mathutils import Vector
import bpy, bmesh, math, random
ROOT=Path(__file__).resolve().parents[1]
UP=Vector((0,0,1))
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
mat=bpy.data.materials.new('Dormant Willow / Alder - Bark and Snow')
mat.use_nodes=True;nt=mat.node_tree;v=nt.nodes.new('ShaderNodeVertexColor');v.layer_name='BarkColor'
tex=nt.nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(ROOT/'game/graphics/textures/stage30_stone_grain.png'));tex.image.pack()
mul=nt.nodes.new('ShaderNodeMixRGB');mul.blend_type='MULTIPLY';mul.inputs[0].default_value=1.
nt.links.new(v.outputs['Color'],mul.inputs[1]);nt.links.new(tex.outputs['Color'],mul.inputs[2]);nt.links.new(mul.outputs['Color'],nt.nodes.get('Principled BSDF').inputs['Base Color'])
nt.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.92
class Mesh:
    def __init__(self,rng):self.v=[];self.f=[];self.c=[];self.uv=[];self.rng=rng
    def twig(self,points,radii,color,snow=False,sides=5):
        base=len(self.v)
        for i,p in enumerate(points):
            d=(points[min(i+1,len(points)-1)]-points[max(0,i-1)]).normalized()
            a=d.cross(UP)
            if a.length<.05:a=d.cross(Vector((1,0,0)))
            a.normalize();b=d.cross(a)
            for k in range(sides):
                th=2*math.pi*k/sides;side=a*math.cos(th)+b*math.sin(th)
                self.v.append(tuple(p+side*radii[i]))
                frost=max(0.,side.z)*(.8 if snow else .0)
                c=[max(0.,min(1.,x*(1-frost)+frost*y))*self.rng.uniform(.91,1.07) for x,y in zip(color,(.77,.84,.83))]
                self.c.append(tuple(min(1.,x) for x in c)+(1.,));self.uv.append((.50,.12))
            if i:
                for k in range(sides):
                    q=base+(i-1)*sides;w=base+i*sides
                    self.f.append((q+k,q+(k+1)%sides,w+(k+1)%sides,w+k))
        self.f.append(tuple(base+(len(points)-1)*sides+k for k in range(sides)))
def stone(m,center,scale,seed):
    # Snow-bound glacial stone: closed irregular icosphere, partly buried.
    # Low, uneven stone patch where the top has retained a mantle of snow.
    rng=random.Random(seed)
    bm=bmesh.new()
    bmesh.ops.create_icosphere(bm,subdivisions=2,radius=1.0)
    bm.verts.ensure_lookup_table();bm.verts.index_update()
    base=len(m.v)
    for v in bm.verts:
        x,y,z=v.co
        shape=1.+.11*math.sin(5.1*x+3.1*y+seed)*math.cos(4.4*z-2.9*y)
        m.v.append((center[0]+x*scale[0]*shape,center[1]+y*scale[1]*shape,center[2]+z*scale[2]*shape))
        frost=max(0.,min(1.,(z-.13+.20*math.sin(6*x+4*y+seed))*2.4))
        rock=(.17,.205,.226);snow=(.68,.78,.85)
        mineral=.86+.19*math.sin(x*11+y*3+z*4)+.09*rng.random()
        m.c.append(tuple(max(0.,min(1.,a*mineral*(1-frost)+b*frost)) for a,b in zip(rock,snow))+(1.,))
        # Planar mapping on low, partly buried boulders. Keep the whole
        # footprint in the textured top 3/4 of the shared atlas.
        m.uv.append((.12+.76*(x+1.)*.5,.34+.61*(y+1.)*.5))
    for f in bm.faces:
        m.f.append(tuple(base+v.index for v in f.verts))
    bm.free()

def generate(variant):
    rng=random.Random(30191+variant*239);m=Mesh(rng)
    for j in range([8,10,7][variant]):
        ang=2*math.pi*j/[8,10,7][variant]+rng.uniform(-.38,.38)
        d=Vector((math.cos(ang),math.sin(ang),0));side=Vector((-d.y,d.x,0))
        L=rng.uniform(.38,.94)*[1.0,.76,1.14][variant]
        p0=d*rng.uniform(.02,.13)-UP*.12
        p1=p0+d*L*.15+UP*L*.28; p2=p0+d*L*.39+UP*L*.69; p3=p0+d*L*.58+UP*L
        bend=side*rng.uniform(-.15,.15)*L;p2+=bend*.4;p3+=bend
        bark=rng.choice([(.20,.118,.074),(.27,.151,.093),(.31,.18,.12),(.21,.17,.12)])
        r=rng.uniform(.008,.021)
        m.twig([p0,p1,p2,p3],[r,r*.71,r*.38,.0019],bark,j%4==0,4)
        for q in range(2 if variant!=2 else 1):
            f=.32+.27*q;p=p1.lerp(p3,f)
            for sign in (-1,1):
                e=p+d*L*.12+side*sign*rng.uniform(.13,.25)*L+UP*L*rng.uniform(.16,.29)
                c=p.lerp(e,.47)-UP*.022
                m.twig([p,c,e],[r*.36,r*.23,.0012],bark,(j+q+sign)%5==0,3)
                if q==1 and j%3==0:
                    e2=c+UP*L*.20+side*sign*L*.055
                    m.twig([c,e2],[r*.17,.0009],bark,False,3)
    if variant==1:
        stone(m,(.40,-.24,-.042),(.38,.27,.25),30191)
        stone(m,(.89,-.40,-.048),(.21,.17,.14),30192)
    elif variant==2:
        stone(m,(-.37,.28,-.055),(.47,.33,.32),30197)
    mesh=bpy.data.meshes.new('Scrub_%d'%variant);mesh.from_pydata(m.v,[],m.f);mesh.update()
    co=mesh.color_attributes.new(name='BarkColor',type='BYTE_COLOR',domain='POINT');co.data.foreach_set('color',[v for c in m.c for v in c]);mesh.materials.append(mat)
    uv=mesh.uv_layers.new(name='RockGrain')
    for loop in mesh.loops:uv.data[loop.index].uv=m.uv[loop.vertex_index]
    for f in mesh.polygons:f.use_smooth=True
    obj=bpy.data.objects.new('WinterScrub%d'%variant,mesh);bpy.context.collection.objects.link(obj)
    mesh.calc_loop_triangles();print('WINTER_SCRUB',variant,len(mesh.vertices),len(mesh.loop_triangles))
    return obj
obs=[generate(i) for i in range(3)]
for ob in obs:ob.select_set(True)
bpy.context.view_layer.objects.active=obs[0]
bpy.ops.export_scene.gltf(filepath=str(ROOT/'game/assets/stage30_winter_scrub.glb'),export_format='GLB',use_selection=True,export_normals=True,export_materials='NONE',export_active_vertex_color_when_no_material=True,export_vertex_color='ACTIVE')
for i,ob in enumerate(obs):ob.location.x=i*2.
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'art_source/OutpostSeven_WinterScrub_Stage30.blend'),compress=True)
