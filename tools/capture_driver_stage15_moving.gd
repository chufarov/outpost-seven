extends SceneTree
# Real game mount, equipped hands, physics-controlled ride; optional true viewport PNG.
func _initialize()->void:call_deferred("run")
func run()->void:
	RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.save_path="user://stage10_driver_qa.json"
	await g.qa_direct("stand","")
	for id in OutpostEquipment.WEAR:
		await g.qa_at(id,"interact","gear_pick")
		if g.departure.gear.held!=id:continue
		await g.qa_direct("primary","")
		await g.qa_direct("interact","")
	await g.qa_at("dash_snow","primary","clear_dash_snow")
	await g.qa_at("mount","place","gear_mount")
	await g.wait_idle()
	g.send_action("ride_view")
	for i in range(45):await physics_frame
	g.check(g.departure.riding and g.departure.mount_remaining<=0.,"real mount completed")
	var s:OutpostSnowmobile=g.cabin.sled
	var p:=s.global_position
	g.send_action("interact");g.send_action("ignition")
	g.send_action("primary",true)
	for i in range(60):await physics_frame
	g.send_action("primary",false)
	g.check(s.engine_on and s.tether and s.ignition,"actual ignition sequence")
	g.send_action("stand")
	g.check(not s.parking,"parking brake released")
	g.send_action("lights")
	g.departure.qa_override=true
	# Use actual road-following physics to get away from the cabin and its obstacles.
	var first_progress:float=g.cabin.surface.nearest(s.global_position).progress
	var route:Dictionary=await g.qa_drive_to(first_progress+35.,1800)
	g.check(route.ok and route.distance>20.,"physical approach to open road")
	p=s.global_position
	var progress:float=g.cabin.surface.nearest(p).progress
	var target:=g.cabin.surface.position_at(progress+15.) as Vector3
	var direction:=(target-p).slide(Vector3.UP).normalized()
	var front:=s.global_basis.z.slide(Vector3.UP).normalized()
	var steer:=clampf(atan2(front.cross(direction).dot(Vector3.UP),front.dot(direction))*1.35,-1.,1.)
	s.set_commands(1.,0.,steer)
	for i in range(150):
		await physics_frame
		if s.speed_ms>2. and s.global_position.distance_to(p)>1.5:break
	await process_frame
	g.check(s.speed_ms>1. and s.global_position.distance_to(p)>1.,"actually driving, not parked")
	check_pose(g,"straight")
	# Screenshot from the actual game while moving, only when rendering is available.
	var capture:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):capture=arg.trim_prefix("--capture=")
	if capture!="" and DisplayServer.get_name()!="headless":
		RenderingServer.force_draw(false,0.);await process_frame;RenderingServer.force_draw(false,0.)
		var img:=root.get_texture().get_image()
		if img!=null and not img.is_empty():img.save_png(capture);print("CAPTURE real moving viewport ",capture," speed=",s.speed_ms)
	s.set_commands(.5,0.,.85)
	for i in range(35):await physics_frame
	await process_frame
	check_pose(g,"left")
	s.set_commands(.5,0.,-.85)
	for i in range(55):await physics_frame
	await process_frame
	check_pose(g,"right")
	s.set_commands(0.,1.,0.)
	for i in range(140):await physics_frame
	g.departure.qa_override=false
	print("STAGE10_DRIVER ",g.qa_checks-g.qa_fails,"/",g.qa_checks)
	await g.shutdown(g.qa_fails)

func check_pose(g:Node,label:String)->void:
	var cam:Camera3D=g.cabin.sled.ride_camera
	var viewport:=cam.get_viewport().get_visible_rect()
	var errors:Array[float]=g.departure.driver_arm_error
	print("POSE ",label," errors=",errors," speed=",g.cabin.sled.speed_ms," camera=",cam.global_position," size=",viewport.size)
	for i in range(2):
		var h:Node3D=g.departure.ride_hands[i]
		var side:="R" if i==0 else "L"
		g.check(h.is_visible_in_tree() and errors[i]<.035,label+" "+side+" sleeve and hand reachable")
		var points:Array[Vector3]=[]
		if g.cabin.stage09_hand_preview and is_instance_valid(g.departure.driver_rigs[i]):
			var sk:Skeleton3D=g.departure.driver_rigs[i]
			points=[sk.to_global(sk.get_bone_global_pose(sk.find_bone("Palm")).origin),sk.to_global(sk.get_bone_global_pose(sk.find_bone("Forearm")).origin),sk.to_global(sk.get_bone_global_pose(sk.find_bone("UpperArm")).origin)]
		else:
			var sk:Skeleton3D=g.body.skeleton
			points=[sk.to_global(sk.get_bone_global_pose(g.body.bones["hand_"+side]).origin),sk.to_global(sk.get_bone_global_pose(g.body.bones["lower_"+side]).origin),sk.to_global(sk.get_bone_global_pose(g.body.bones["upper_"+side]).origin)]
		for j in range(points.size()):
			var screen:=cam.unproject_position(points[j]);print("PROJECT ",label," ",side," ",j," ",screen," world=",points[j]," local=",cam.to_local(points[j])," sled_local=",g.cabin.sled.to_local(points[j]))
			g.check(not cam.is_position_behind(points[j]) and viewport.has_point(screen),label+" "+side+" "+(["wrist","elbow","shoulder"][j])+" in actual camera view")
