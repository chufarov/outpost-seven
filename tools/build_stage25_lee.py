"""Generate Lee Carver's field clothing and edit the existing CC0 actor base, in Blender 4.x.
blender -b -t 2 -P tools/build_stage25_lee.py [-- SOURCE_ROOT OUTPUT_ROOT]
No downloads. The .blend is fully editable (including the skinned panels and original expression keys).
"""
import bpy, math, sys, struct, json, hashlib, os
import numpy as np
from math import sin, cos, exp, pi
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
root=Path(args[0]).resolve() if args else Path(__file__).resolve().parents[1]
out=Path(args[1]).resolve() if len(args)>1 else root
bpy.ops.wm.open_mainfile(filepath=str(root/'art_source/OutpostSeven_Nathan_Character_Stage16.blend'))
bpy.context.preferences.filepaths.save_version=0
rig=bpy.data.objects['NathanRig']; rig.name='LeeCarverArmature'
keep=['ShadowHead','ShadowHead_Brows','ShadowHead_Eyeball_l','ShadowHead_Eyeball_r','ShadowHead_Pupil_l','ShadowHead_Pupil_r','ShadowHead_Iris_l','ShadowHead_Iris_r','ShadowHead_Lashes','BareHand_L','BareHand_R','WinterLeg_L','WinterLeg_R','WinterFoot_L','WinterFoot_R','WinterTorso','WinterArm_L','WinterArm_R']
for obj in list(bpy.data.objects):
    if obj!=rig and obj.name not in keep:bpy.data.objects.remove(obj,do_unlink=True)
bpy.context.view_layer.update()
def lin(v):
    x=v/255;return x/12.92 if x<.04045 else ((x+.055)/1.055)**2.4
def fabric(name, rgb, rough, metallic=0, dye=False):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=tuple(lin(x) for x in rgb)+(1,)
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=m.diffuse_color;p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metallic
    if not metallic:p.inputs['Specular IOR Level'].default_value=.28
    if dye:
        v=m.node_tree.nodes.new('ShaderNodeVertexColor');v.layer_name='RipstopDye';m.node_tree.links.new(v.outputs['Color'],p.inputs['Base Color'])
    return m
def bag(n):
    x,y,z=n;return max(0.,min(1.,(1.37-z)/.45))
shell=fabric('Field shell - washed ochre waxed canvas',(144,95,52),.77,dye=True)
panel=fabric('Reinforced yoke, elbows and hem',(104,71,49),.73,dye=True)
pants=fabric('Water-darkened slate twill',(61,68,67),.53,dye=True)
dark=fabric('Waxy umber double-needle edge tape',(87,73,55),.71)
zipper=fabric('Antique nickel slider',(138,134,121),.33,.68)
knit=fabric('Marled lichen watch cap',(107,117,99),.86,dye=True)
welt=fabric('Damson pocket lining',(64,49,43),.67)
def color(o,fn):
    d=o.data;at=d.color_attributes.new(name='RipstopDye',type='BYTE_COLOR',domain='CORNER');d.color_attributes.active_color=at
    for p in d.polygons:
        for i in p.loop_indices:
            co=d.vertices[d.loops[i].vertex_index].co
            rgb=fn(co,p);at.data[i].color=tuple(lin(min(255,max(0,c))) for c in rgb)+(1,)
def coef(c,k):return [v*k for v in c]
def jacket(co,p):
    x,y,z=co
    # A continuous wet/dry patina across shared vertices, never a hard triangle boundary.
    darker=max(0.,min(1.,(z-1.355+(.027*cos(x*9)))/.14))*max(0.,min(1.,(.135-y)/.11))
    base=tuple(a*(1-.18*darker) for a in (173,133,91))
    wet=max(0.,min(1.,(1.38+.025*cos(21*x)+.018*sin(19*y)-z)/.24))
    wear=.037*cos(48*z+17*x)*sin(21*y+7*x)+.035*sin(11*z-13*y)
    return coef(base,1-.23*wet+wear)
