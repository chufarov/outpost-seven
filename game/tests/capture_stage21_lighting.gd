extends SceneTree
# Compare the same camera transforms, narrative phase and quality against both PCKs.
func _initialize()->void:call_deferred("run")
func shot(g:Node,c:Camera3D,origin:Vector3,target:Vector3,label:String,out:String)->void:
	c.global_position=origin;c.look_at(target,Vector3.UP)
	g.cabin.update_forest(origin,999.)
	await process_frame
	RenderingServer.force_draw(false,0.);await process_frame
	var image:=root.get_texture().get_image()
	print("STAGE21_VIEW ",label," ", image.get_size()," save=",image.save_png(out.path_join(label+".png")))
func run()->void:
	var out:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless" or out.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.state.bed=4;g.player.active=false;g.alarm_sound.stop();g.overlay.hide()
	g.set_process(false);g.set_physics_process(false);g.player.set_process(false);g.player.set_physics_process(false)
	g.cabin.sled.freeze=true
	g.cabin.visual_profile.choose(0);g.cabin.apply_visual_settings()
	var c:=Camera3D.new();c.fov=65.;c.near=.04;c.far=750.;g.add_child(c);c.make_current()
	g.cabin.weather.apply_phase(1,true);g.cabin.set_interior_light(false)
	await shot(g,c,Vector3(1.7,1.58,1.2),Vector3(-2.2,1.15,-1.7),"cabin_off",out)
	g.cabin.set_interior_light(true)
	await shot(g,c,Vector3(1.7,1.58,1.2),Vector3(-2.2,1.15,-1.7),"cabin_on",out)
	g.cabin.weather.apply_phase(4,true)
	var s=g.cabin.sled;s.set_lamp(true)
	await shot(g,c,s.to_global(Vector3(3.5,1.35,3.8)),s.to_global(Vector3(0,.15,0)),"sled_dusk",out)
	g.cabin.weather.apply_phase(6,true);g.cabin.porch.visible=true
	await shot(g,c,Vector3(14,g.cabin.surface.height_at(14,17)+1.9,17),Vector3(0,3.7,0),"house_night",out)
	await shot(g,c,Vector3(14,g.cabin.surface.height_at(14,17)+1.9,17),Vector3(14,14,-30),"north_aurora",out)
	await g.shutdown(0)
