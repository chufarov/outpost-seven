"""Update an editable COPY of Stage15 Blender master, preserving all rig/mesh/action data."""
import bpy,sys
from pathlib import Path
P=Path(__file__).resolve().parents[1]
A=P/'art_source/textures/stage16'
args=sys.argv[sys.argv.index('--')+1:]
out=Path(args[0]);skin=bpy.data.materials.get("Nathan skin 34");hair=bpy.data.materials.get("ShadowHead_Hair")
if skin is None:raise RuntimeError('No Nathan skin material')
def load(name,noncolor=False):
 im=bpy.data.images.load(str(A/name),check_existing=True)
 if noncolor:im.colorspace_settings.name='Non-Color'
 im.pack();return im
nt=skin.node_tree;bs=nt.nodes.get('Principled BSDF')
old_base=bs.inputs['Base Color'].links[0].from_node;old_base.image=load('skin_albedo_2k.jpg')
normal=bs.inputs['Normal'].links[0].from_node;normal.inputs['Color'].links[0].from_node.image=load('skin_normal_1k.png',True);normal.inputs['Strength'].default_value=.85
tex=nt.nodes.new('ShaderNodeTexImage');tex.label='Stage16 physical roughness';tex.image=load('skin_roughness_1k.png',True);tex.location=(-570,-360)
sep=nt.nodes.new('ShaderNodeSeparateColor');sep.location=(-290,-360);nt.links.new(tex.outputs['Color'],sep.inputs['Color']);nt.links.new(sep.outputs['Green'],bs.inputs['Roughness'])
if hair:
 nt=hair.node_tree;bs=nt.nodes.get('Principled BSDF');src=bs.inputs['Base Color'].links[0].from_socket
 mix=nt.nodes.new('ShaderNodeMixRGB');mix.blend_type='MULTIPLY';mix.inputs[0].default_value=1.;mix.inputs[2].default_value=(.80,.75,.70,1);mix.location=(-120,120);nt.links.new(src,mix.inputs[1]);nt.links.new(mix.outputs[0],bs.inputs['Base Color']);bs.inputs['Roughness'].default_value=.82;bs.inputs['Specular IOR Level'].default_value=.30
bpy.ops.wm.save_as_mainfile(filepath=str(out))
print('STAGE16_BLEND_UPDATED',out)