for name in ['WinterTorso','WinterArm_L','WinterArm_R','WinterLeg_L','WinterLeg_R']:
    o=bpy.data.objects[name];d=o.data
    d.materials.clear()
    if 'Leg' in name:
        for p in d.polygons:p.material_index=0
        d.materials.append(pants)
        color(o,lambda c,p:coef((64,72,72),.78+.12*cos(15*c.z)*sin(19*c.x)+.05*cos(36*c.z+18*c.x)))
    else:
        d.materials.append(shell);d.materials.append(panel)
        for v in d.vertices:
            x,y,z=v.co
            if 'Torso' in name:
                t=bag(v.co);v.co.x=x*(1+.08*t);v.co.y=y*(1-.07*t)+.008*t*sin(x*40);v.co.z=z-.065*max(0,(1.10-z)/.21)
            else:
                t=max(0.,min(1.,(1.30-z)/.36))
                # Keep the actual armhole seam intact; taper only cuff and forearm.
                middle=.286*(1 if x>=0 else -1)
                v.co.x=middle+(x-middle)*(1-.105*t);v.co.y=y*(1-.08*t)
        d.update()
        for p in d.polygons:
            x,y,z=p.center
            p.material_index=0
        color(o,jacket)
    o.name=name.replace('Winter','Lee')
# Localized changes alter midface/nasal bridge, jaw/chin and bony brow, keeping eye/lash seating.
# Apply exact same rest displacement to every key, never bake/erase blink or jaw delta.
def sculpt(c):
    x,y,z=c;ax=abs(x)
    w=lambda a,s:exp(-(a/s)**2)
    f=max(0,min(1,(y-.035)/.08))
    jaw=w(z-1.602,.046);cheek=w(z-1.681,.036)*w(ax-.064,.032)*f
    brow=w(z-1.755,.016)*w(ax-.04,.035)*f; nose=w(ax,.021)*w(z-1.694,.037)*f
    return Vector((x*(.17*jaw+.045*cheek),.010*nose+.007*brow+.008*cheek-.003*jaw,-.010*jaw-.003*nose))
for o in [x for x in bpy.context.scene.objects if x.name.startswith('ShadowHead')]:
    orig=o.name; d=o.data
    if orig in ['ShadowHead','ShadowHead_Brows','ShadowHead_Lashes']:
        ks=d.shape_keys; keys=ks.key_blocks if ks else []
        pts=[v.co.copy() for v in (keys[0].data if keys else d.vertices)]
        shift=[sculpt(c) for c in pts]
        if keys:
            for k in keys:
                for v,s in zip(k.data,shift):v.co+=s
            for v,c,s in zip(d.vertices,pts,shift):v.co=c+s
        else:
            for v,s in zip(d.vertices,shift):v.co+=s
    o.name=orig.replace('ShadowHead','LeeFace')
# Custom evening field coat: chest bellows pockets, diagonal lower welt, buttoned collar,
# zip placket; panel vertices inherit the nearest shell skin weights rather than floating.
torso=bpy.data.objects['LeeTorso']
tree=BVHTree.FromPolygons([v.co.copy() for v in torso.data.vertices],[tuple(p.vertices) for p in torso.data.polygons])
kd=KDTree(len(torso.data.vertices))
for v in torso.data.vertices:kd.insert(v.co,v.index)
kd.balance()
def front(x,z):
    p,n,idx,t=tree.ray_cast(Vector((x,.45,z)),Vector((0,-1,0)),.72)
    if p is None:raise ValueError(('panel beyond coat',x,z))
    return p.y
def obj(name,verts,faces,mat,bone=None):
    d=bpy.data.meshes.new(name);d.from_pydata(verts,[],faces);d.materials.append(mat);d.update()
    o=bpy.data.objects.new(name,d);bpy.context.collection.objects.link(o);o.parent=rig
    mod=o.modifiers.new('Lee skinned geometry','ARMATURE');mod.object=rig
    groups={}
    for v in d.vertices:
        ww=[(bone,1)] if bone else [(torso.vertex_groups[g.group].name,g.weight) for g in torso.data.vertices[kd.find(v.co)[1]].groups if g.weight>.0001]
        tot=sum(w for _,w in ww)
        for b,w in ww:
            if b not in groups:groups[b]=o.vertex_groups.new(name=b)
            groups[b].add([v.index],w/tot,'REPLACE')
    for p in d.polygons:p.use_smooth=True
    return o
