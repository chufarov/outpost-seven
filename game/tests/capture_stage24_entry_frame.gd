extends SceneTree
# Same actual mission lighting and camera with an original release PCK or new export.
func _initialize()->void:call_deferred("run")
func run()->void:
	var dir:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):dir=arg.trim_prefix("--capture-dir=")
	if dir.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(dir);RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.set_process(false);g.set_physics_process(false);g.player.set_process(false);g.player.set_physics_process(false)
	g.player.position=Vector3(0,0,-1.2);g.overlay.hide();g.alarm_sound.stop()
	g.cabin.set_interior_light(true);g.cabin.set_zone_light({"bedside":true,"kitchen":true,"desk":true})
	var cam:=Camera3D.new();g.add_child(cam);cam.fov=56.;cam.near=.04;cam.far=350.;cam.make_current()
	var good:=true
	for spec in [["entry_closed",Vector3(1.5,1.46,.56),Vector3(4.10,1.26,.62),0.],
			["header",Vector3(2.86,1.74,1.14),Vector3(4.10,1.97,.59),0.],
			["entry_open",Vector3(1.60,1.49,.57),Vector3(4.10,1.18,.62),1.],
			["outside",Vector3(6.6,1.38,1.56),Vector3(4.1,1.19,.67),0.]]:
		g.set_door_amount("entry",spec[3])
		cam.global_position=spec[1];cam.look_at(spec[2])
		for i in 3:
			await process_frame;RenderingServer.force_draw(false,.016)
		var im:=root.get_texture().get_image()
		good=not im.is_empty() and im.save_png(dir.path_join(str(spec[0])+".png"))==OK and good
	print("STAGE24_ENTRY_RENDER ",good)
	await g.shutdown(0 if good else 1)
