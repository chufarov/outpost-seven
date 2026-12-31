extends SceneTree
# Actual Main cabin and interaction path. Preview must be opted in.
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.save_path="user://stage09_hand_integration.json"
	g.check(g.cabin.stage09_hand_preview,"preview requested")
	var shelf:Node3D=g.cabin.objects.glove_r
	var worn:Node3D=g.departure.gear_glove
	var a:=shelf.find_child("Stage09_Glove_Continuous",true,false) as MeshInstance3D
	var b:=worn.find_child("Stage09_Glove_Continuous",true,false) as MeshInstance3D
	var upper:=worn.find_child("Stage09_Sleeve_UpperArm",true,false) as MeshInstance3D
	var ss:=shelf.find_child("Stage09_Sleeve_UpperArm",true,false) as MeshInstance3D
	g.check(a!=null and b!=null and a.mesh==b.mesh,"actual shelf and player share refined mesh")
	g.check(ss!=null and not ss.visible and upper!=null and upper.visible,"shelf hides sleeve only")
	g.check(not worn.visible,"bare hand default until glove worn")
	await g.qa_direct("stand","")
	for id in OutpostEquipment.WEAR:
		await g.qa_at(id,"interact","gear_pick")
		if g.departure.gear.held!=id:continue
		await g.qa_direct("primary","")
		await g.qa_direct("interact","")
	g.check(g.departure.gear.dressed(),"all actual gear worn before call")
	g.check(worn.visible and not g.hand.get_node("hand_right").visible,"refined winter hand replaces bare hand without duplication")
	var sk:=worn.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	g.check(sk.get_bone_count()==18,"18-bone rig in actual scene")
	var neutral:=sk.get_bone_pose_rotation(sk.find_bone("Index_2"))
	await g.qa_at("cabinet","interact","toggle_cabinet")
	await g.qa_at("mug","interact","pick")
	var ap:=worn.find_child("AnimationPlayer",true,false) as AnimationPlayer
	print("MUG_POSE ",ap.assigned_animation," ",g.departure.stage09_pose_key," angle=",neutral.angle_to(sk.get_bone_pose_rotation(sk.find_bone("Index_2"))))
	g.check(g.state.held=="mug" and ap.assigned_animation=="MugGrip" and neutral.angle_to(sk.get_bone_pose_rotation(sk.find_bone("Index_2")))>.15,"actual mug pickup selects dedicated skeletal pose")
	await g.qa_at("counter","place","place_surface")
	await g.qa_at("mic","interact","pick")
	print("RADIO_POSE ",ap.assigned_animation," ",g.departure.stage09_pose_key)
	g.check(g.state.held=="mic" and ap.assigned_animation=="RadioGrip" and neutral.angle_to(sk.get_bone_pose_rotation(sk.find_bone("Index_2")))>.15,"actual radio pickup selects dedicated skeletal pose")
	await g.qa_at("mic_hook","place","place_mic")
	await g.qa_at("dash_snow","primary","clear_dash_snow")
	await g.qa_at("mount","place","gear_mount")
	g.check(g.departure.riding,"actual free vehicle mount")
	var rh:Node3D=g.departure.ride_hands[0]
	var rmesh:=rh.find_child("Stage09_Glove_Continuous",true,false) as MeshInstance3D
	var ru:=rh.find_child("Stage09_Sleeve_UpperArm",true,false) as MeshInstance3D
	var ra:=rh.find_child("AnimationPlayer",true,false) as AnimationPlayer
	g.check(rmesh!=null and rmesh.mesh==b.mesh and ru.visible,"actual driver reuses matching upper sleeve")
	var rsk:=rh.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	print("DRIVER_POSE ",ra.assigned_animation)
	g.check(ra.assigned_animation=="HandlebarGrip" and neutral.angle_to(rsk.get_bone_pose_rotation(rsk.find_bone("Index_2")))>.2,"vehicle selects dedicated grip")
	g.check(rh.get_parent()==g.cabin.sled.bar and rh.position.distance_to(Vector3(-.37,.043,-.104))<.001,"anchored to actual handlebar")
	var prev:Vector3=rh.global_position
	Input.action_press("left")
	for i in range(35):await physics_frame
	await process_frame
	Input.action_release("left")
	g.check(absf(g.cabin.sled.bar.rotation.y)>.05 and prev.distance_to(rh.global_position)>.03,"glove follows real input-driven bar turn")
	g.send_action("place");await g.wait_idle()
	g.check(not g.departure.riding,"free ride exits normally")
	g.save_game();g.restore_game()
	g.check(g.departure.gear.dressed() and g.departure.gear.slots.glove_r=="worn","outfit persistence unchanged")
	print("OUTPOST_STAGE09_INTEGRATION_QA ",g.qa_checks-g.qa_fails,"/",g.qa_checks)
	await g.shutdown(g.qa_fails)
