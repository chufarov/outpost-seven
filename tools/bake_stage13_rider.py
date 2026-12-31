"""Bake the actual Godot rider recording onto the original Nathan Blender rig.
Not mocap: reproducible original procedural/IK performance captured from physics.
Usage: blender -b art_source/OutpostSeven_Nathan_Body.blend --python tools/bake_stage13_rider.py -- input.json output.blend
"""
import bpy,json,sys,math,pathlib
from mathutils import Matrix,Vector
args=sys.argv[sys.argv.index('--')+1:]; inp=pathlib.Path(args[0]);out=pathlib.Path(args[1])
data=json.loads(inp.read_text());rig=bpy.data.objects['NathanRig'];rig.animation_data_create()
C=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)));Ci=C.inverted()
def mat(x):
    return Matrix(((x[0][0],x[1][0],x[2][0],x[3][0]),(x[0][1],x[1][1],x[2][1],x[3][1]),(x[0][2],x[1][2],x[2][2],x[3][2]),(0,0,0,1)))
rest={k:mat(v) for k,v in data['rest'].items()}
br={b.name:b.matrix_local.copy() for b in rig.data.bones}
assert set(rest)==set(br),(set(rest),set(br))
errors={k:((C@rest[k]).translation-br[k].translation).length for k in rest}
print('REST_ORIGIN_MAX_M',max(errors.values()))
assert max(errors.values())<.005,errors
scene=bpy.context.scene
scene.render.fps=30
for o in bpy.data.objects:
    if o.type=='MESH' and o.parent==rig:
        name=o.name
        o.hide_render=not(name.startswith('Winter') or name.startswith('GloveHand') or name.startswith('ShadowHead'))
        o.hide_set(o.hide_render)
def depth(b):
    n=0
    while b.parent:n+=1;b=b.parent
    return n
order=sorted(rig.pose.bones,key=depth)
for pb in order:pb.rotation_mode='QUATERNION'
rig.rotation_mode='QUATERNION'
labels=list(dict.fromkeys(f['label'] for f in data['frames']))
groups={k:[f for f in data['frames'] if f['label']==k] for k in labels}
groups['ride_combined']=[f for f in data['frames'] if f['label'] in ('accelerate','left_turn','right_turn','brake')]
max_err=0
for label,frames in groups.items():
    action=bpy.data.actions.new('Stage13_'+label);action.use_fake_user=True
    rig.animation_data.action=action
    lastq={}
    for i,f in enumerate(frames):
        frame=1+2*i
        scene.frame_set(frame)
        obj=C@mat(f['body'])@Ci
        rig.matrix_world=obj
        if not i or rig.rotation_quaternion.dot(lastq.get('root',rig.rotation_quaternion))>=0:pass
        else:rig.rotation_quaternion.negate()
        lastq['root']=rig.rotation_quaternion.copy()
        rig.keyframe_insert('location',frame=frame);rig.keyframe_insert('rotation_quaternion',frame=frame)
        desired={k:C@mat(f['pose'][k])@rest[k].inverted()@Ci@br[k] for k in rest}
        for pb in order:
            m=desired[pb.name]
            # Convert global armature pose to local basis using the desired parent pose.
            if pb.parent:
                pb.matrix_basis=pb.bone.convert_local_to_pose(m,pb.bone.matrix_local,parent_matrix=desired[pb.parent.name],parent_matrix_local=pb.parent.bone.matrix_local,invert=True)
            else:pb.matrix_basis=pb.bone.convert_local_to_pose(m,pb.bone.matrix_local,invert=True)
            if pb.name in lastq and pb.rotation_quaternion.dot(lastq[pb.name])<0:pb.rotation_quaternion.negate()
            lastq[pb.name]=pb.rotation_quaternion.copy()
            pb.keyframe_insert('location',frame=frame,group=pb.name)
            pb.keyframe_insert('rotation_quaternion',frame=frame,group=pb.name)
            pb.keyframe_insert('scale',frame=frame,group=pb.name)
        if i in (0,len(frames)-1,len(frames)//2):
            bpy.context.view_layer.update()
            e=max((pb.matrix.translation-desired[pb.name].translation).length for pb in order)
            max_err=max(max_err,e)
    for fc in action.fcurves:
        for kp in fc.keyframe_points:kp.interpolation='LINEAR'
    print('BAKED_CLIP',action.name,len(frames),'frames_15fps',action.frame_range[:])
print('BAKE_MAX_ORIGIN_ERROR_M',max_err)
assert max_err<.008,max_err
# Actual vehicle context, separate imported mesh. Original source and game asset left untouched.
for name,pos in [('nr700_body',(0,0,-.55)),('nr700_bar',(0,-.33,.49)),('nr700_ski_l',(-.42,-.73,-.35)),('nr700_ski_r',(.42,-.73,-.35))]:
    path=pathlib.Path.cwd()/'game'/'assets'/(name+'.glb')
    if not path.exists():continue
    before=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    new=set(bpy.data.objects)-before
    roots=[o for o in new if o.parent not in new]
    for o in roots:o.location+=Vector(pos);o.name='Context_'+name
rig.animation_data.action=bpy.data.actions['Stage13_ride_combined']
scene.frame_start=1;scene.frame_end=int(rig.animation_data.action.frame_range[1]);scene.frame_set(1)
bpy.ops.wm.save_as_mainfile(filepath=str(out.resolve()))
print('SOURCE_SAVED',out)
