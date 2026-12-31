extends SceneTree
# Actual main scene, normal gear/mount/start, camera looks at in-world LCD.
func _initialize()->void:call_deferred("run")
func shot(path:String)->void:
	if DisplayServer.get_name()=="headless" or path=="":return
	await process_frame;RenderingServer.force_draw(false,0.);await process_frame
	var im:=root.get_texture().get_image()
	if im!=null:im.save_png(path)
	RenderingServer.render_loop_enabled=false
func run()->void:
	RenderingServer.render_loop_enabled=false
	var output:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.save_path="user://stage20_dashboard_capture.json"
	await g.qa_direct("stand","")
	for id in OutpostEquipment.WEAR:
		await g.qa_at(id,"interact","gear_pick")
		if g.departure.gear.held!=id:continue
		await g.qa_direct("primary","");await g.qa_direct("interact","")
	await g.qa_at("dash_snow","primary","clear_dash_snow");await g.qa_at("mount","place","gear_mount");await g.wait_idle()
	var s:OutpostSnowmobile=g.cabin.sled
	g.send_action("vehicle_engine");g.send_action("lights");g.send_action("ride_view")
	for i in range(60):await physics_frame
	g.check(s.engine_on and not g.departure.third_person and s.dashboard.is_visible_in_tree(),"actual player first-person with powered dashboard")
	var dir:=s.camera_pivot.global_basis.inverse()*(s.dashboard.global_position-s.camera_pivot.global_position).normalized()
	g.departure.look_pitch=clampf(atan2(dir.y,-dir.z),-1.20,.65)
	for i in range(30):await physics_frame
	g.check(not s.ride_camera.is_position_behind(s.dashboard.global_position) and root.get_visible_rect().has_point(s.ride_camera.unproject_position(s.dashboard.global_position)),"physical dashboard is in actual seated eye view")
	g.overlay.hide()
	if output!="":await shot(output.path_join("01_dashboard_parked.png"))
	g.overlay.show();g.departure.qa_override=true;s.parking=false
	var progress0:float=g.cabin.surface.nearest(s.global_position).progress
	var route:Dictionary=await g.qa_drive_to(progress0+35.,1800)
	g.check(route.ok and route.distance>20.,"physical approach to open road")
	s.set_commands(.75,0.,0.)
	for i in range(180):
		await physics_frame
		if s.speed_ms>3.5:break
	g.check(s.speed_ms>.7 and s.dashboard.odometer_m>20.,"physical moving dashboard data")
	g.overlay.hide()
	if output!="":await shot(output.path_join("02_dashboard_moving.png"))
	print("STAGE20_DASHBOARD_CAPTURE ",g.qa_checks-g.qa_fails,"/",g.qa_checks," ",s.dashboard.values)
	await g.shutdown(g.qa_fails)
