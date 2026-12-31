"""Original left/right mirrored expedition boot + compacted ski/tread imprint meshes.
The source is authored geometry (no external texture or audio); surface profile is
a few millimetres high, edges fade by vertex alpha, not opaque rectangles.
"""
import bpy, math
from pathlib import Path
P=Path(__file__).resolve().parents[1]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
material=bpy.data.materials.new('Imprint vertex colors');material.use_nodes=True
nodes=material.node_tree.nodes; bsdf=nodes.get('Principled BSDF');bsdf.inputs['Roughness'].default_value=.92
col=nodes.new('ShaderNodeVertexColor');col.layer_name='Imprint';material.node_tree.links.new(col.outputs['Color'],bsdf.inputs['Base Color'])
material.node_tree.links.new(col.outputs['Alpha'],bsdf.inputs['Alpha'])
material.surface_render_method='DITHERED'
DARK=(.31,.39,.47,.74); MID=(.44,.52,.62,.65); LIP=(.79,.85,.91,.66); EDGE=(.67,.74,.82,0.)
class Shape:
 def __init__(self):self.v=[];self.f=[];self.c=[]
 def vertex(self,x,y,z,c):self.v.append((x,y,z));self.c.append(c);return len(self.v)-1
 def poly(self,coords,color,z=.005):self.f.append(tuple(self.vertex(x,y,z,color) for x,y in coords))
 def ring(self,outline,sections):
  rings=[]
  for sx,sy,z,c in sections:rings.append([self.vertex(x*sx,y*sy,z,c) for x,y in outline])
  self.f.append(tuple(reversed(rings[0])))
  for a,b in zip(rings,rings[1:]):
   for j in range(len(outline)):
    k=(j+1)%len(outline);self.f.append((a[j],a[k],b[k],b[j]))
 def grid(self,xs,ys,profile):
  idx=[[self.vertex(x,y,*profile(x,y)) for x in xs] for y in ys]
  for j in range(len(ys)-1):
   for i in range(len(xs)-1):self.f.append((idx[j][i],idx[j+1][i],idx[j+1][i+1],idx[j][i+1]))
 def make(self,name):
  m=bpy.data.meshes.new(name);m.from_pydata(self.v,[],self.f);m.update()
  # Make all surfaces face outward/up; slope faces get a valid normal.
  for p in m.polygons:
   if p.normal.z<0:p.flip()
  ca=m.color_attributes.new(name='Imprint',type='FLOAT_COLOR',domain='POINT')
  for i,c in enumerate(self.c):ca.data[i].color=c
  m.color_attributes.active_color=ca
  m.materials.append(material)
  o=bpy.data.objects.new(name,m);bpy.context.collection.objects.link(o);o.select_set(True)
  return o
# Godot forward is +Z, Blender forward is -Y. Curved asymmetric instep.
boot=Shape()
outline=[(-.038,-.163),(-.061,-.133),(-.062,-.074),(-.047,-.019),(-.040,.038),(-.050,.092),(-.047,.138),(-.025,.156),(.033,.154),(.052,.126),(.055,.078),(.053,.020),(.062,-.035),(.064,-.096),(.052,-.140),(.021,-.163)]
boot.ring(outline,[(.88,.94,.001,MID),(1,1,.002,DARK),(1.075,1.025,.008,LIP),(1.17,1.065,.001,EDGE)])
for y in [-.132,-.104,-.076,-.049,.056,.084,.112,.137]:
 width=.038 if y<0 else .035
 for side in [-1,1]:
  # Chevron direction differs on medial/lateral side; mirrored for opposite foot.
  x0=side*.013;x1=side*width
  bias=side*.004
  boot.poly([(x0,y-.007+bias),(x1,y-.001),(x1,y+.009),(x0,y+.004+bias)],DARK,.004)
for y in [-.018,.01,.038]:boot.poly([(-.018,y-.004),(.024,y-.006),(.026,y+.005),(-.021,y+.008)],DARK,.004)
boot.make('BootImprint')
ski=Shape()
xs=[-.083,-.067,-.051,-.041,-.015,.015,.041,.051,.067,.083]
ys=[-.52,-.43,-.26,0,.26,.43,.52]
def ski_profile(x,y):
 a=abs(x);end=max(0.,min(1.,(.52-abs(y))/.09));width=max(0.,min(1.,(.083-a)/.015))
 if a>=.051:c=(.9,.94,.97,.82);z=.008
 elif a>=.041:c=(.32,.40,.49,.82);z=.002
 else:c=(.22,.29,.38,.90);z=.001
 return z,(c[0],c[1],c[2],c[3]*end*width)
ski.grid(xs,ys,ski_profile);ski.make('SkiImprint')
track=Shape()
xs=[-.272,-.254,-.224,-.215,-.16,-.075,0,.075,.16,.215,.224,.254,.272]
ys=[-.52,-.43,-.26,0,.26,.43,.52]
def tread_profile(x,y):
 a=abs(x);end=max(0.,min(1.,(.52-abs(y))/.09));edge=max(0.,min(1.,(.272-a)/.018))
 c=LIP if a>=.224 else MID
 return (.007 if a>=.224 else .001),(c[0],c[1],c[2],c[3]*end*edge)
track.grid(xs,ys,tread_profile)
for y in [-.39,-.26,-.13,0,.13,.26,.39]:
 for side in [-1,1]:
  sx=side*.022;ex=side*.205
  track.poly([(sx,y-.022),(ex,y-.009),(ex,y+.032),(sx,y+.019)],(.24,.32,.41,.68),.004)
track.make('BeltImprint')
bpy.ops.export_scene.gltf(filepath=str(P/'game/assets/stage19_snow_imprints.glb'),export_format='GLB',use_selection=True)
bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_Stage19_SnowImprints.blend'),compress=True)
