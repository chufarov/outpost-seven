extends SceneTree
# External QA camera, identical coordinate and lighting pairs in exact exported packs.
func _initialize()->void:call_deferred("run")
func shot(camera:Camera3D,eye:Vector3,target:Vector3,file:String)->bool:
	camera.global_position=eye;camera.look_at(target)
	await process_frame
	RenderingServer.force_draw(false,.016)
	await process_frame
	RenderingServer.force_draw(false,.016)
	await process_frame
	var im:=root.get_texture().get_image()
	var ok:=not im.is_empty() and im.save_png(file)==OK
	print("STAGE23_CAPTURE ",file," ",ok)
	return ok
func run()->void:
	var dir:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):dir=arg.trim_prefix("--capture-dir=")
	if dir.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(dir)
	RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.set_process(false);g.set_physics_process(false);g.player.set_process(false);g.player.set_physics_process(false);g.player.active=false;g.overlay.hide();g.alarm_sound.stop()
	g.cabin.set_interior_light(true);g.cabin.set_zone_light({"bedside":true,"kitchen":true,"desk":true})
	var cam:=Camera3D.new();g.add_child(cam);cam.fov=62.;cam.near=.04;cam.far=350.;cam.make_current()
	var current:bool=g.cabin.has_node("fridge_door_stage23")
	var good:=await shot(cam,Vector3(.28,1.43,.57),Vector3(-.57,.96,-1.85),dir.path_join("01_kitchen.png"))
	good=await shot(cam,Vector3(1.,1.34,.04),Vector3(2.10,.65,-1.62),dir.path_join("02_drawers.png")) and good
	good=await shot(cam,Vector3(.08,1.60,.32),Vector3(-2.50,1.0,-1.5),dir.path_join("03_sleep.png")) and good
	good=await shot(cam,Vector3(2.45,1.5,.25),Vector3(4.0,1.12,1.61),dir.path_join("04_entry.png")) and good
	if current:
		g.household.fridge_open=true;g.household.fridge_fraction=1.
		g.household.drawer_open.drawer_2=true;g.household.drawer_fraction.drawer_2=1.
		g.household.drawer_open.drawer_4=true;g.household.drawer_fraction.drawer_4=1.
		g.cabin.household_world.update(g.household,g.player,true)
		good=await shot(cam,Vector3(.28,1.43,.57),Vector3(-.57,.96,-1.85),dir.path_join("05_fridge_open.png")) and good
		good=await shot(cam,Vector3(1.,1.34,.04),Vector3(2.10,.65,-1.62),dir.path_join("06_drawers_open.png")) and good
		g.household.commit("house_serve");g.cabin.household_world.update(g.household,g.player,true)
		good=await shot(cam,Vector3(.57,1.49,-1.305),Vector3(.50,.99,-1.82),dir.path_join("07_breakfast.png")) and good
		good=await shot(cam,Vector3(-3.4,1.53,.65),Vector3(-4.05,1.44,.64),dir.path_join("08_thermostat.png")) and good
		good=await shot(cam,Vector3(-3.15,1.27,.68),Vector3(-3.265,.90,1.225),dir.path_join("09_weather.png")) and good
	await g.shutdown(0 if good else 1)
