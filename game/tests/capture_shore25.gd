extends SceneTree
# Fixed actual mission, unchanged camera/exposure across old and new exact packs.
func _initialize()->void:call_deferred("run")
func run()->void:
	var dir:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):dir=arg.trim_prefix("--capture-dir=")
	if dir.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(dir);RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	var r=g.rescue;var q:Vector3=r.opening
	g.departure.gear.arrived=true;g.player.position=r.bank;g.player.active=false;g.overlay.hide();g.alarm_sound.stop()
	g.refresh();r.ensure_scene();r.tick(.016)
	g.set_process(false);g.set_physics_process(false);g.player.set_process(false);g.player.set_physics_process(false)
	var cam:=Camera3D.new();g.add_child(cam);cam.fov=52.;cam.near=.04;cam.far=350.;cam.make_current()
	var good:=true
	for spec in [["shoreline",Vector3(-3.2,1.8,-19.8),Vector3(-.2,.1,.0)],["standing",Vector3(1.8,1.65,-4.8),Vector3(0,.1,0)],["approach",Vector3(-.6,.7,-3.1),Vector3(0,.1,0)],["rim",Vector3(.70,1.08,-1.92),Vector3(.28,0,-.47)]]:
		cam.global_position=q+Vector3(spec[1]);cam.look_at(q+Vector3(spec[2]))
		for i in 3:
			await process_frame;RenderingServer.force_draw(false,.016)
		var im:=root.get_texture().get_image()
		good=not im.is_empty() and im.save_png(dir.path_join(str(spec[0])+".png"))==OK and good
	print("STAGE25_OPENING_CAPTURE ",good)
	await g.shutdown(0 if good else 1)
