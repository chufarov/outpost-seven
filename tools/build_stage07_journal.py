"""Original desk journal for evening of day one. Blender 4.x, no add-ons."""
import bpy, math, random
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
random.seed(271)
def B(p): return (p[0], -p[2], p[1])
def material(name, color, roughness, image=None):
    m=bpy.data.materials.new(name); m.use_nodes=True; m.diffuse_color=(*color,1)
    bs=m.node_tree.nodes.get('Principled BSDF'); bs.inputs['Base Color'].default_value=(*color,1); bs.inputs['Roughness'].default_value=roughness
    if image:
        tex=m.node_tree.nodes.new('ShaderNodeTexImage'); tex.image=image; m.node_tree.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
    return m
# Fine paper fibre raster packed in the source; not an external stock image.
img=bpy.data.images.new('Journal paper grain',width=256,height=256)
pixels=[]
for j in range(256):
    for i in range(256):
        n=random.uniform(-.022,.022) + math.sin(i*.61+j*.34)*.006
        pixels.extend((.81+n,.785+n,.69+n,1))
img.pixels.foreach_set(pixels); img.pack()
paper=material('Uncoated ivory paper',(.81,.785,.69),.91,img)
edge=material('Paper cut edges',(.67,.64,.55),.92)
cover=material('Charcoal linen cover',(.047,.066,.076),.81)
cloth_path=ROOT/'art_source/textures/stage06/navy_color.jpg'
if cloth_path.exists():
    cover_img=bpy.data.images.load(str(cloth_path));cover_img.pack();n=cover.node_tree.nodes.new('ShaderNodeTexImage');n.image=cover_img;cover.node_tree.links.new(n.outputs['Color'],cover.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
rule=material('Blue ink ruling',(.13,.21,.23),.91)
thread=material('Spine binding thread',(.47,.39,.22),.78)

def mesh(name,verts,faces,mat,uv=True):
    d=bpy.data.meshes.new(name);d.from_pydata([B(v) for v in verts],[],faces);d.update();o=bpy.data.objects.new(name,d);bpy.context.scene.collection.objects.link(o);o.data.materials.append(mat)
    if uv:
        uv_layer=d.uv_layers.new(name='Surface')
        for p in d.polygons:
            for k in p.loop_indices:
                c=verts[d.loops[k].vertex_index];uv_layer.data[k].uv=((c[0]+.13)/.26,(c[2]+.09)/.18)
    return o

def rounded_cover(name,x0,x1,z0,z1,bottom,top,r,mat):
    coords=[]
    for cx,cz,start in [(x1-r,z1-r,0),(x0+r,z1-r,90),(x0+r,z0+r,180),(x1-r,z0+r,270)]:
        for q in range(6):
            a=math.radians(start+q*90/5);coords.append((cx+r*math.cos(a),cz+r*math.sin(a)))
    v=[(x,y,z) for y in (bottom,top) for x,z in coords];n=len(coords);f=[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]
    for i in range(n):j=(i+1)%n;f.append((i,j,n+j,n+i))
    o=mesh(name,v,f,mat); mod=o.modifiers.new('Cloth edge radius','BEVEL');mod.width=.0018;mod.segments=3
    return o

rounded_cover('Left board',-.126,-.002,-.092,.092,.001,.005,.009,cover)
rounded_cover('Right board',.002,.126,-.092,.092,.001,.005,.009,cover)
# Actual 18 sheets each side, curved vertically by a sewn central binding.
# Sheet topology models the paper fore-edge and gutter, rather than a solid slab.
def y_at(x,level):
    u=abs(x)/.12
    return .0052+level*.00046+.0048*math.exp(-u*8)+.0018*u*u
for sign in [-1,1]:
    for level in range(9):
        v=[];f=[];nx=12 if level==8 else 5;nz=8 if level==8 else 2
        for i in range(nx+1):
            x=sign*(.002+i*.119/nx)
            for j in range(nz+1):
                z=-.087+j*.174/nz;z+=.00016*math.sin(level*1.7+j*.5)*abs(x)/.12
                v.append((x,y_at(x,level*2),z))
        for i in range(nx):
            for j in range(nz):
                a=i*(nz+1)+j;b=a+nz+1
                f.append((a,a+1,b+1,b) if sign>0 else (a,b,b+1,a+1))
        o=mesh(('Left' if sign<0 else 'Right')+f' leaf {level+1:02d}',v,f,paper if level==8 else edge)
        mod=o.modifiers.new('Actual paper thickness','SOLIDIFY');mod.thickness=.00028
        if level==8:
            for k in range(1,11):
                z=-.066+k*.0115;vline=[]
                for i in range(13):
                    x=sign*(.014+i*.099/12)
                    vline += [(x,y_at(x,level*2)+.00013,z-.00012),(x,y_at(x,level*2)+.00013,z+.00012)]
                faces=[(i*2,i*2+1,i*2+3,i*2+2) if sign>0 else (i*2,i*2+2,i*2+3,i*2+1) for i in range(12)]
                mesh(f'Printed horizontal rule {sign} {k}',vline,faces,rule)
# Visible fine thread loops following the gutter.
for j in range(5):
    pts=[];z=-.064+j*.032
    for k in range(17):
        a=math.pi*k/16;pts.append((.007*math.cos(a),.018+.0015*math.sin(a),z))
    c=bpy.data.curves.new('Bound thread','CURVE');c.dimensions='3D';c.bevel_depth=.00055;c.bevel_resolution=2;s=c.splines.new('POLY');s.points.add(len(pts)-1)
    for q,p in zip(s.points,pts):q.co=(*B(p),1)
    o=bpy.data.objects.new('Sewn thread',c);bpy.context.scene.collection.objects.link(o);o.data.materials.append(thread)
# Consolidate objects by compatible static material to reduce draw calls.
for o in bpy.context.scene.objects: o.select_set(True)
bpy.context.view_layer.objects.active=next(iter(bpy.context.scene.objects))
bpy.ops.object.convert(target='MESH');bpy.ops.object.join();o=bpy.context.object;o.name='EveningJournal';o.data.name='SewnNotebookGeometry'
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'art_source/OutpostSeven_EveningJournal_Stage07.blend'),compress=True)
bpy.ops.export_scene.gltf(filepath=str(ROOT/'game/assets/evening_journal.glb'),export_format='GLB',use_selection=True,export_apply=True,export_yup=True,export_texcoords=True,export_normals=True,export_materials='EXPORT')
print('EVENING_JOURNAL_EXPORT', len(o.data.vertices),len(o.data.polygons))
