extends SceneTree
# Paired deterministic views. Far plane matches the selected runtime profile,
# unlike the (350m) shoreline close-ups deliberately dedicated to the rescue work.
func _initialize()->void: call_deferred("run")
func run()->void:
	var dir:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):dir=arg.trim_prefix("--capture-dir=")
	if dir.is_empty() or DisplayServer.get_name()=="headless": quit(2);return
	DirAccess.make_dir_recursive_absolute(dir);RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	var r=g.rescue;var q:Vector3=r.opening
	g.departure.gear.arrived=true;g.player.position=r.bank;g.player.active=false;g.overlay.hide();g.alarm_sound.stop()
	g.refresh();r.ensure_scene();r.tick(.016)
	g.set_process(false);g.set_physics_process(false);g.player.set_process(false);g.player.set_physics_process(false)
	var cam:=Camera3D.new();g.add_child(cam);cam.fov=61.;cam.near=.04;cam.far=g.player.camera.far;cam.make_current()
	var good:=true
	var highland:Vector3=g.cabin.surface.position_at(g.cabin.surface.length*.66)
	var cabin_view:=Vector3(-19.,2.8,-18.)
	for spec in [["from_bank",q+Vector3(-3.2,1.8,-19.8),q+Vector3(10,3.,80.)],["from_pass",highland+Vector3(.1,2.1,0),highland+Vector3(17,4,110)],["from_cabin",cabin_view,Vector3(2.,2.,3.)]]:
		cam.global_position=spec[1];cam.look_at(spec[2])
		for i in 3: await process_frame;RenderingServer.force_draw(false,.016)
		var im:=root.get_texture().get_image()
		good=not im.is_empty() and im.save_png(dir.path_join(str(spec[0])+".png"))==OK and good
	print("STAGE26_SKYLINE_CAPTURE ",good,"; camera far ",cam.far)
	await g.shutdown(0 if good else 1)
