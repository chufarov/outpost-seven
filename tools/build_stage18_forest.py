"""Original northern spruce collection, Blender 4.3+.
A deterministic authored branch skeleton drives all three visible meshes of
each individual: no commercial imagery, no network inputs, no borrowed model.
Z-up construction; glTF exporter converts to Godot's metre/Y-up convention.
Run: blender -b -t 2 -P tools/build_stage18_forest.py
"""
import bpy
import math
import random
from pathlib import Path
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
UP = Vector((0, 0, 1))
TAU = math.tau
# name, height, skirt radius, crown start, whorls, average major limbs,
# trunk bend, crown density, amount of snow retained
SPEC = [
    ('MatureWhiteSpruce', 8.7, 2.04, .13, 12, 6, .16, 1., .70),
    ('DenseYoungSpruce', 5.4, 1.50, .06, 10, 5, .04, 1.22, .82),
    ('SlenderBlackSpruce', 10.1, 1.23, .27, 14, 5, .28, .85, .56),
    ('OldWideSpruce', 7.7, 2.50, .15, 11, 6, .21, 1.13, .66),
    ('WindBentSpruce', 8.3, 1.94, .18, 12, 5, .72, .87, .49),
    ('OpenRaggedSpruce', 9.0, 1.83, .25, 12, 5, .23, .72, .53),
    ('StuntedTreelineSpruce', 4.25, 1.66, .05, 8, 5, .36, 1.15, .76),
    ('BrokenLeaderSpruce', 7.15, 1.91, .21, 10, 6, .36, .86, .59),
]
LOD_NAMES = ['near', 'mid', 'far']
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
material = bpy.data.materials.new('Spruce_Bark_Needles_Sculpted_Frost')
material.use_nodes = True
nodes = material.node_tree.nodes
bsdf = nodes.get('Principled BSDF')
bsdf.inputs['Roughness'].default_value = .88
bsdf.inputs['Specular IOR Level'].default_value = .27
col = nodes.new('ShaderNodeVertexColor')
col.layer_name = 'Appearance'
material.node_tree.links.new(col.outputs['Color'], bsdf.inputs['Base Color'])
material.diffuse_color = (.25, .36, .27, 1.)
tex=nodes.new('ShaderNodeTexImage')
tex.image=bpy.data.images.load(str(ROOT/'game/graphics/textures/stage18_spruce_needles.png'))
tex.image.pack()
mul=nodes.new('ShaderNodeMixRGB');mul.blend_type='MULTIPLY';mul.inputs[0].default_value=1.
material.node_tree.links.new(col.outputs['Color'],mul.inputs[1])
material.node_tree.links.new(tex.outputs['Color'],mul.inputs[2])
material.node_tree.links.new(mul.outputs['Color'],bsdf.inputs['Base Color'])
material.node_tree.links.new(tex.outputs['Alpha'],bsdf.inputs['Alpha'])
material.surface_render_method='DITHERED'

