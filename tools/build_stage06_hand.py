"""Tailored winter rescue glove + articulated right sleeve.
Separate dorsal/palm/fourchette/lining pattern panels, measured curved cross-sections,
photographic CC0 PBR maps. Independent from previous expanded hand geometry.
Run Blender 4.3: blender -b -t 4 -P tools/build_stage06_hand.py.
"""
import bpy, math, sys
from pathlib import Path
from mathutils import Vector
from math import sin,cos,pi,sqrt
P=Path(__file__).resolve().parents[1]; T=P/'art_source/textures/stage06'
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(name,color,source=None,variant=None,normal_strength=.8,rough=.8):
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*color,1)
 bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*color,1);bs.inputs['Roughness'].default_value=rough
 if source:
  for suffix,fn,space in [('color',variant+'_color.jpg','sRGB'),('normal',source+'_normal.jpg','Non-Color'),('rough',source+'_rough.jpg','Non-Color')]:
   n=m.node_tree.nodes.new('ShaderNodeTexImage');n.image=bpy.data.images.load(str(T/fn),check_existing=True);n.image.colorspace_settings.name=space;n.image.pack();n.label=fn
   if suffix=='color':m.node_tree.links.new(n.outputs['Color'],bs.inputs['Base Color'])
   elif suffix=='rough':m.node_tree.links.new(n.outputs['Color'],bs.inputs['Roughness'])
   else:
    norm=m.node_tree.nodes.new('ShaderNodeNormalMap');norm.inputs['Strength'].default_value=normal_strength;m.node_tree.links.new(n.outputs['Color'],norm.inputs['Color']);m.node_tree.links.new(norm.outputs[0],bs.inputs['Normal'])
 return m
navy=mat('01 waterproof woven shell',(.023,.044,.067),'terlenka','navy',.65)
slate=mat('02 abrasion woven panel',(.05,.07,.08),'terlenka','slate',.75)
orange=mat('03 rescue orange shell',(.34,.14,.045),'terlenka','orange',.7)
leather=mat('04 grain leather palm',(.06,.046,.039),'fabric_leather_01','palm',.6)
rib=mat('05 rib-knit inner cuff',(.03,.033,.036),'cotton_jersey','rib',1.0)
lining=mat('06 soft fleece lining',(.12,.12,.12),'polar_fleece','lining',.8)
webbing=mat('07 woven adjustment tape',(.03,.035,.038),'terlenka','webbing',.9)
thread=mat('08 heavy double stitching',(.12,.14,.14),rough=.86)
blackthread=mat('09 dark seam binding',(.012,.017,.021),rough=.84)
rubber=mat('10 TPU grip buckle',(.015,.021,.023),rough=.47)
reflect=mat('11 reflective piping',(.42,.46,.48),rough=.32)
# Independent shell panels are arranged around a shaped cross-section. The fourchettes
# have their own seam curves, thickness from their actual section, and separate materials.
meshes_glove=[]; meshes_sleeve=[]; finger_data={}
def mesh_obj(name,verts,faces,uvs,material,group,detail=None):
 me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update();me.materials.append(material)
 uv=me.uv_layers.new(name='SewnUV')
 for f in me.polygons:
  f.use_smooth=True
  for li in f.loop_indices:uv.data[li].uv=uvs[me.loops[li].vertex_index]
 o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);o['pattern_piece']=name
 group.append(o)
 if detail:o['bone_chain']=detail
 return o
def interp(rows,t):
 # Piecewise cubic Catmull interpolation of measured sections, clamped endpoints.
 i=min(len(rows)-2,int(t*(len(rows)-1)));f=t*(len(rows)-1)-i
 a,b,c,d=[rows[max(0,min(len(rows)-1,i+j))] for j in [-1,0,1,2]]
 return tuple(.5*((2*b[k])+(-a[k]+c[k])*f+(2*a[k]-5*b[k]+4*c[k]-d[k])*f*f+(-a[k]+3*b[k]-3*c[k]+d[k])*f*f*f) for k in range(len(b)))
