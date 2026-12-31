extends SceneTree
# Actual Main cabin, gear, mount, collision, orbit, route, view toggle, dismount.
func _initialize()->void:call_deferred("run")
func run()->void:
	var capture:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):capture=arg.trim_prefix("--capture=")
	if capture!="":RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.save_path="user://stage12_camera_qa.json"
	await g.qa_direct("stand","")
	for id in OutpostEquipment.WEAR:
		await g.qa_at(id,"interact","gear_pick")
		if g.departure.gear.held!=id:continue
		await g.qa_direct("primary","")
		await g.qa_direct("interact","")
	await g.qa_at("dash_snow","primary","clear_dash_snow")
	var s:OutpostSnowmobile=g.cabin.sled
	# Mount using the same actual interaction; inspect every camera interpolation frame.
	var mount_samples:Array[Vector3]=[]
	var observer:=func():
		if g.departure.riding and g.departure.mount_remaining>0.:mount_samples.append(s.ride_camera.global_position)
	physics_frame.connect(observer)
	await g.qa_at("mount","place","gear_mount")
	physics_frame.disconnect(observer)
	var mount_max:=0.
	for i in range(1,mount_samples.size()):mount_max=maxf(mount_max,mount_samples[i].distance_to(mount_samples[i-1]))
	print("MOUNT_TRACE samples=",mount_samples.size()," max_step_m=",mount_max)
	g.check(mount_samples.size()>=30 and mount_max<.45,"mount interpolates over many frames without a camera jump")
	g.check(g.departure.riding and g.departure.third_person and s.ride_camera.current,"mount defaults to third person")
	await g.wait_idle()
	g.check(g.departure.mount_remaining<=0. and g.body.rider_head_visible,"seated third person head visible")
	g.check(is_instance_valid(g.body.worn_helmet) and g.body.worn_helmet.visible,"worn helmet appears in rider view")
	g.check(g.headlamp.get_parent()==s.driver_lamp_anchor,"headlamp stays with rider, not chase camera")
	var focus:=s.global_position+Vector3.UP*.86
	var dist:=s.ride_camera.global_position.distance_to(focus)
	var direction:=(focus-s.ride_camera.global_position).normalized()
	g.check(dist>3.0 and dist<5.4 and (-s.ride_camera.global_basis.z).dot(direction)>.96,"rear chase camera frames rider")
	# Place an actual collision body behind snowmobile; camera boom must retract.
	var wall:=StaticBody3D.new();wall.collision_layer=1;wall.collision_mask=0;g.add_child(wall)
	var sh:=BoxShape3D.new();sh.size=Vector3(10,4,.28)
	var c:=CollisionShape3D.new();c.shape=sh;wall.add_child(c)
	var forward:=s.global_basis.z.slide(Vector3.UP).normalized()
	wall.global_position=s.global_position-forward*2.+Vector3.UP*1.1;wall.global_rotation.y=atan2(forward.x,forward.z)
	for i in range(25):await physics_frame
	var near_dist:=s.ride_camera.global_position.distance_to(focus)
	g.check(near_dist<dist-1.0,"collision boom retracts before blocker")
	var ray:=PhysicsRayQueryParameters3D.create(focus,s.ride_camera.global_position,1,[s.get_rid()])
	g.check(g.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"camera stays on rider side of wall")
	wall.queue_free()
	for i in range(40):await physics_frame
	g.check(s.ride_camera.global_position.distance_to(focus)>dist-.35,"boom smoothly restores when clear")
	# Orbit via real input then center again.
	var yaw_before:float=g.departure.look_yaw
	var motion:=InputEventMouseMotion.new();motion.screen_relative=Vector2(230,0)
	g.departure.input(motion)
	for i in range(25):await physics_frame
	g.check(absf(g.departure.look_yaw-yaw_before)>.15,"mouse orbits camera independent of vehicle")
	g.send_action("recenter")
	for i in range(55):await physics_frame
	g.check(absf(g.departure.look_yaw)<.01,"C centers chase smoothly")
	g.send_action("ride_view")
	var prev:=s.ride_camera.global_position
	var max_step:=0.
	for i in range(55):
		await physics_frame
		max_step=maxf(max_step,prev.distance_to(s.ride_camera.global_position))
		prev=s.ride_camera.global_position
	g.check(not g.departure.third_person and g.departure.view_remaining<=0. and not g.body.rider_head_visible,"B returns to first person without visible head")
	g.check(s.ride_camera.global_position.distance_to(s.camera_pivot.global_position)<.01,"first-person exact eye position")
	g.check(max_step<.50,"camera interpolation does not jump")
	g.send_action("ride_view")
	for i in range(55):await physics_frame
	g.check(g.departure.third_person and g.body.rider_head_visible,"B returns to chase")
	g.send_action("interact");g.send_action("ignition");g.send_action("primary",true)
	for i in range(60):await physics_frame
	g.send_action("primary",false);g.send_action("stand");g.send_action("lights")
	g.headlamp.set_mode(1)
	g.departure.qa_override=true
	var progress0:float=g.cabin.surface.nearest(s.global_position).progress
	var route:Dictionary=await g.qa_drive_to(progress0+35.,1800)
	g.check(route.ok and route.distance>20.,"physical approach to open road")
	var p:=s.global_position
	var progress:float=g.cabin.surface.nearest(p).progress
	var target:=g.cabin.surface.position_at(progress+15.) as Vector3
	var move:=(target-p).slide(Vector3.UP).normalized()
	var steer:=clampf(atan2(s.global_basis.z.slide(Vector3.UP).normalized().cross(move).dot(Vector3.UP),s.global_basis.z.slide(Vector3.UP).normalized().dot(move))*1.35,-1.,1.)
	s.set_commands(1.,0.,steer)
	for i in range(150):
		await physics_frame
		if s.speed_ms>2. and s.global_position.distance_to(p)>1.5:break
	await process_frame
	g.check(s.speed_ms>1. and s.global_position.distance_to(p)>1.,"actual third-person ride moving")
	var rider:=s.global_position+Vector3.UP*.85
	var camera:=s.ride_camera
	g.check(not camera.is_position_behind(rider) and root.get_visible_rect().has_point(camera.unproject_position(rider)),"rider remains in chase frame")
	if capture!="" and DisplayServer.get_name()!="headless":
		RenderingServer.render_loop_enabled=true
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		if img!=null and not img.is_empty():img.save_png(capture);print("CAPTURE moving third person speed=",s.speed_ms)
		RenderingServer.render_loop_enabled=false
	s.set_commands(0.,1.,0.)
	for i in range(180):await physics_frame
	g.departure.qa_override=false
	g.send_action("stand");g.send_action("ignition");g.send_action("interact");g.send_action("place")
	await g.wait_idle()
	g.check(not g.departure.riding and g.player.camera.current and not g.body.rider_head_visible,"dismount returns smoothly to walking first person")
	print("STAGE12_CAMERA ",g.qa_checks-g.qa_fails,"/",g.qa_checks)
	await g.shutdown(g.qa_fails)