def grid(name,nu,nv,fn,mat):
    vs=[fn(i/nu,j/nv) for j in range(nv+1) for i in range(nu+1)]
    fs=[(j*(nu+1)+i,j*(nu+1)+i+1,(j+1)*(nu+1)+i+1,(j+1)*(nu+1)+i) for j in range(nv) for i in range(nu)]
    return obj(name,vs,[tuple(reversed(f)) for f in fs],mat)
def chest(sign,kind):
    def f(u,v):
        x=sign*(.056+u*.098)
        if kind=='flap':
            z=1.328+v*.028+.012*abs(2*u-1)+.006*u
            off=.009+.004*(1-v)
        elif kind=='welt':
            x=sign*(.065+.090*u);z=1.06+.065*u+.009*v
            off=.006+.002*sin(v*pi)
        else:
            z=1.214+v*.133+.005*u
            off=.004+.009*sin(u*pi)**.65*sin(v*pi)**.6
        return (x,front(x,z)+off,z)
    return f
for i in [-1,1]:
    defiented='L' if i<0 else 'R'
    for k,m in [('bellows',shell),('flap',panel),('welt',welt)]:
        o=grid('Lee_pocket_'+defiented+'_'+k,8,7,chest(i,k),m)
        if i<0:
            import bmesh
            bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.reverse_faces(bm,faces=list(bm.faces));bm.to_mesh(o.data);bm.free()
        if m in (shell,panel):color(o,lambda c,p:coef((139,94,58) if m==shell else (113,82,57),.88+.06*sin(c.z*25)))
def placket(u,v):
    z=.94+.54*v;x=(u-.5)*.021+.006*sin(6*v)
    return (x,front(x,z)+.006+.002*sin(pi*u),z)
grid('Lee_center_zip_storm_guard',4,35,placket,dark)
def ellipse(name,rings,n,mat,bone,cap=False,hue=None):
    vs=[];fs=[]
    for rx,ry,cy,cz,fl in rings:
        for j in range(n):
            a=2*pi*j/n;k=1+.016*cos(8*a+.2)+fl*.012*cos(32*a)
            vs.append((rx*k*cos(a),cy+ry*k*sin(a),cz+(.0027*cos(2*a+.4)+.003*cos(a))*min(1,rx/.04)))
    for i in range(len(rings)-1):
        for j in range(n):
            k=(j+1)%n;fs.append((i*n+j,i*n+k,(i+1)*n+k,(i+1)*n+j))
    if cap:fs.append(tuple(range((len(rings)-1)*n,len(vs))))
    o=obj(name,vs,fs,mat,bone)
    if hue:color(o,lambda c,p:coef(hue,.95+.05*cos(1200*c.x+73*c.y)+.035*sin(58*c.z)))
    return o