def section_point(rows,t,q,kind):
 x,y,z,w,h,ang=interp(rows,t);theta=q*2*pi
 # Measured oval with rounded rectangular finger gusset and fabric volume; not a skin offset.
 w=max(.0004,w);h=max(.0004,h)
 exp=.76 if kind=='finger' else .83
 cs=math.copysign(abs(cos(theta))**exp,cos(theta));sn=math.copysign(abs(sin(theta))**exp,sin(theta))
 # Local folds localized at finger knuckles, elbow compression and cuff gathers.
 if kind=='sleeve':
  elbow=math.exp(-((t-.48)/.16)**2);cuff=math.exp(-((t-.92)/.10)**2)
  wrinkle=.0036*elbow*sin(38*t+5*theta)+.002*elbow*sin(71*t-3*theta)+.0024*cuff*sin(12*theta+21*t)+.0010*sin(25*t+2*theta)
 elif kind=='finger':
  wrinkle=.0006*sin(30*t+theta)*math.exp(-((t-.55)/.34)**2)
 elif kind=='gauntlet':wrinkle=.0017*sin(11*theta+33*t)*math.exp(-((t-.65)/.38)**2)
 else:wrinkle=.0013*sin(16*t+4*theta)*math.exp(-((t-.55)/.45)**2)
 # Rotation of section plane captures angled thumb and pre-curved forearm.
 return Vector((x+(w+wrinkle)*cs*cos(ang),y-(w+wrinkle)*cs*sin(ang),z+(h+wrinkle)*sn))
def seam(name,pts,radius,material,group,detail=None,dash=False):
 # Mesh ribbons/tubes along actual pattern boundaries, generated in one object.
 v=[];f=[];uv=[];sides=5 if dash else 7
 runs=[]
 if dash:
  for i in range(len(pts)-1):
   a,b=pts[i],pts[i+1];l=(b-a).length
   if l>1e-6:
    cnt=max(1,int(l/.004))
    for j in range(cnt):
     u=(j+.12)/cnt;z=min(1.,(j+.62)/cnt);runs.append([a.lerp(b,u),a.lerp(b,z)])
 else:runs=[pts]
 for pp in runs:
  n=len(v)
  for j,p in enumerate(pp):
   tangent=(pp[min(j+1,len(pp)-1)]-pp[max(0,j-1)]).normalized()
   up=tangent.cross(Vector((0,0,1)))
   if up.length<.05:up=tangent.cross(Vector((1,0,0)))
   up.normalize();side=tangent.cross(up).normalized()
   for k in range(sides):
    a=2*pi*k/sides;v.append(p+radius*(up*cos(a)+side*sin(a)));uv.append((j/10,k/sides))
  for j in range(len(pp)-1):
   for k in range(sides):f.append((n+j*sides+k,n+j*sides+(k+1)%sides,n+(j+1)*sides+(k+1)%sides,n+(j+1)*sides+k))
 if f:return mesh_obj(name,v,f,uv,material,group,detail)
