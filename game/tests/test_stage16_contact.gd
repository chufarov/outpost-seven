extends SceneTree
# Contact is sampled from real imported bone transforms and real moving door meshes.
# The action is started/released via the game's input path; no fake pose is supplied.
func _initialize()->void:
	call_deferred("run")
func ticks(n:int)->void:
	for i in range(n):await physics_frame
func action(g:Node,name:String,on:bool)->void:
	var e:=InputEventAction.new();e.action=name;e.pressed=on;g._input(e)
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.save_path="user://stage16_contact_qa.json";await g.qa_direct("stand","")
	await g.qa_at("house_switch","interact","toggle_house_light");g.check(g.state.house_light_on,"real cabin light switched on for visual inspection")
	var hm:StandardMaterial3D=g.body.find_child("ShadowHead",true,false).get_active_material(0)
	var rm:StandardMaterial3D=g.hand.find_child("Stage15_BareHand",true,false).get_active_material(0)
	var lm:StandardMaterial3D=g.left_hand.find_child("Stage15_BareHand",true,false).get_active_material(0)
	g.check(hm.albedo_texture.resource_path.ends_with("skin_albedo_2k.jpg") and hm.albedo_texture.get_width()==2048,"new full-resolution skin material used by actual imported head")
	g.check(hm.roughness_texture!=null and hm.roughness_texture.resource_path.ends_with("skin_roughness_1k.png"),"spatial roughness in live head material")
	g.check(hm.albedo_texture==rm.albedo_texture and hm.albedo_texture==lm.albedo_texture and hm.normal_texture==rm.normal_texture and hm.normal_texture==lm.normal_texture and hm.roughness_texture==rm.roughness_texture and hm.roughness_texture==lm.roughness_texture,"head and both hands share all three actual Texture2D resources")
	var photo_dir:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--contact-photos="):photo_dir=a.trim_prefix("--contact-photos=")
	if photo_dir!="":DirAccess.make_dir_recursive_absolute(photo_dir);RenderingServer.render_loop_enabled=false
	var error_max:=0.
	var measured:=0
	for case in [
		["cabinet",Vector3(.88,0,-1.02),1.60,10.],
		["lid",Vector3(1.76,0,-1.30),1.55,45.],
		["entry",Vector3(3.55,0,.86),1.54,16.]
	]:
		var id:String=case[0]
		g.player.position=case[1];g.player.eye.position=Vector3(0,case[2],0);g.player.aim_at(g.cabin.targets[id].global_position)
		await ticks(3);g.player.aim_at(g.cabin.targets[id].global_position);g.selector.clear()
		g.check(g.ray_target()==id,"physical ray selects "+id)
		action(g,"primary",true)
		g.check(g.drag_id==id and not g.player.look_enabled and g.hand.visible,"actual drag input engages visible hand "+id)
		await ticks(24)
		for bone in ["UpperArm","Forearm","Palm","Index_2","Thumb_2"]:
			var sk:Skeleton3D=g.departure.bare_pose.rig;var pt:=sk.to_global(sk.get_bone_global_pose(sk.find_bone(bone)).origin)
			print("DRAG_BONE ",id," ",bone," root=",g.hand.to_local(pt)," cam=",g.player.camera.to_local(pt))
		g.check(g.departure.bare_pose.player.assigned_animation=="DoorGrip","actual pose uses DoorGrip "+id)
		var prev:Vector3=g.door_grasp_point(id)
		for j in range(3):
			var e:=InputEventMouseMotion.new();e.screen_relative=Vector2(case[3],0.);g._input(e);await ticks(2)
			var target:Vector3=g.door_grasp_point(id);var distance:float=g.drag_grasp_world().distance_to(target)
			error_max=maxf(error_max,distance);measured+=1
			print("CONTACT ",id," fraction=",g.door_amount(id)," error_m=",distance," hand=",g.hand.position)
			g.check(distance<.045,"reachable grab anchor remains within 45mm "+id+" step "+str(j))
		g.check(g.door_grasp_point(id).distance_to(prev)>.012,"real mesh moves "+id)
		var rig:Skeleton3D=g.departure.bare_pose.rig
		var shoulder_local:Vector3=g.player.camera.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("UpperArm")).origin))
		g.check(shoulder_local.x>.20 and shoulder_local.y<-.20 and shoulder_local.z<-.12,"shoulder below and to the right of camera "+id)
		if photo_dir!="" and DisplayServer.get_name()!="headless":
			await process_frame;RenderingServer.force_draw(false,0.);await process_frame
			root.get_texture().get_image().save_png(photo_dir.path_join(id+".png"))
		if id=="cabinet":
			g.player.position-=g.player.camera.global_basis.z*-.8;await ticks(4)
			var upper:=rig.find_bone("UpperArm");var lower:=rig.find_bone("Forearm");var palm:=rig.find_bone("Palm")
			var u:=rig.get_bone_global_pose(upper).origin;var l:=rig.get_bone_global_pose(lower).origin;var w:=rig.get_bone_global_pose(palm).origin
			g.check(absf(u.distance_to(l)-rig.get_bone_rest(lower).origin.length())<.001 and absf(l.distance_to(w)-rig.get_bone_rest(palm).origin.length())<.001,"non-stretching arm segments at extended interaction range")
		if id=="lid":action(g,"cancel",true)
		else:action(g,"primary",false)
		await ticks(24)
		g.check(g.drag_id=="" and g.player.look_enabled and not g.hand.visible,"release/cancel restores control "+id)
	# Equip through the same actual interaction flow as the game, then repeat with the winter glove.
	for id in OutpostEquipment.WEAR:
		await g.qa_at(id,"interact","gear_pick")
		if g.departure.gear.held!=id:continue
		await g.qa_direct("primary","");await g.qa_direct("interact","")
	g.check(g.departure.gear.dressed(),"actual winter kit dressed before glove contact")
	g.player.position=Vector3(1.76,0,-1.30);g.player.eye.position=Vector3(0,1.55,0);g.player.aim_at(g.cabin.targets.lid.global_position)
	await ticks(3);g.player.aim_at(g.cabin.targets.lid.global_position);g.selector.clear()
	g.check(g.ray_target()=="lid","physical ray selects lid in winter gear")
	action(g,"primary",true);await ticks(24)
	g.check(g.drag_id=="lid" and g.departure.gear_glove.visible and g.departure.worn_pose.player.assigned_animation=="DoorGrip","actual visible winter glove uses DoorGrip")
	var e:=InputEventMouseMotion.new();e.screen_relative=Vector2(-30.,0.);g._input(e);await ticks(3)
	var distance:float=g.drag_grasp_world().distance_to(g.door_grasp_point("lid"));error_max=maxf(error_max,distance);measured+=1
	print("CONTACT winter_lid error_m=",distance)
	g.check(distance<.045,"winter glove anchor tracks moving lid")
	if photo_dir!="" and DisplayServer.get_name()!="headless":
		await process_frame;RenderingServer.force_draw(false,0.);await process_frame
		root.get_texture().get_image().save_png(photo_dir.path_join("winter_lid.png"))
	action(g,"primary",false);await ticks(24)
	g.check(g.drag_id=="" and g.player.look_enabled,"winter glove release restores movement")
	print("STAGE16_CONTACT ",g.qa_checks-g.qa_fails,"/",g.qa_checks," measurements=",measured," max_error_m=",error_max)
	await g.shutdown(g.qa_fails)