# Stand collar narrows down toward the base of Lee's skull; no fur, service flash or hood.
ellipse('Lee_folded_corduroy_collar',[(.088,.085,.028,1.513,0),(.080,.077,.028,1.546,0),(.074,.073,.028,1.559,0),(.071,.069,.028,1.559,0)],64,dark,'neck')
# Distinct fitted watch cap. Shape follows the tilted brow down around the ears; folded welt and crown seam.
h=bpy.data.objects['LeeFace']
def cap_surface(name,rings,mat,hue):
    o=ellipse(name,rings,128,mat,'head',True,hue)
    for v in o.data.vertices:
        x,y,z=v.co
        a=min(1.,max(0.,(1.857-z)/.106));v.co.z+=a*(.025*max(-1,min(1,(y-.025)/.1))-.010*abs(x/.103))
    # Fit the hat to the individual scalp in the same rest/skin space. Preserve
    # rib relief while keeping the cuff outside both crown and forehead.
    scalp=BVHTree.FromPolygons([v.co.copy() for v in h.data.vertices],[tuple(p.vertices) for p in h.data.polygons])
    for v in o.data.vertices:
        x,y,z=v.co; origin=Vector((0,.027,z));radial=Vector((x,y-.027,0)).normalized(); r=(v.co-origin).length
        hit,_,_,_=scalp.ray_cast(origin+radial*.27,-radial,.27)
        if hit is not None:
            margin=.008 if name.endswith('welt') else .005
            fitted=max(r,(hit-origin).length+margin+.001*cos(32*math.atan2(radial.y,radial.x)))
            v.co=origin+radial*fitted
    o.data.update()
    return o
cap_surface('Lee_watch_cap_wool_crown',[(.096,.105,.025,1.748,1),(.101,.112,.025,1.78,1),(.096,.107,.026,1.808,1),(.079,.093,.027,1.833,1),(.057,.066,.029,1.854,0),(.031,.039,.032,1.867,0),(.003,.004,.035,1.873,0)],knit,(96,111,92))
cap_surface('Lee_watch_cap_rolled_welt',[(.097,.109,.025,1.743,1),(.102,.115,.025,1.746,1),(.103,.115,.026,1.761,1),(.103,.114,.026,1.779,1),(.099,.110,.026,1.784,1)],knit,(123,128,101))
# Disable end cap on the folded band (its upper disk would pass through the crown).
import bmesh
o=bpy.data.objects['Lee_watch_cap_rolled_welt'];bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.delete(bm,geom=[f for f in bm.faces if len(f.verts)>4],context='FACES');bm.to_mesh(o.data);bm.free()
# Original periodic tangent-normal swatch. Scale comes from each piece's actual metric UVs.
# Weave breakup under the headlamp is visible without a large new albedo or another shader.
N=128
yy,xx=np.mgrid[0:N,0:N].astype(float);tau=2*pi
height=.58*np.sin(xx*tau/8)*np.cos(yy*tau/16)+.53*np.sin(yy*tau/8)*np.sin(xx*tau/16)+.11*np.cos((xx+yy)*tau/4)
nx=(np.roll(height,1,1)-np.roll(height,-1,1))*.42;ny=(np.roll(height,1,0)-np.roll(height,-1,0))*.42
z=np.ones_like(nx);l=np.sqrt(nx**2+ny**2+z**2)
pixels=np.stack((.5+.5*nx/l,.5+.5*ny/l,.5+.5/l,np.ones_like(z)),axis=2).astype('f')
im=bpy.data.images.new('Lee_fieldcloth_weave',width=N,height=N,alpha=False);im.colorspace_settings.name='Non-Color'
im.pixels.foreach_set(pixels.ravel())
mapfile=out/'game/assets/lee_fieldcloth_weave.png';mapfile.parent.mkdir(parents=True,exist_ok=True)
im.filepath_raw=str(mapfile);im.file_format='PNG';im.save();im.pack()
for m,st in [(shell,.62),(panel,.65),(knit,.8),(pants,.43),(dark,.42)]:
    nodes=m.node_tree.nodes; tex=nodes.new('ShaderNodeTexImage');tex.image=im
    norm=nodes.new('ShaderNodeNormalMap');norm.inputs['Strength'].default_value=st
    m.node_tree.links.new(tex.outputs['Color'],norm.inputs['Color']);m.node_tree.links.new(norm.outputs['Normal'],nodes.get('Principled BSDF').inputs['Normal'])
