extends SceneTree
# Isolated test of the actual actor resource. Not a substitute for in-world rescue regression.
const Lee = preload("res://actors/lee_carver.gd")
var total := 0
var failed := 0
func check(ok: bool, key: String) -> void:
	total+=1
	if not ok:
		failed+=1
		printerr("LEE25_FAIL ",key)
func _init() -> void: call_deferred("run")
func run() -> void:
	var lee:=Lee.new();root.add_child(lee)
	await process_frame
	check(lee.skeleton!=null,"scene imports")
	if lee.skeleton==null: quit(1);return
	check(lee.skeleton.get_bone_count()==78,"78 joints")
	for key in ["pelvis","head","neck","spine","upper_L","upper_R","lower_L","lower_R","hand_L","hand_R"]:
		check(lee.bones.has(key),"bone "+key)
	var names:=PackedStringArray()
	for n in lee.find_children("*","MeshInstance3D",true,false): names.append(String(n.name))
	for key in ["LeeFace","LeeFace_Brows","LeeTorso","Lee_watch_cap_wool_crown","Lee_watch_cap_rolled_welt","Lee_folded_corduroy_collar","Lee_pocket_L_bellows","Lee_pocket_R_flap","Lee_center_zip_storm_guard","BareHand_L","BareHand_R"]:
		check(names.has(key),"fitted piece "+key)
	check(not ("WinterTorso_Identity_0" in names or "WinterTorso_FurTrim" in names or "ShadowHead" in names),"no rescue uniform or duplicate hero")
	var face:=lee.find_child("LeeFace",true,false) as MeshInstance3D
	check(face!=null and face.get_blend_shape_count()==12,"12 original facial expression channels")
	for key in ["eyeBlinkLeft","eyeBlinkRight","jawOpen","eyeSquintLeft","mouthPressRight"]:check(face.find_blend_shape_by_name(key)>=0,"expression "+key)
	var shoulder:Vector3=lee.skeleton.get_bone_global_pose(lee.bones.upper_L).origin
	for side in ["L","R"]:
		var wrist:Vector3=lee.skeleton.get_bone_global_pose(lee.bones["hand_"+side]).origin
		check(wrist.z<shoulder.z-.2 and wrist.y>1.20,"wrist in front of torso, above water: "+side)
	var moved:=false
	var blink:=false
	for i in 180:
		lee.react(1./60.,Vector3(3,2,-3),false,false,0)
		moved=moved or absf(lee.gaze_yaw)>.2
		blink=blink or face.get_blend_shape_value(face.find_blend_shape_by_name("eyeBlinkLeft"))>.6
	check(moved,"attends to observer");check(blink,"eyelids close")
	lee.react(.06,Vector3(-3,2,-3),false,true,1)
	check(lee.speech_remaining>0,"react to actual stage speech")
	for i in 70:lee.react(.03,Vector3(-3,2,-3),true,false,2)
	check(lee.speech_remaining==0,"speech decays");check(absf(lee.gaze_yaw)<.02,"prone posture releases observer tracking")
	lee.free()
	print("LEE25_QA ",total-failed,"/",total)
	quit(0 if failed==0 else 1)