class Geometry:
    def __init__(self, seed):
        self.vertices, self.faces, self.colors, self.uv = [], [], [], []
        self.rng = random.Random(seed)

    def vertex(self, p, color, variation=.065, uv=(.50,.125)):
        self.vertices.append(tuple(p))
        mult = self.rng.uniform(1 - variation, 1 + variation)
        self.colors.append(tuple(max(0., min(1., c * mult)) for c in color) + (1.,))
        self.uv.append(uv)
        return len(self.vertices)-1

    def triangle(self, a, b, c, color):
        self.faces.append(tuple(self.vertex(p, color) for p in (a, b, c)))

    def loft(self, points, radii, sides, color, *, flatten=1., irregular=.12,
             facets=False, snow=False, bark=False):
        """Continuous rounded tapered skin about a curved twig/branch.
        Radii can vary independently and caps have actual enclosed thickness."""
        rng = self.rng
        start = len(self.vertices)
        radial_noise = [rng.uniform(1-irregular, 1+irregular) for _ in range(sides)]
        for j, p in enumerate(points):
            tangent = (points[min(j+1, len(points)-1)] - points[max(j-1, 0)]).normalized()
            across = tangent.cross(UP)
            if across.length < .02:
                across = tangent.cross(Vector((0,1,0)))
            across.normalize()
            vertical = across.cross(tangent).normalized()
            for k in range(sides):
                ang = TAU*k/sides
                r = radii[j]*radial_noise[k]*rng.uniform(.92,1.08)
                a, b = math.cos(ang), math.sin(ang)
                pnt = p + across*(r*a) + vertical*(r*b*flatten)
                shade = 1.
                if bark:
                    shade = (.77 + .26*(k%2) + .17*math.sin(ang*3+j*.9))
                elif snow:
                    shade = .91+.09*max(0.,b)
                else:
                    shade = .86+.17*max(0.,b)
                self.vertex(pnt, tuple(c*shade for c in color), .055)
            if j:
                for k in range(sides):
                    a=start+(j-1)*sides+k; b=start+(j-1)*sides+(k+1)%sides
                    c=start+j*sides+(k+1)%sides; d=start+j*sides+k
                    self.faces.append((a,d,c,b))
        self.faces.append(tuple(start+k for k in range(sides)))
        self.faces.append(tuple(start+(len(points)-1)*sides+k for k in reversed(range(sides))))

    def spray(self, a, b, width, color, lod, seed, loaded=False):
        """Crossed curved needle-spray cards. Alpha texture is a six-variant
        authored atlas of individual tapered needles; woody axes retain geometry.
        Unlike solid wedge foliage, individual needles remain visible at edges."""
        rng=random.Random(seed)
        tangent=(b-a).normalized()
        side=tangent.cross(UP)
        if side.length<.05:side=Vector((1,0,0))
        side.normalize()
        vertical=side.cross(tangent).normalized()
        tile=seed%6
        u0=(tile%2)*.5+.006
        u1=u0+.488
        # Blender UV V is bottom-up; exporter flips to glTF image coordinates.
        v0=1-(tile//2)*.25-.006
        v1=v0-.238
        # One oblique plane and one near-vertical plane, independently curved.
        # Far LOD uses two broader cards per bough and no micro twig geometry.
        rolls=[(.12 if lod==0 else .03),1.33]
        for roll in rolls:
            d=(side*math.cos(roll)+vertical*math.sin(roll)).normalized()
            base=len(self.vertices)
            rings=[(0.,.56),(.37,1.18),(1.,.51)] if lod==0 else [(0.,.68),(.48,1.10),(1.,.51)]
            for t,w in rings:
                p=a.lerp(b,t)+UP*width*.19*math.sin(t*math.pi)
                for sign,v in [(-1,v0),(1,v1)]:
                    # A light top-side frosting remains attached to needle
                    # silhouettes, independent of the larger snow deposits.
                    frost=(.26*math.sin(math.pi*t)) if loaded and roll>1.0 and sign>0 else 0.
                    shade=tuple(c*(1-frost)+frost*.69 for c in color)
                    self.vertex(p+d*sign*width*w,shade,.042,(u0+(u1-u0)*t,v))
            for j in range(len(rings)-1):
                q=base+2*j
                self.faces.append((q,q+1,q+3,q+2))

    def cap(self, a,b,width,color,lod,seed):
        # Snow blankets upper part of needles/twig; lower section intersects the
        # foliage. Thick lobed drifts, not floating white strips.
        rng=random.Random(seed)
        # Shorter individual rounded deposits, seated in the needle mass.
        # Wind leaves space between neighbouring patches.
        length=rng.uniform(.65,.83)
        end=a.lerp(b,length)
        p0=a.lerp(end,.13)+UP*width*.09
        p1=a.lerp(end,.30)+UP*width*.26
        pc=a.lerp(end,.53)+UP*width*.30
        p2=a.lerp(end,.72)+UP*width*.24
        p3=a.lerp(end,.91)+UP*width*.10
        if lod==0:
            self.loft([p0,p1,pc,p2,p3],[width*.13,width*.53,width*.70,width*.50,width*.04],8,color,
                      flatten=.49, irregular=.12,snow=True)
        elif lod==1:
            self.loft([p0,pc,p3],[width*.10,width*.64,width*.035],4,color,
                      flatten=.45, irregular=.12,snow=True)
        else:
            self.loft([p0,pc,p3],[width*.08,width*.64,width*.03],3,color,
                      flatten=.41, irregular=.10,snow=True)

def trunk_at(h, H, bend, variant):
    t = h/H
    return Vector((bend*(t*t*.9+.1*math.sin(t*5)), bend*.35*math.sin(t*4.8+variant)*t, h))

def make_tree(variant,lod):
    name,H,R,skirt,whorls,nbranches,bend,density,snowload=SPEC[variant]
    rng = random.Random(17007+variant*239)
    g = Geometry(17007+variant*239+lod*779)
    # Furrowed, tapering trunk. Thick butt at root, thin terminal leader.
    bark=(.17,.116,.073)
    nr={0:11,1:7,2:4}[lod]
    tr=[trunk_at(H*i/nr,H,bend,variant) for i in range(nr+1)]
    radius = .085 + R*.021
    tr_rad=[radius*(1-(i/nr)*.92)**1.18 for i in range(nr+1)]
    tr_rad[0]*=1.44
    g.loft(tr,tr_rad, {0:10,1:7,2:5}[lod],bark,irregular=.22,bark=True)
    pine_palette=[(.16,.27,.15),(.20,.31,.17),(.17,.30,.19),(.12,.22,.145)]
    frost_palette=[(.82,.87,.85),(.69,.77,.78),(.89,.91,.88)]
    # Broken lower twigs, characteristic northern black spruce.
    for i in range(3+variant%3):
        h=H*skirt*rng.uniform(.28,.92)
        a=trunk_at(h,H,bend,variant)
        angle=rng.random()*TAU
        delta=Vector((math.cos(angle),math.sin(angle),-.31))*R*rng.uniform(.17,.28)
        if lod!=2:g.loft([a,a.lerp(a+delta,.63),a+delta],[radius*.35,.035,.005],4,bark,bark=True)

    for layer in range(whorls):
        f=layer/max(1.,whorls-1)
        h=H*(skirt+(1-skirt)*f*.93)
        # Asymmetric whorl heights and staggered spiral. Large crown shapes are
        # fixed by the species descriptor, then each bough individually shaped.
        lim=R*max(.035,(1-f)**.81)
        if variant==2: lim *= .73+.28*f
        if variant==3: lim *= 1.06-.18*f
        if variant==7 and f>.83: lim*=.72
        n=nbranches+rng.choice([-1,0,0,1])
        for j in range(n):
            angle=TAU*j/n+layer*2.399963+rng.uniform(-.44,.44)
            rad=Vector((math.cos(angle),math.sin(angle),0))
            side=Vector((-rad.y,rad.x,0))
            lean=(1.+(.24 if variant==4 else .10)*rad.x)
            L=lim*rng.uniform(.72,1.21)*lean
            base=trunk_at(h+rng.uniform(-.08,.08)*H/whorls,H,bend,variant)
            # Old weighted limbs sag under snow, then terminal twig tips lift.
            drop=L*rng.uniform(.09,.27)*(1-.30*f)
            rise=L*rng.uniform(.04,.17)
            curve=side*L*rng.uniform(-.13,.13)
            axis=[base,base+rad*L*.32-UP*drop*.45+curve*.24,
                base+rad*L*.68-UP*drop+curve*.66,base+rad*L-UP*(drop*.72)+UP*rise+curve]
            leaf_color=rng.choice(pine_palette)
            snow_color=rng.choice(frost_palette)
            branch_snow=rng.random()<snowload
            seed=rng.randint(0,200000000)
            if lod==0 or (lod==1 and L>.85):
                radius0=max(.006,.027*L)
                g.loft([axis[0],axis[2],axis[3]],[radius0,radius0*.35,.003],{0:4,1:3}[lod],bark,irregular=.18)
            # Branchlets are oriented off the principal limb; distinct staggered
            # sprays overlap to form a full bough but retain transparent gaps.
            shoots=[]
            count=max(2,int(3.0*density + (L>1.4)))
            for k in range(count):
                t=.18+k*.68/max(1,count-1)
                p=axis[0].lerp(axis[1],t/.32) if t<=.32 else (axis[1].lerp(axis[2],(t-.32)/.36) if t<=.68 else axis[2].lerp(axis[3],(t-.68)/.32))
                for s in [-1,1]:
                    lateral=L*(.34*(1-t)+.15)*rng.uniform(.81,1.24)
                    delta=(side*s*lateral+rad*(L*(.19+.13*(1-t)))*rng.uniform(.8,1.14)+UP*L*rng.uniform(-.10,.052))
                    end=p+delta
                    width=max(.021, min(.22, (L*.145+.046)*(1-.30*t)*density*rng.uniform(.8,1.20)))
                    shoots.append((p,end,width,rng.choice(pine_palette),rng.random()<snowload*.72,rng.randint(0,200000000)))
            # central leader of each main twig, plus short upward sprays
            if density>.9 and L>.38:
                shoots.append((axis[0].lerp(axis[1],.58), axis[2]+side*L*.17-UP*L*.022,
                               max(.024,L*.09),leaf_color,branch_snow,seed+21))
                shoots.append((axis[1],axis[2]-side*L*.22+UP*L*.04,
                               max(.024,L*.10),leaf_color,False,seed+103))
            shoots.append((axis[1],axis[3]+rad*L*.09,max(.025,L*.11*density),leaf_color,branch_snow,seed))
            # Main needle geometry is identical across LOD geometry where
            # possible; distant meshes combine a few secondary sprays.
            if lod==2:
                # Broad compound bough envelope: silhouette is retained, full
                # microgeometry is not. About 10–14 triangles per limb.
                if (layer+j)%3!=0:
                    g.spray(axis[0],axis[3],max(.04,L*.29),leaf_color,lod,seed,branch_snow)
                    if branch_snow and (layer+j)%2==0:
                        g.cap(axis[1],axis[3],max(.035,L*.11),snow_color,lod,seed)
                continue
            for si,(p,end,width,color,loaded,local_seed) in enumerate(shoots):
                if lod==1 and si not in [0,1,len(shoots)-3,len(shoots)-2,len(shoots)-1]:continue
                g.spray(p,end,width*(1.27 if lod==1 else 1.17),color,lod,local_seed,loaded)
                if lod==0 and loaded and si%2==0 and si < len(shoots)-1:
                    g.cap(p,end,width*.75,snow_color,lod,local_seed)
            # Heavier central bough blanket on mature loaded branches.
            if branch_snow and L>.40:
                width=max(.045,min(.155,L*.095*density))
                g.cap(axis[1],axis[3],width,snow_color,lod,seed)
    # Terminal needle growth covers the tapered leader; variant 7 has a broken
    # stub and offset secondary leader instead of a perfectly conical crown.
    for j in range(5 if lod==0 else 3):
        a=trunk_at(H*(.87+.02*j),H,bend,variant)
        ang=j*2.399963+variant
        end=trunk_at(H*(1.00-.008*j),H,bend,variant)+Vector((.16*math.cos(ang),.16*math.sin(ang),0))
        if variant==7:end+=Vector((.30,0,-.17))
        g.spray(a,end,max(.033,.087-.009*j),pine_palette[j%len(pine_palette)],lod,variant*99+j)
    return g

objects=[]
for lod,lname in enumerate(LOD_NAMES):
    batch=[]
    for i in range(len(SPEC)):
        g=make_tree(i,lod)
        name='Spruce%02d'%i
        mesh=bpy.data.meshes.new('%s_%s'%(name,lname))
        mesh.from_pydata(g.vertices,[],g.faces);mesh.update()
        for p in mesh.polygons:p.use_smooth=True
        colors=mesh.color_attributes.new(name='Appearance',type='BYTE_COLOR',domain='POINT')
        colors.data.foreach_set('color',[v for c in g.colors for v in c])
        uv=mesh.uv_layers.new(name='NeedleAtlas')
        for loop in mesh.loops:uv.data[loop.index].uv=g.uv[loop.vertex_index]
        mesh.materials.append(material)
        obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj)
        obj['species']=SPEC[i][0];obj['lod']=lname
        batch.append(obj);objects.append((obj,lod,i))
        mesh.calc_loop_triangles()
        print('FOREST_MESH',i,lname,SPEC[i][0],len(mesh.vertices),len(mesh.loop_triangles))
    bpy.ops.object.select_all(action='DESELECT')
    for o in batch:o.select_set(True)
    bpy.context.view_layer.objects.active=batch[0]
    bpy.ops.export_scene.gltf(filepath=str(ROOT/'game/assets'/('spruce_stage18_%s.glb'%lname)),
        export_format='GLB',use_selection=True,export_normals=True,export_materials='NONE',export_active_vertex_color_when_no_material=True,
        export_vertex_color='ACTIVE',export_extras=True)
    for o in batch:
        # Keep names consistent across exports; arrange source library afterwards.
        o.name=o.name+'_'+lname
for obj,lod,i in objects:
    obj.location=(i*6,lod*10,0)
    obj.name=SPEC[i][0]+'_'+LOD_NAMES[lod]
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'art_source'/'OutpostSeven_Forest_Stage18.blend'),compress=True)