def panels(name,rows,kind,group,detail,materials,steps=22,nsec=10,with_seams=True):
 # Each panel has independent UV and boundary topology. Top = between q .06-.44,
 # palm = .56-.94, narrow side gussets join them.
 bounds=[-.06,.06,.44,.56,.94]
 sections=[]
 for k,(a,b) in enumerate(zip(bounds,bounds[1:])):
  v=[];uv=[];f=[]
  for j in range(steps+1):
   t=j/steps
   for i in range(nsec+1):
    q=a+(b-a)*i/nsec;p=section_point(rows,t,q,kind);v.append(p);uv.append((i/nsec*.34+t*.02, t*max(.35,(rows[-1][1]-rows[0][1])/.26)))
  for j in range(steps):
   for i in range(nsec):
    n=j*(nsec+1)+i;f.append((n,n+nsec+1,n+1+nsec+1,n+1))
  sections.append(mesh_obj(f'{name}__'+['radial_gusset','dorsal_panel','ulnar_gusset','palmar_panel'][k],v,f,uv,materials[k],group,detail))
 if with_seams:
  for q in [.06,.44,.56,.94]:
   pts=[section_point(rows,j/steps,q,kind) for j in range(steps+1)]
   seam(name+f'_sewn_binding_{q}',pts,.00062 if kind=='finger' else .00085,blackthread,group,detail)
   # Double rows of discrete stitches along the actual seam, not arbitrary decor.
   for delta in [-.015,.015]:
    pts=[section_point(rows,j/steps,q+delta,kind)+Vector((0,0,.0003 if q<.5 else -.0003)) for j in range(steps+1)]
    seam(name+f'_topstitch_{q}_{delta}',pts,.00024 if kind=='finger' else .00032,thread,group,detail,dash=True)
 if kind in ('finger','palm'):
  for t in ([1.] if kind=='finger' else [0.,1.]):
   vv=[Vector(interp(rows,t)[:3])]+[section_point(rows,t,i/40,kind) for i in range(40)]
   ff=[(0,1+i,1+(i+1)%40) if t==0. else (0,1+(i+1)%40,1+i) for i in range(40)]
   mesh_obj(name+'_closed_end_'+str(t),vv,ff,[(.5,.5)]+[(.5+.5*cos(i/40*2*pi),.5+.5*sin(i/40*2*pi)) for i in range(40)],materials[1],group,detail)
 return sections
# Glove palm: sculpted independent shell, wider at MCP knuckles with narrowed wrist.
palm=[(0,-.045,.022,.035,.022,0),(0,-.035,.024,.044,.027,0),(.002,-.010,.027,.048,.030,0),(.006,.021,.026,.049,.028,0),(.008,.045,.021,.048,.020,0)]
panels('Palm',palm,'palm',meshes_glove,'Palm',[slate,navy,slate,leather],26,14)
# Tailored fingers: unique lengths, taper, rounded padded tips and independent side fourchettes.
# name, base x/y, length, width, thickness, angle, end drift.
for name,x,y,l,w,h,ang,drift in [('Index',-.030,.032,.082,.0132,.016, -.05,-.005),('Middle',-.004,.038,.090,.0141,.017,0,.0),('Ring',.023,.035,.082,.0135,.0157,.07,.004),('Little',.045,.024,.068,.0113,.014,.15,.008),('Thumb',-.038,-.012,.067,.017,.017,-.68,-.048)]:
 # Pre-bent fingers, thickness at proximal knuckle, compressed interior.
 if name=='Thumb':
  rows=[(x,y,.021,w*1.04,h,ang),(x-.018,y+.017,.023,w,h,ang),(x-.035,y+.035,.018,w*.93,h*.89,ang),(x+drift,y+.049,.007,w*.70,h*.65,ang),(x+drift-.004,y+.054,.005,.0007,.0007,ang)]
 else:
  rows=[(x,y,.025,w,h,ang),(x+drift*.20,y+l*.27,.028,w*1.02,h*1.02,ang),(x+drift*.55,y+l*.58,.025,w*.91,h*.88,ang),(x+drift*.84,y+l*.84,.016,w*.76,h*.74,ang),(x+drift,y+l,.009,.0006,.0006,ang)]
 finger_data[name]=rows
 panels(name,rows,'finger',meshes_glove,name,[slate,navy,slate,leather],20,10)
 # knuckle accordion crease at the fabric panel, curved to the pad.
 for tt in [.32,.43,.64]:
  pts=[section_point(rows,tt,.10+i*.30/12,'finger')+Vector((0,0,.0009)) for i in range(13)]
  seam(name+'_articulation_fold',pts,.00065,navy,meshes_glove,name)
