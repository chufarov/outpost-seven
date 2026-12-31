extends RefCounted
## Active right-hand correction for household props. Five actual skinned surface
## samples, fitted independently on the bare hand and the insulated glove.
const Arm=preload("res://actors/driver_arm_ik.gd")
const FINGERS:=["Thumb","Index","Middle","Ring","Little"]
var rig:Skeleton3D
var hand_mesh:MeshInstance3D
var chains:Dictionary={}
var pads:Dictionary={}
var upper:int
var lower:int
var palm:int
var loaded:=false
var applied:=false
var original_rot:Array[Quaternion]=[]
var original_pos:Array[Vector3]=[]
func setup(model:Node,skeleton:Skeleton3D)->void:
	rig=skeleton
	hand_mesh=model.find_child("Stage15_BareHand",true,false) as MeshInstance3D
	if hand_mesh==null:hand_mesh=model.find_child("Stage09_Glove_Continuous",true,false) as MeshInstance3D
	upper=rig.find_bone("UpperArm");lower=rig.find_bone("Forearm");palm=rig.find_bone("Palm")
func prepare()->bool:
	if loaded:return pads.size()==5
	loaded=true
	if not is_instance_valid(hand_mesh) or hand_mesh.mesh==null or hand_mesh.skin==null or mini(upper,mini(lower,palm))<0:return false
	var skin:=hand_mesh.skin
	var array:=hand_mesh.mesh.surface_get_arrays(0)
	var pos:PackedVector3Array=array[Mesh.ARRAY_VERTEX]
	var links:PackedInt32Array=array[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=array[Mesh.ARRAY_WEIGHTS]
	var stride:=int(links.size()/maxi(1,pos.size()))
	if stride!=4 and stride!=8:return false
	var by_slot:=PackedInt32Array()
	for i in skin.get_bind_count():
		var bone:=skin.get_bind_bone(i)
		if bone<0:bone=rig.find_bone(skin.get_bind_name(i))
		by_slot.append(bone)
	var candidates:Dictionary={}
	for finger:String in FINGERS:
		var ids:=PackedInt32Array()
		for j in range(1,4):ids.append(rig.find_bone(finger+"_"+str(j)))
		if ids.has(-1):return false
		chains[finger]=ids;candidates[ids[2]]=PackedInt32Array()
	for i in pos.size():
		var strongest:=0
		for j in range(1,stride):
			if weights[i*stride+j]>weights[i*stride+strongest]:strongest=j
		var b:=by_slot[links[i*stride+strongest]]
		if candidates.has(b):candidates[b].append(i)
	for finger:String in FINGERS:
		var distal:int=chains[finger][2]
		var vs:PackedInt32Array=candidates[distal]
		if vs.is_empty():return false
		var joint:=rig.get_bone_global_rest(distal)
		var aim:=joint.basis.y.normalized()
		var volar:Vector3=(Vector3.RIGHT if finger=="Thumb" else Vector3.DOWN).slide(aim).normalized()
		var length:=0.;var thickness:=0.
		for v:int in vs:
			var rel:=pos[v]-joint.origin
			length=maxf(length,rel.dot(aim));thickness=maxf(thickness,rel.dot(volar))
		var goal:=joint.origin+aim*length*.79+volar*thickness*.90
		var idx:=vs[0]
		for v:int in vs:
			if pos[v].distance_squared_to(goal)<pos[idx].distance_squared_to(goal):idx=v
		var ids:=PackedInt32Array();var offsets:=PackedVector3Array();var ws:=PackedFloat32Array()
		for j in stride:
			var w:=weights[idx*stride+j]
			if w<=0.:continue
			var slot:=links[idx*stride+j]
			if by_slot[slot]<0:return false
			ids.append(by_slot[slot]);offsets.append(skin.get_bind_pose(slot)*pos[idx]);ws.append(w)
		pads[finger]={"vertex":idx,"ids":ids,"offsets":offsets,"weights":ws,"clearance":minf(thickness*.22,.0025)}
	return true
func skin_point(finger:String)->Vector3:
	var d:Dictionary=pads[finger];var point:=Vector3.ZERO
	for j in d.ids.size():point+=(rig.get_bone_global_pose(d.ids[j])*d.offsets[j])*d.weights[j]
	return point
func fingertip_world(finger:String)->Vector3:
	return rig.to_global(skin_point(finger)) if prepare() and pads.has(finger) else Vector3.INF
func restore_pose()->void:
	if not applied or not is_instance_valid(rig):return
	for i in original_rot.size():
		rig.set_bone_pose_rotation(i,original_rot[i]);rig.set_bone_pose_position(i,original_pos[i])
	applied=false
func save_pose()->void:
	original_rot.resize(rig.get_bone_count());original_pos.resize(rig.get_bone_count())
	for i in rig.get_bone_count():
		original_rot[i]=rig.get_bone_pose_rotation(i);original_pos[i]=rig.get_bone_pose_position(i)
	applied=true
func track(camera:Camera3D,centre:Vector3,axis:Vector3,radius:float,half_length:float,weight:float,table_height:float=-INF)->bool:
	restore_pose()
	if weight<=0. or not prepare() or not is_instance_valid(camera) or axis.length_squared()<.001 or radius<=0. or half_length<radius:return false
	var target:=rig.to_local(centre)
	var shaft:Vector3=(rig.global_basis.inverse()*axis).normalized()
	var outward:Vector3=(rig.to_local(camera.global_position)-target).slide(shaft).normalized()
	if outward.length_squared()<.25:return false
	var sx:=shaft.dot((rig.global_basis.inverse()*camera.global_basis.x).normalized())
	var sy:=shaft.dot((rig.global_basis.inverse()*camera.global_basis.y).normalized())
	if (sx<0. if absf(sx)>.30 else sy>0.):shaft=-shaft
	var across:Vector3=(joint_pos("Little",0)-joint_pos("Index",0)).normalized()
	var distal:Vector3=(joint_pos("Middle",0)-rig.get_bone_global_pose(palm).origin).slide(across).normalized()
	var dst_dir:=(-outward*.90+shaft.cross(outward)*.44).normalized()
	var orient:=Basis(shaft,shaft.cross(dst_dir),-dst_dir).orthonormalized()*Basis(across,across.cross(distal),-distal).orthonormalized().transposed()
	var w:=clampf(weight,0.,1.);save_pose()
	var palm_pose:=rig.get_bone_global_pose(palm)
	var leading:Vector3=(skin_point("Middle")+skin_point("Index")+skin_point("Little")+skin_point("Ring"))*.25
	var midpoint:=leading.lerp(skin_point("Thumb"),.42)
	var wrist:=target-orient*(midpoint-palm_pose.origin)
	var lean:=clampf((-camera.to_local(rig.to_global(wrist)).z-.44)*.55,0.,.12)
	var shoulder:=rig.to_local(camera.to_global(Vector3(.255,-.27,-.17-lean)))
	# Up to 9 cm of shoulder protraction at full arm extension, without
	# stretching either limb segment or changing the camera/player transform.
	var reach:=wrist-shoulder
	var limit:=rig.get_bone_rest(lower).origin.length()+rig.get_bone_rest(palm).origin.length()-.012
	if reach.length()>limit:shoulder+=reach.normalized()*minf(.09,reach.length()-limit)
	var elbow:=shoulder+rig.global_basis.inverse()*camera.global_basis*Vector3(.20,-.25,.04)
	if is_finite(table_height):
		# A crouching shoulder can be below counter height. Route the
		# elbow up and outside, instead of dipping the sleeve through the top.
		var pole_world:=rig.to_global(elbow)
		pole_world.y=maxf(pole_world.y,table_height+.22)
		elbow=rig.to_local(pole_world)
	# Rotate the radius/ulna with the hand: concentrating the full grip
	# roll at the palm alone can invert the distal skin and tear the cuff.
	var palm_basis:=Basis(Quaternion.IDENTITY.slerp(orient.get_rotation_quaternion(),w))*palm_pose.basis
	var lower_rest:=rig.get_bone_global_rest(lower).basis
	var aligned_lower:=palm_basis*rig.get_bone_global_rest(palm).basis.inverse()*lower_rest
	var err:=Arm.solve(rig,upper,lower,palm,rig.get_bone_global_pose(upper).origin.lerp(shoulder,w),palm_pose.origin.lerp(wrist,w),elbow,
		palm_basis,rig.get_bone_global_rest(upper).basis,aligned_lower)
	var at_touch:=smoothstep(.42,1.,w)
	if at_touch>0.:
		var direction:Vector3=(skin_point("Middle")-target).slide(shaft)
		if direction.length_squared()<1e-8:direction=-outward
		for finger:String in FINGERS:
			var tip:=skin_point(finger);var radial:Vector3=(tip-target).slide(shaft)
			if finger=="Thumb" and radial.dot(direction)>0.:radial=-direction
			elif finger!="Thumb" and radial.dot(direction)<0.:radial=direction
			if radial.length_squared()<1e-8:radial=-outward if finger!="Thumb" else outward
			var axial:=clampf((tip-target).dot(shaft),-half_length+radius,half_length-radius)
			var surface:=target+shaft*axial+radial.normalized()*(radius+float(pads[finger].clearance))
			adjust_digit(finger,tip.lerp(surface,at_touch),at_touch)
	return w>.98 and err<.025 and surface_error_world("Index",centre,axis,radius,half_length)<.018
func joint_pos(finger:String,seg:int)->Vector3:
	return rig.get_bone_global_pose(chains[finger][seg]).origin
func adjust_digit(finger:String,goal:Vector3,amount:float)->void:
	var ids:PackedInt32Array=chains[finger]
	# Bounded CCD relative to the authored pose, not cumulative rotations.
	var limits:=Vector3(.58,.65,.56) if finger=="Thumb" else Vector3(.34,.53,.58)
	for pass_no in 5:
		for j in [2,1,0]:
			var id:int=ids[j];var pose:=rig.get_bone_global_pose(id)
			var a:=skin_point(finger)-pose.origin;var b:=goal-pose.origin
			if a.length_squared()<1e-8 or b.length_squared()<1e-8:continue
			var turn:=Quaternion(a.normalized(),b.normalized())
			var parent:=rig.get_bone_global_pose(rig.get_bone_parent(id)).basis.orthonormalized().get_rotation_quaternion()
			var desired:Quaternion=(parent.inverse()*turn*parent*rig.get_bone_pose_rotation(id)).normalized()
			var original:Quaternion=original_rot[id];var angle:=original.angle_to(desired)
			if angle>.00001:rig.set_bone_pose_rotation(id,original.slerp(desired,minf(1.,limits[j]*amount/angle)))
		if skin_point(finger).distance_to(goal)<.0008:break
func surface_error_world(finger:String,centre:Vector3,axis:Vector3,radius:float,half_length:float)->float:
	var tip:=fingertip_world(finger)
	if not tip.is_finite():return INF
	var along:=clampf((tip-centre).dot(axis.normalized()),-half_length,half_length)
	return absf(tip.distance_to(centre+axis.normalized()*along)-radius)