for o in bpy.context.scene.objects:
    if o.type!='MESH' or not any(m in {shell,panel,knit,dark,pants} for m in o.data.materials):continue
    mesh=o.data
    if mesh.uv_layers:
        uv=mesh.uv_layers.active
        for item in uv.data:item.uv*=11.
    else:
        uv=mesh.uv_layers.new(name='ClothMetricUV')
        for p in mesh.polygons:
            for j in p.loop_indices:
                c=mesh.vertices[mesh.loops[j].vertex_index].co
                if 'cap' in o.name or 'collar' in o.name:
                    a=math.atan2(c.y-.027,c.x)
                    center=math.atan2(p.center.y-.027,p.center.x)
                    if a-center>pi:a-=2*pi
                    if a-center< -pi:a+=2*pi
                    uv.data[j].uv=(a*.94,c.z*8.6)
                else:uv.data[j].uv=(c.x*10,c.z*10)
for o in bpy.context.scene.objects:
    if o.type=='MESH':
        o.hide_render=False;o.hide_set(False);o.hide_viewport=False
rig.hide_set(False);rig.hide_viewport=False
rig.data.pose_position='REST'
bpy.ops.outliner.orphans_purge(do_recursive=True)
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active=rig
outblend=out/'art_source/OutpostSeven_LeeCarver_Stage25.blend';outglb=out/'game/assets/lee_carver_stage25.glb'
for p in (outblend,outglb):p.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=str(outblend),compress=True)
bpy.ops.export_scene.gltf(filepath=str(outglb),export_format='GLB',use_selection=True,export_skins=True,export_animations=False,export_all_influences=False,export_image_format='AUTO',export_vertex_color='ACTIVE',export_all_vertex_colors=False)
# Remove embedded duplicates from GLB. Reuse identical binary image bytes from game/assets.
raw=outglb.read_bytes();n=struct.unpack_from('<I',raw,12)[0];doc=json.loads(raw[20:20+n]);data=raw[28+n:];views=doc['bufferViews'];removed=set()
lookup={}
for p in sorted((root/'game/assets').glob('character*_textures/*')):
    if p.suffix.lower() in ['.png','.jpg','.jpeg']:
        lookup[hashlib.sha256(p.read_bytes()).digest()]=p.relative_to(root/'game/assets').as_posix()
for img in doc['images']:
    i=img.pop('bufferView');view=views[i];off=view.get('byteOffset',0);b=data[off:off+view['byteLength']];uri=lookup.get(hashlib.sha256(b).digest())
    # Exporter repacks single-channel Principled roughness into G; reuse the original
    # grayscale roughness explicitly (G=R=B), just like the Stage16 runtime shader.
    if not uri and img.get('name','').lower()=='lee_fieldcloth_weave':uri=mapfile.name
    if not uri and img.get('name')=='skin_roughness_1k':uri='character16_textures/skin_roughness_1k.png'
    if not uri:raise RuntimeError('No shared source texture for '+img.get('name','?'))
    img['uri']=uri;img.pop('mimeType',None);removed.add(i)
mapping={};new=[];blob=bytearray()
for i,v in enumerate(views):
    if i in removed:continue
    off=v.get('byteOffset',0);mapping[i]=len(new);new.append(dict(v,byteOffset=len(blob)));blob.extend(data[off:off+v['byteLength']]);blob.extend(bytes((-len(blob))%4))
for a in doc['accessors']:
    if 'bufferView' in a:a['bufferView']=mapping[a['bufferView']]
    for side in a.get('sparse',{}):
        if side in ['indices','values']:
            b=a['sparse'][side];b['bufferView']=mapping[b['bufferView']]
# Godot honors two-sided clothing panels (unlike the volume base, their faces are single layers).
for m in doc['materials']:
    if m['name'] in {shell.name,panel.name,dark.name,welt.name,knit.name}:m['doubleSided']=True
doc['bufferViews']=new;doc['buffers'][0]['byteLength']=len(blob)
j=json.dumps(doc,separators=(',',':'),ensure_ascii=False).encode();j+=b' '*(-len(j)%4)
outglb.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(j)+len(blob))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(blob),b'BIN\x00')+blob)
print('LEE_EXPORT',outglb.stat().st_size,len(doc['meshes']),len(doc['skins'][0]['joints']),[i['uri'] for i in doc['images']])