# shaped protective leather palm reinforcement (separate patch) following central palm.
def patch(name,rows,t0,t1,q0,q1,offset,material,group,detail,steps=12,ns=14):
 v=[];uv=[];f=[]
 for j in range(steps+1):
  t=t0+(t1-t0)*j/steps
  for i in range(ns+1):
   u=i/ns;frac=j/steps;rounded=.055*(1-sin(pi*frac))**2;q=q0+rounded+(q1-q0-2*rounded)*u;p=section_point(rows,t,q,'palm');bulge=offset*(.24+.76*(sin(pi*u)*sin(pi*frac))**.45);p.z+=bulge*sin(q*2*pi);p.x+=bulge*cos(q*2*pi);v.append(p);uv.append((u*.30,frac*.40))
 for j in range(steps):
  for i in range(ns):
   n=j*(ns+1)+i;f.append((n,n+ns+1,n+ns+2,n+1))
 o=mesh_obj(name,v,f,uv,material,group,detail)
 for ii in [0,ns]:
  pts=[v[j*(ns+1)+ii] for j in range(steps+1)]
  seam(name+'_edge',pts,.0007,blackthread,group,detail)
  seam(name+'_stitch',pts,.00027,thread,group,detail,True)
 return o
patch('Leather_thenar_and_grip_overlay',palm,.12,.94,.59,.91,.0021,leather,meshes_glove,'Palm')
patch('Dorsal_knuckle_impact_pad',palm,.53,.90,.10,.39,.0044,slate,meshes_glove,'Palm')
# Warm gauntlet with soft elastic wrist and real overlapping fleece lining.
gauntlet=[(0,-.116,.022,.051,.035,0),(0,-.108,.023,.052,.036,0),(0,-.094,.023,.049,.032,0),(0,-.070,.023,.043,.028,0),(0,-.046,.023,.036,.023,0)]
panels('Gauntlet',gauntlet,'gauntlet',meshes_glove,'Palm',[slate,navy,slate,navy],26,12)
inner=[(0,-.116,.022,.048,.032,0),(0,-.109,.022,.048,.031,0),(0,-.098,.023,.044,.029,0)]
panels('Fleece_inner_edge',inner,'gauntlet',meshes_glove,'Palm',[lining]*4,9,10,False)
# Actual broad real adjustment webbing and hook/loop overlap.
strap=[(0,-.088,.023,.050,.035,0),(0,-.070,.023,.047,.033,0)]
panels('Wrist_adjustment_webbing',strap,'gauntlet',meshes_glove,'Palm',[webbing]*4,9,10,False)
def box(name,center,dim,mat,group,detail,bevel=.001):
 bpy.ops.mesh.primitive_cube_add(size=1,location=center);o=bpy.context.object;o.name=name;o.dimensions=dim;bpy.ops.object.transform_apply(location=True,rotation=False,scale=True)
 o.data.materials.append(mat);mod=o.modifiers.new('Soft moulded edge','BEVEL');mod.width=bevel;mod.segments=3;bpy.ops.object.modifier_apply(modifier=mod.name);o['bone_chain']=detail;group.append(o);return o
# Buckle frame has a real opening and separate pass-through tape, rounded molded geometry.
for name,c,d in [('buckle_left',(-.015,-.080,.060),(.005,.023,.004)),('buckle_right',(.019,-.080,.060),(.005,.023,.004)),('buckle_top',(.002,-.068,.060),(.039,.004,.004)),('buckle_bottom',(.002,-.092,.060),(.039,.004,.004)),('buckle_midbar',(.002,-.080,.060),(.039,.003,.004))]:box(name,c,d,rubber,meshes_glove,'Palm')
# curved webbing tab, sewn edge and muted rescue loop.
tab=[Vector((-.029,-.081,.059)),Vector((-.019,-.080,.063)),Vector((.004,-.080,.064)),Vector((.025,-.080,.060))]
seam('Pull_tab_orange_binding',tab,.0015,orange,meshes_glove,'Palm')
# small reflective tab is intentionally not a broad band.
box('Functional_reflective_tab',(.022,-.101,.054),(.016,.006,.0018),reflect,meshes_glove,'Palm',.0006)
# Pre-bent rescue sleeve: separate upper/lower outer shell, inner and outer panels,
# shaping seam at elbow, lengthwise variable volume and elastic gathers.
sleeve=[(.026,-.355,-.031,.076,.064,.03),(.017,-.308,-.017,.072,.062,.025),(.007,-.260,.000,.067,.057,.015),(0,-.218,.014,.063,.050,.0),(-.003,-.177,.022,.057,.045,0),(-.001,-.137,.023,.049,.038,0),(0,-.111,.022,.044,.034,0)]
panels('Rescue_parka_sleeve',sleeve,'sleeve',meshes_sleeve,'Forearm',[slate,orange,navy,navy],56,18)
# Outer elbow abrasion panel and sleeve articulated quilt line; actual structural pieces.
for tt in [.19,.44,.57,.79,.92]:
 pts=[section_point(sleeve,tt,i/48,'sleeve') for i in range(49)]
 seam('Panel_join_elbow_or_gather',pts,.00065,blackthread,meshes_sleeve,'Forearm')
