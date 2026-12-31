"""Rebuild the stationary thermal surround without remodeling the interactive door.
Run from an OutpostSeven source tree with: blender -b -P tools/build_stage24_entry_frame.py
Inputs are the measured original cabin opening and leaf, in Godot metres.
"""
from pathlib import Path
import math
import bpy

P=Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0

def mat(name, rgb, rough, metallic=0.):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*rgb,1)
    m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=m.diffuse_color
    p.inputs['Roughness'].default_value=rough
    p.inputs['Metallic'].default_value=metallic
    return m

# These first two slots reuse the original cabin's actual PBR materials at runtime;
# no duplicate board textures need to be distributed or loaded.
wood=mat('Matching pine liner',(.40,.27,.15),.75)
siding=mat('Matching charcoal liner',(.05,.055,.06),.76)
rubber=mat('Closed-cell weatherstrip',(.013,.016,.018),.86)
metal=mat('Anodized rain deflector',(.063,.072,.077),.39,.62)

def piece(name, x, y, z, m, radius=.0015):
    """Min/max coordinates in the game's X, up, Z basis; keep true metre-scale UVs."""
    X,Y,Z=[(a+b)/2 for a,b in (x,y,z)]
    bpy.ops.mesh.primitive_cube_add(size=1,location=(X,-Z,Y))
    ob=bpy.context.object; ob.name=name
    ob.dimensions=(x[1]-x[0],z[1]-z[0],y[1]-y[0])
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.data.materials.append(m)
    uv=ob.data.uv_layers.active
    vertical=y[1]-y[0] > z[1]-z[0]
    for f in ob.data.polygons:
        n=f.normal
        for li in f.loop_indices:
            p=ob.data.vertices[ob.data.loops[li].vertex_index].co
            if abs(n.x)>.6:
                gr,ac=(p.z+Y,-p.y+Z) if vertical else (-p.y+Z,p.z+Y)
            elif abs(n.y)>.6:
                gr,ac=(p.z+Y,p.x+X)
            else:
                gr,ac=(-p.y+Z,p.x+X)
            uv.data[li].uv=(ac/.42,gr/1.6)
    mod=ob.modifiers.new('Machined edges','BEVEL');mod.width=radius;mod.segments=2
    bpy.ops.object.modifier_apply(modifier=mod.name)
    mod=ob.modifiers.new('Flat joinery normals','WEIGHTED_NORMAL');mod.keep_sharp=True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return ob

# Original fixed wall opening z .060..1.140, lintel underside 2.265.
# Closed leaf (incl. original bevel) z .065..1.085, top 2.081.
# The stop sits BEHIND the leaf (toward the porch, +X); it does not enter the swing.
piece('Structural insulated head extension',(4.070,4.251),(2.085,2.268),(.057,1.144),siding)
piece('Latch lining against wall',(4.070,4.251),(.000,2.085),(1.089,1.143),siding)
piece('Clear-finished spruce header casing',(4.052,4.071),(2.085,2.277),(.012,1.178),wood,.002)
# Finish the original *solid* dark structural lintel on its indoor face. The
# neighboring wall is spruce lining (not exposed black exterior siding).
z0=.060
for i in range(7):
    lo=z0+1.080*i/7
    hi=z0+1.080*(i+1)/7
    piece('Upper interior tongue and groove %02d' % i,(4.068,4.081),
          (2.276,2.638),(lo+.0012,hi-.0012),wood)
piece('Interior architrave - hinge',(4.052,4.070),(.000,2.085),(.012,.036),wood)
piece('Interior architrave - latch',(4.052,4.071),(.000,2.085),(1.089,1.178),wood,.002)
# Raised exterior stop/rebate overlaps the closed leaf on three edges.
piece('Upper rebated door stop',(4.143,4.197),(2.0675,2.085),(.052,1.100),siding)
piece('Hinge side door stop',(4.145,4.197),(.000,2.0675),(.052,.077),siding)
piece('Strike side door stop',(4.143,4.197),(.000,2.0675),(1.074,1.101),siding)
piece('Head EPDM seal',(4.132,4.145),(2.070,2.081),(.068,1.083),rubber,.0018)
piece('Strike EPDM seal',(4.132,4.145),(.000,2.070),(1.075,1.083),rubber,.0018)
piece('Hinge EPDM seal',(4.132,4.145),(.000,2.070),(.068,.076),rubber,.0018)
# Folded drip metal just above the opening, clear of the original porch lamp.
piece('Weather cap vertical leg',(4.251,4.257),(2.087,2.118),(.040,1.157),metal)
piece('Weather cap outward nose',(4.252,4.285),(2.087,2.092),(.040,1.157),metal,.001)
piece('Folded drip lip',(4.281,4.286),(2.077,2.092),(.040,1.157),metal,.001)

bpy.ops.wm.save_as_mainfile(filepath=str(P/'art_source/OutpostSeven_Stage24_EntryFrame.blend'),compress=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.join()
ob=bpy.context.object; ob.name='Fixed entry joinery'
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bpy.ops.export_scene.gltf(filepath=str(P/'game/assets/stage24_entry_frame.glb'),
    export_format='GLB',export_yup=True,use_selection=True,export_materials='EXPORT',
    export_cameras=False,export_lights=False)
print('STAGE24_ENTRY_FRAME_AUTHORED',len(ob.data.vertices),len(ob.data.polygons))
