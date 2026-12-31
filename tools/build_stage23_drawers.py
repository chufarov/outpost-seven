"""Build the six functional kitchen drawers from the released stage-23 fixtures.
blender -b -t 2 -P tools/build_stage23_drawers.py
Dimensions in metres. In Godot, anchor each shared drawer at (XS[i], .61, -1.60)
and animate an additional (0, 0, .34). No original source or mesh is overwritten.
"""
from pathlib import Path
import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
ASSET = ROOT / 'game/assets'
ART = ROOT / 'art_source'
XS = (.35, 1.02, 1.69, 2.36, 3.03, 3.70)
bpy.ops.wm.open_mainfile(filepath=str(ART / 'OutpostSeven_Stage23_CabinFixtures.blend'))
scene = bpy.context.scene
fixed = bpy.data.collections['INT_01_static_furniture']
pine = bpy.data.materials['Pine panels']
hardware = bpy.data.materials['Powder coated black']
steel = bpy.data.materials.new('Kitchen runners | brushed zinc')
steel.use_nodes = True
b = steel.node_tree.nodes.get('Principled BSDF')
for k, v in [('Base Color', (.34, .35, .36, 1)), ('Metallic', .68), ('Roughness', .43)]:
    b.inputs[k].default_value = v

def pt(x, y, z):
    """Godot to Blender coordinates."""
    return Vector((x, -z, y))

def cuboid(coll, label, center, size, material, edge=.0015):
    x, y, z = size
    bpy.ops.mesh.primitive_cube_add(size=1, location=pt(*center))
    ob = bpy.context.object
    ob.name = label
    ob.dimensions = (x, z, y)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    for old in list(ob.users_collection):
        old.objects.unlink(ob)
    coll.objects.link(ob)
    if material:
        ob.data.materials.append(material)
    if edge:
        bev = ob.modifiers.new('Softened real edges', 'BEVEL')
        bev.segments = 2
        bev.width = edge
        bev.harden_normals = True
        wn = ob.modifiers.new('Planar normals', 'WEIGHTED_NORMAL')
        wn.keep_sharp = True
    return ob

def transfer(ob, destination):
    for old in list(ob.users_collection):
        old.objects.unlink(ob)
    destination.objects.link(ob)

drawer_sets = []
for i, x in enumerate(XS):
    prefix = f'{i+1:02d}'
    anchor_y = .61
    front_z = -1.60
    body = fixed.objects[f'Kitchen cabinet carcass {i}']
    # Preserve the original outer bevel, original UVs, and sink work in the last
    # cabinet. Cut a blind 422 mm-deep pocket, not a black plane behind the front.
    cut = cuboid(fixed, 'Temporary pocket tool', (x, anchor_y, -1.793),
                  (.578, .194, .49), None, 0)
    mod = body.modifiers.new('Drawer pocket only', 'BOOLEAN')
    mod.operation = 'DIFFERENCE'
    mod.solver = 'EXACT'
    mod.object = cut
    # Evaluate at export; for an editable source, apply only the modifier with
    # baked upstream geometry to avoid changing the existing bevel semantics.
    bpy.context.view_layer.objects.active = body
    for m in list(body.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.data.objects.remove(cut, do_unlink=True)
    shell = bpy.data.collections.new('Sliding drawer ' + prefix)
    scene.collection.children.link(shell)
    drawer_sets.append(shell)
    for name in (f'Kitchen drawer {i}', f'Drawer handle {i}'):
        transfer(fixed.objects[name], shell)

    def add(coll, name, offset, dims, mat, radius=.0015):
        dx, dy, dz = offset
        return cuboid(coll, prefix + ' | ' + name, (x+dx, anchor_y+dy, front_z+dz),
                      dims, mat, radius)

    # Hollow wooden drawer: the bottom is captured by the sides; the open top
    # is intentionally empty. The outer width is 546 mm, never fills the pocket.
    add(shell, 'Plywood bottom', (0, -.070, -.208), (.520, .009, .378), pine)
    add(shell, 'Box back', (0, -.010, -.391), (.520, .131, .012), pine)
    for s, tag in [(-1, 'L'), (1, 'R')]:
        add(shell, tag + ' | Drawer side', (s*.2665, -.006, -.206), (.013, .144, .383), pine, .002)
        add(shell, tag + ' | Drawer rail', (s*.275, -.033, -.207), (.004, .018, .349), steel, .0007)
        add(shell, tag + ' | Pull foot', (s*.115, 0, .021), (.017, .024, .012), hardware, .002)
        add(shell, tag + ' | Pull post', (s*.115, 0, .029), (.014, .014, .021), hardware, .002)
        add(fixed, tag + ' | Fixed guide web', (s*.285, -.034, -.219), (.006, .028, .380), steel, .001)
        add(fixed, tag + ' | Fixed guide lip', (s*.282, -.046, -.219), (.010, .004, .380), steel, .0007)

scene['drawer_units'] = 6
scene['drawer_stroke_m'] = .34
scene['drawer_anchor_xyz_godot'] = 'x = .35,1.02,1.69,2.36,3.03,3.70; y = .61; z = -1.60'
scene['source'] = 'Stage23_CabinFixtures: six original cabinet fronts and pulls moved to editable drawer collections; six blind pockets cut in original carcasses. Other furniture and sink retained.'
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.outliner.orphans_purge(do_recursive=True)
bpy.ops.wm.save_as_mainfile(filepath=str(ART / 'OutpostSeven_Stage23_KitchenStorage.blend'), compress=True)

def export_group(objects, label, anchor):
    # Bake evaluated geometry into identical world axes. Independent drawer
    # instances consequently use identical local meshes and one shared resource.
    dg = bpy.context.evaluated_depsgraph_get()
    bpy.ops.object.select_all(action='DESELECT')
    parts = []
    for ob in objects:
        if ob.type not in {'MESH', 'CURVE', 'FONT'}:
            continue
        ev = ob.evaluated_get(dg)
        me = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=True, depsgraph=dg)
        clone = bpy.data.objects.new('__export__' + ob.name, me)
        scene.collection.objects.link(clone)
        clone.matrix_world = Matrix.Translation(-anchor) @ ob.matrix_world
        clone.select_set(True)
        parts.append(clone)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    merged = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    merged.name = label
    bpy.ops.export_scene.gltf(filepath=str(ASSET / (label + '.glb')), export_format='GLB',
                              use_selection=True, export_materials='EXPORT',
                              export_yup=True, export_animations=False)
    print('DRAWER_EXPORT', label, len(merged.data.vertices), len(merged.data.polygons))
    bpy.data.objects.remove(merged, do_unlink=True)

export_group(list(fixed.objects), 'cabin_furniture_stage23_storage', Vector((0, 0, 0)))
export_group(list(drawer_sets[0].objects), 'stage23_kitchen_drawer', pt(XS[0], .61, -1.60))
