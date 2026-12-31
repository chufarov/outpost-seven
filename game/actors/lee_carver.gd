extends Node3D
## Lee is a civilian character, with his own skinned clothing, face and asset.
## The mission owns world placement and arm actions. This component only owns
## fine upper-body acting; it never receives input, drives physics or advances a rescue stage.
const MODEL_PATH := "res://assets/lee_carver_stage25.glb"
var skeleton: Skeleton3D
var bones := {}
var base_rotation := {}
var rest_world := {}
var expression_meshes: Array[MeshInstance3D] = []
var phase := 0.0
var gaze_yaw := 0.0
var gaze_pitch := 0.0
var acting_timer := 0.0
var speech_remaining := 0.0
var last_phase := -1
var next_blink := 2.4
var blink_start := -1.0

func _ready() -> void:
	var model := load(MODEL_PATH) as PackedScene
	if model == null: return
	var inst := model.instantiate() as Node3D
	add_child(inst)
	for n in inst.find_children("*", "Skeleton3D", true, false):
		skeleton = n as Skeleton3D
		break
	if skeleton == null: return
	for i in skeleton.get_bone_count():
		var key := String(skeleton.get_bone_name(i))
		bones[key] = i
		base_rotation[key] = skeleton.get_bone_pose_rotation(i)
		rest_world[key] = skeleton.get_bone_global_pose(i).basis.get_rotation_quaternion()
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		var mesh := n as MeshInstance3D
		if mesh.get_blend_shape_count() > 0: expression_meshes.append(mesh)
	for side in ["L","R"]:
		rot("upper_"+side,-.72)
		rot("lower_"+side,-1.02)

	# Curl civilian bare fingers slightly rather than using the spread bind pose.
	for side in ["L","R"]:
		var inward := Vector3.RIGHT if side=="L" else Vector3.LEFT
		for finger in range(1,6):
			for segment in range(1,4):
				var key := "finger%d_%d_%s" % [finger,segment,side]
				if not bones.has(key): continue
				var basis := Basis(rest_world[key] as Quaternion)
				var axis := basis.inverse()*basis.y.cross(inward).normalized()
				if axis.length_squared()>.8:
					var bend := (.18 if finger==1 else .27+finger*.035)*(.9 if segment==3 else 1.0)
					skeleton.set_bone_pose_rotation(bones[key],base_rotation[key]*Quaternion(axis,bend))

func rot(key: String, x: float, z:=0.0) -> void:
	if not bones.has(key): return
	# The earlier rescue rig flexed toward local +Z; this civilian mesh faces -Z.
	var bend := -x if key.begins_with("upper_") or key.begins_with("lower_") else x
	skeleton.set_bone_pose_rotation(bones[key],base_rotation[key]*Quaternion(Vector3.RIGHT,bend)*Quaternion(Vector3.FORWARD,z))

func expression(key: StringName, strength: float) -> void:
	for mesh in expression_meshes:
		var i := mesh.find_blend_shape_by_name(key)
		if i >= 0: mesh.set_blend_shape_value(i,clampf(strength,0.0,1.0))

func orient(key: String, world_rotation: Quaternion) -> void:
	if not bones.has(key): return
	var rest: Quaternion = rest_world[key]
	skeleton.set_bone_pose_rotation(bones[key],base_rotation[key]*(rest.inverse()*world_rotation*rest))

func react(dt: float, observer: Vector3, resting: bool, speaking_phase: bool, mission_phase: int) -> void:
	if not visible or skeleton == null: return
	phase += dt
	acting_timer += dt
	# These two stages are entered immediately after Lee's actual voiced/subtitled replies.
	# Starting from a restored save does not replay a speech gesture.
	if mission_phase != last_phase:
		if last_phase >= 0 and speaking_phase: speech_remaining = 1.15
		last_phase = mission_phase
	if acting_timer < .05: return # limit fine acting to 20 Hz
	var elapsed := acting_timer
	acting_timer = 0.0
	var was_talking := speech_remaining > 0.0
	speech_remaining = maxf(0.0,speech_remaining-elapsed)
	var to_face := to_local(observer) - Vector3(0,1.69,0)
	var distance := to_face.length()
	var attention := clampf(1.0-(distance-4.0)/18.0,0.0,1.0) if not resting else 0.0
	# Behind Lee, avoid a jump from looking fully left to fully right at the -PI/PI seam.
	var forward := -to_face.z
	var bearing := clampf(atan2(-to_face.x,maxf(.7,forward)),-.62,.62)*attention
	var target_pitch := clampf(atan2(to_face.y,maxf(.6,Vector2(to_face.x,to_face.z).length())),-.23,.23)*attention
	var ease := 1.0-exp(-elapsed*3.2)
	gaze_yaw = lerpf(gaze_yaw,bearing,ease)
	gaze_pitch = lerpf(gaze_pitch,target_pitch,ease)
	var breathe := sin(phase*(1.9 if resting else 2.5))+.18*sin(phase*3.47)
	var cold := sin(phase*15.3)*(.5+.5*sin(phase*1.63))**3*(.009 if resting else .019)
	orient("head",Quaternion(Vector3.UP,gaze_yaw)*Quaternion(Vector3.RIGHT,gaze_pitch-.055+breathe*.011)*Quaternion(Vector3.FORWARD,cold))
	orient("spine",Quaternion(Vector3.RIGHT,breathe*.012)*Quaternion(Vector3.FORWARD,cold*.52))
	if phase >= next_blink:
		blink_start = phase
		next_blink = phase+3.1+.77*sin(phase*1.13)
	var t := (phase-blink_start)/.20
	var blink := sin(clampf(t,0.0,1.0)*PI) if blink_start>=0 and t<1.0 else 0.0
	expression(&"eyeBlinkLeft",blink)
	expression(&"eyeBlinkRight",blink*.96)
	expression(&"eyeSquintLeft",.12+maxf(cold,0)*2)
	expression(&"eyeSquintRight",.16+maxf(-cold,0)*2)
	expression(&"jawOpen",(.15+.19*absf(sin(phase*13.4))) if was_talking else (.025+.025*(breathe+1.)*.5))