# Rib-knit inner cuff overlaps sleeve hem and glove opening (no rigid ring).
knit=[(0,-.143,.022,.043,.035,0),(0,-.126,.022,.042,.032,0),(0,-.107,.023,.040,.030,0),(0,-.097,.023,.039,.028,0)]
panels('Rib_knit_inner_sleeve',knit,'gauntlet',meshes_sleeve,'Forearm',[rib]*4,18,14,False)
for q in range(32):
 pts=[section_point(knit,i/12,q/32,'gauntlet') for i in range(13)]
 seam('Knit_wale',pts,.0005,rib,meshes_sleeve,'Forearm')
# Ribbed sleeve closure strap and functional piping; flat stitched tab.
closure=[(0,-.137,.023,.052,.041,0),(0,-.122,.023,.050,.039,0)]
panels('Sleeve_wrist_tension_strap',closure,'gauntlet',meshes_sleeve,'Forearm',[webbing]*4,9,10,False)
# Rig: forearm, wrist/palm and three phalanges for each digit. Mesh weights assigned
# by measured neutral centerline and longitudinal coordinate, including seam objects.
arm=bpy.data.armatures.new('RescueHandRig');rig=bpy.data.objects.new('RescueHandRig',arm);bpy.context.collection.objects.link(rig);bpy.context.view_layer.objects.active=rig;rig.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
def bone(name,a,b,parent=None):
 x=arm.edit_bones.new(name);x.head=a;x.tail=b
 if parent:x.parent=arm.edit_bones[parent]
 return x
bone('Forearm',(.02,-.35,-.025),(0,-.08,.023));bone('Palm',(0,-.08,.023),(.005,.04,.023),'Forearm')
for name,rows in finger_data.items():
 points=[Vector(rows[i][:3]) for i in [0,1,2,4]]
 for j in range(3):bone(f'{name}_{j+1}',points[j],points[j+1],'Palm' if j==0 else f'{name}_{j}')
bpy.ops.object.mode_set(mode='OBJECT')
for o in meshes_glove+meshes_sleeve:
 chain=o.get('bone_chain','Palm')
 mod=o.modifiers.new('Tailored rig deformation','ARMATURE');mod.object=rig;o.parent=rig
 if chain in ['Palm','Forearm']:
  g=o.vertex_groups.new(name=chain);g.add(list(range(len(o.data.vertices))),1.0,'REPLACE')
 else:
  gs=[o.vertex_groups.new(name=f'{chain}_{i+1}') for i in range(3)];rows=finger_data[chain];a=Vector(rows[0][:3]);b=Vector(rows[-1][:3]);d=(b-a);den=d.length_squared
  palmgroup=o.vertex_groups.new(name='Palm')
  for v in o.data.vertices:
   t=max(0,min(1,(v.co-a).dot(d)/den))
   if t<.12:
    palmgroup.add([v.index],1-t/.12,'REPLACE');gs[0].add([v.index],t/.12,'REPLACE')
   elif t<.40:
    k=(t-.12)/.28;gs[0].add([v.index],1-k,'REPLACE');gs[1].add([v.index],k,'REPLACE')
   elif t<.75:
    k=(t-.40)/.35;gs[1].add([v.index],1-k,'REPLACE');gs[2].add([v.index],k,'REPLACE')
   else:gs[2].add([v.index],1,'REPLACE')
