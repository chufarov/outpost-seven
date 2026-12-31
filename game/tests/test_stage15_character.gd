extends SceneTree
# Integrated ordinary launch, real scene and authored hand actions; optional actual render capture.
var capture_dir:=""
var observer:Camera3D
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in range(n):await physics_frame
func shot(g:Node,name:String,cam:Camera3D=null)->void:
	if capture_dir=="" or DisplayServer.get_name()=="headless":return
	if is_instance_valid(cam):cam.make_current()
	RenderingServer.force_draw(false,0.);await process_frame
	if cam==observer:g.body.set_rider_head_visible(true)
	RenderingServer.force_draw(false,0.)
	var img:=root.get_texture().get_image();img.save_png(capture_dir.path_join(name+".png"))
func full_body(g:Node,name:String,offset:Vector3)->void:
	if capture_dir=="":return
	if not is_instance_valid(observer):observer=Camera3D.new();root.add_child(observer);observer.fov=52.
	var centre:Vector3=g.body.global_position+Vector3.UP*.94
	observer.global_position=centre+g.body.global_basis*offset;observer.look_at(centre,Vector3.UP)
	g.body.set_rider_head_visible(true);await shot(g,name,observer);g.body.set_rider_head_visible(false);g.player.camera.make_current()
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--character-photos="):capture_dir=arg.trim_prefix("--character-photos=")
	if capture_dir!="":DirAccess.make_dir_recursive_absolute(capture_dir);RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.save_path="user://stage15_character_qa.json"
	g.check(g.body.reconstructed and g.cabin.stage09_hand_preview,"ordinary launch selects reconstructed character and symmetrical hands")
	g.check(g.body.skeleton.get_bone_count()==78,"actual imported main rig has 78 bones")
	for side in ["L","R"]:
		for finger in range(1,6):
			for segment in range(1,4):g.check(g.body.bones.has("finger%d_%d_%s"%[finger,segment,side]),"body phalanx "+str(finger)+"/"+str(segment)+side)
	var old:=load("res://assets/nathan_body.glb").instantiate() as Node3D;root.add_child(old);var old_sk:=old.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var rest_error:=0.
	for i in range(old_sk.get_bone_count()):
		var n:=String(old_sk.get_bone_name(i));var a:=old_sk.get_bone_global_rest(i);var b:Transform3D=g.body.skeleton.get_bone_global_rest(g.body.bones[n]);rest_error=maxf(rest_error,a.origin.distance_to(b.origin));g.check(a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion())<.005,"legacy carrier basis "+n)
	old.free();g.check(rest_error<.0001,"all 16 legacy carrier rest points retained")
	print("STAGE15_REST_ERROR ",rest_error," WEATHER_MATERIALS ",g.body.weather_materials.size())
	g.check(g.body.weather_materials.size()>=2,"actual weather materials installed on main garment")
	var orm_found:=false
	for mat in g.body.weather_materials:
		if mat.get_shader_parameter("use_orm")==true:orm_found=true
	g.check(orm_found,"actual garment shader uses packed occlusion and roughness")
	g.check(g.body.face_channels.size()==12 and g.body.face_channels.has("eyeBlinkLeft"),"12 actual facial morphs imported")
	g.body.set_rider_head_visible(true);g.body.blink_wait=0.;g.body.face_tick(.055,.4,.3)
	g.check(float(g.body.face_values.get("eyeBlinkLeft",0.))>.4,"actual eyelid morph changes during blink")
	g.body.face_tick(.22,.4,.3);g.check(float(g.body.face_values.get("eyeBlinkLeft",1.))<.01,"eyelid morph opens after blink")
	g.body.set_rider_head_visible(false)
	await g.qa_direct("stand","")
	# Actual action and camera target. Bare hand model must use a real skeleton and correct pose clip.
	await g.qa_at("cabinet","interact","toggle_cabinet");await g.qa_at("mug","interact","pick")
	var bare:HandPoseBlend=g.departure.bare_pose
	g.check(is_instance_valid(bare.rig) and bare.rig.get_bone_count()==18,"actual bare hand rig 18 bones")
	g.check(bare.player.assigned_animation=="MugGrip" and not bare.active,"actual mug uses completed authored grasp")
	var cup:Node3D=g.cabin.objects.mug;var handle:=cup.to_global(Vector3(.066,.055,0.))
	for name in ["Palm","Thumb_2","Index_1","Index_2","Index_3","Middle_1","Middle_2","Middle_3"]:
		var idx:=bare.rig.find_bone(name);var point:=bare.rig.to_global(bare.rig.get_bone_global_pose(idx).origin);print("MUG_CONTACT ",name," hand_local=",g.hand.to_local(point)," handle_dist=",point.distance_to(handle))
	print("MUG_HANDLE ",g.hand.to_local(handle))
	g.check(bare.rig.to_global(bare.rig.get_bone_global_pose(bare.rig.find_bone("Index_2")).origin).distance_to(handle)<.018,"mug handle aligned within 18 mm of actual index joint")
	g.player.position=Vector3(-.5,0,.15);g.player.eye.position=Vector3(0,1.67,0);g.player.rotation.y=PI*.5;g.player.eye.rotation.x=-.22;g.selector.clear();await ticks(20);await shot(g,"01_bare_mug",g.player.camera)
	await g.qa_at("counter","place","place_surface")
	var finger:=bare.rig.find_bone("Index_2");var initial:=bare.rig.get_bone_pose_rotation(finger)
	bare.request("RopeGrip",true,.24);bare.tick(.08);var middle:=bare.rig.get_bone_pose_rotation(finger);bare.tick(.16);var done:=bare.rig.get_bone_pose_rotation(finger)
	g.check(initial.angle_to(middle)>.02 and middle.angle_to(done)>.02 and initial.angle_to(done)>.20,"grip progresses through a genuine intermediate bone pose")
	bare.request("ButtonPress",true,.24);bare.tick(.24);g.check(done.angle_to(bare.rig.get_bone_pose_rotation(finger))>.20,"button and rope use different actual finger rotations")
	bare.request("RescueGrip",false,.22);bare.tick(.22)
	g.player.position=Vector3(0,0,.25);g.player.rotation.y=PI;g.player.eye.position=Vector3(0,1.73,0);await ticks(45);await full_body(g,"02_home_body",Vector3(.0,.08,-1.65))
	for id in OutpostEquipment.WEAR:
		await g.qa_at(id,"interact","gear_pick")
		if g.departure.gear.held!=id:continue
		await g.qa_direct("primary","");await g.qa_direct("interact","")
	g.check(g.departure.gear.dressed(),"all eight existing equipment slots still work")
	var r:HandPoseBlend=g.departure.worn_pose;var l:HandPoseBlend=g.departure.left_worn_pose
	g.check(is_instance_valid(r.rig) and is_instance_valid(l.rig) and r.rig!=l.rig and r.rig.get_bone_count()==18 and l.rig.get_bone_count()==18,"both gloves are independently deformable")
	for clip in ["MugGrip","RadioGrip","RescueGrip","ButtonPress","PinchGrip","DoorGrip","CarryGrip","RopeGrip","HandlebarGrip","ThrottleGrip","ElbowFlex"]:
		g.check(r.player.has_animation(clip) and l.player.has_animation(clip) and bare.player.has_animation(clip),"working hand clip "+clip)
	await g.qa_at("mic","interact","pick");g.check(r.player.assigned_animation=="RadioGrip","actual radio selects dedicated grasp");g.player.position=Vector3(-.5,0,.15);g.player.eye.position=Vector3(0,1.67,0);g.player.rotation.y=-PI*.5;g.player.eye.rotation.x=-.20;g.selector.clear();await ticks(20);await shot(g,"03_gloved_radio",g.player.camera);await g.qa_at("mic_hook","place","place_mic")
	# Exterior actual weather and shared material values persist through save/load.
	var road:Vector3=g.cabin.surface.position_at(33.);road.y=g.cabin.surface.height_at(road.x,road.z)+.035;g.player.position=road;g.player.reset_view();await ticks(80)
	var snow_start:float=g.departure.gear.snow_cover;await ticks(360)
	g.check(g.departure.gear.snow_cover>snow_start,"snow accumulates during actual outdoor physics frames")
	var wet:float=g.departure.gear.wetness;g.departure.gear.tick_clothing(18.,true,.8,true);g.check(g.departure.gear.wetness>wet,"rescue contact wets material state")
	await ticks(20);var snow_prior:float=g.departure.gear.snow_cover;var wet_prior:float=g.departure.gear.wetness;g.save_game();g.departure.gear.snow_cover=0.;g.departure.gear.wetness=0.;g.restore_game();await ticks(20)
	g.check(absf(g.departure.gear.snow_cover-snow_prior)<.01 and absf(g.departure.gear.wetness-wet_prior)<.01,"weather values persist in compatible saves")
	g.check(float(g.body.weather_materials[0].get_shader_parameter("snow_cover"))>.0,"actual shader receives accumulated snow")
	await full_body(g,"04_winter_front",Vector3(1.7,.1,-1.4));await full_body(g,"05_winter_back",Vector3(.2,.15,2.4))
	await g.qa_at("dash_snow","primary","clear_dash_snow");await g.qa_at("mount","place","gear_mount")
	g.check(g.departure.riding and g.departure.third_person,"existing F mount transitions to third person")
	g.check(g.departure.driver_rigs[0]!=g.departure.driver_rigs[1] and g.departure.driver_rigs[0].get_bone_count()==18 and g.departure.driver_rigs[1].get_bone_count()==18,"both full driver arms use independent 18-bone rigs")
	g.check(g.body.rider_contacts.R and g.body.rider_contacts.L and maxf(g.departure.driver_arm_error[0],g.departure.driver_arm_error[1])<.025,"both wrists on actual bars")
	await shot(g,"06_rider_chase",g.cabin.sled.ride_camera)
	g.departure.look_yaw=PI*.40;await ticks(30);await shot(g,"07_rider_side",g.cabin.sled.ride_camera)
	g.departure.begin_view_switch(false);await ticks(48);g.check(not g.departure.third_person,"actual first-person riding camera remains available")
	var cam:Camera3D=g.cabin.sled.ride_camera;var eye_head:Vector3=g.body.skeleton.to_global(g.body.skeleton.get_bone_global_pose(g.body.bones.head).origin)
	g.check(cam.global_position.distance_to(eye_head)<.24,"mounted eye follows reconstructed head, not behind folded hood")
	for i in range(2):
		var wrist:Vector3=g.departure.driver_rigs[i].to_global(g.departure.driver_palms[i].origin);print("WRIST_VIEW ",i," local=",cam.to_local(wrist)," screen=",cam.unproject_position(wrist)," view=",root.get_visible_rect()," fov=",cam.fov," camera=",cam.global_position," head=",eye_head);g.check(not cam.is_position_behind(wrist) and root.get_visible_rect().grow(-30.).has_point(cam.unproject_position(wrist)),"actual wrist lies within first-person camera "+str(i))
	g.departure.look_yaw=0.;g.departure.look_pitch=g.departure.RIDE_CENTER_PITCH;await ticks(12);await shot(g,"08_both_handlebar_hands",g.cabin.sled.ride_camera)
	g.departure.begin_view_switch(true);await ticks(48);g.departure.dismount();await g.wait_idle();g.check(not g.departure.riding,"normal dismount still returns to first person")
	print("STAGE15_CHARACTER ",g.qa_checks-g.qa_fails,"/",g.qa_checks," bones=",g.body.skeleton.get_bone_count()," weather=",snow_prior," wet=",wet_prior)
	if is_instance_valid(observer):observer.queue_free()
	await g.shutdown(g.qa_fails)