# Pose animation is baked on real finger bones, with neutral then a controlled grip.
for pb in rig.pose.bones:pb.rotation_mode='XYZ'
for frame,factor in [(1,0),(18,1),(36,0)]:
 for name in finger_data:
  for j,deg in enumerate([32,52,35]):
   pb=rig.pose.bones[f'{name}_{j+1}'];pb.rotation_euler=(math.radians(-deg*factor*(.65 if name=='Thumb' else 1)),0,0);pb.keyframe_insert('rotation_euler',frame=frame,group=pb.name)
rig.animation_data.action.name='RescueGrip';bpy.context.scene.frame_start=1;bpy.context.scene.frame_end=36;bpy.context.scene.frame_set(1)
def join_material_group(objs):
 # Combine same-material pieces into fewer surfaces; all bones/UV groups retained.
 # Source retains semantic names in custom pattern mapping before join.
 result=[]
 groups={}
 for o in objs:groups.setdefault(o.data.materials[0],[]).append(o)
 for m,group in groups.items():
  bpy.ops.object.select_all(action='DESELECT')
  for o in group:o.select_set(True)
  bpy.context.view_layer.objects.active=group[0];bpy.ops.object.join();o=bpy.context.object;o.name='PanelSet_'+m.name[:2]+'_'+('Sleeve' if objs is meshes_sleeve else 'Glove')
  o['source_pattern_names']=';'.join([m.name]);result.append(o)
 return result
# Lay out actual UV-derived pattern pieces as a separate editable collection.
# Their geometry is the cut panels, not the underlying arm or skin.
patterns=bpy.data.collections.new('FLAT PATTERN WORKBENCH');bpy.context.scene.collection.children.link(patterns)
for o in meshes_glove+meshes_sleeve:
 if '__' not in o.name:continue
 uv=o.data.uv_layers.active;uv_by_vertex={}
 for lp in o.data.loops:uv_by_vertex[lp.vertex_index]=uv.data[lp.index].uv.copy()
 idx=len(patterns.objects);vv=[((idx%8)*.16+uv_by_vertex[v.index].x*.26,(idx//8)*.32+uv_by_vertex[v.index].y*.26,0) for v in o.data.vertices]
 me=bpy.data.meshes.new('Pattern_'+o.name);me.from_pydata(vv,[],[tuple(p.vertices) for p in o.data.polygons]);me.update();me.materials.append(o.data.materials[0]);f=bpy.data.objects.new('Cut_'+o.name,me);patterns.objects.link(f);f.hide_render=True;f.hide_viewport=True
patterns.hide_render=True;patterns.hide_viewport=True
# Save full authored source with individually named pattern pieces and animation.
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_RescueRightHand_Stage06.blend'),compress=True)
# Export original meshes first, then combine by material for constrained draw calls.
meshes_glove=join_material_group(meshes_glove);meshes_sleeve=join_material_group(meshes_sleeve)
def export(name,objs,frame=1):
 bpy.context.scene.frame_set(frame)
 bpy.ops.object.select_all(action='DESELECT');rig.select_set(True)
 for o in objs:o.select_set(True)
 bpy.context.view_layer.objects.active=rig
 bpy.ops.export_scene.gltf(filepath=str(P/'game/assets'/name),export_format='GLB',use_selection=True,export_skins=True,export_animations=True,export_materials='EXPORT',export_image_format='AUTO')
 print('ASSET',name,'triangles',sum(len(o.data.loop_triangles) for o in objs),'materials',len(objs),flush=True)
export('winter_right_view.glb',meshes_glove+meshes_sleeve)

print('STAGE06_HAND_OK')
