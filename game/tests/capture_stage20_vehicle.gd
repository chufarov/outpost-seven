extends SceneTree
# Real Godot vehicle meshes in the Main world, identical camera coordinates
# for prior and new versions. Neutral inspection intentionally changes light,
# separately from the ordinary in-game dusk (not a Blender render).
func _initialize()->void:call_deferred("run")
func shot(g:Node,c:Camera3D,s:Node,label:String,offset:Vector3,target:Vector3,out:String)->void:
	c.global_position=s.to_global(offset);c.look_at(s.to_global(target),Vector3.UP)
	g.cabin.update_forest(c.global_position,999.)
	await process_frame
	RenderingServer.force_draw(false,0.);await process_frame
	var im:=root.get_texture().get_image();var ok:=im.save_png(out.path_join(label+".png"))
	print("NR700_VIEW ",label," ",im.get_size()," exit=",ok)
func run()->void:
	var out:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vehicle-photos="):out=a.trim_prefix("--vehicle-photos=")
	if DisplayServer.get_name()=="headless" or out=="":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.state.bed=4;g.player.active=false;g.alarm_sound.stop();g.overlay.hide()
	g.cabin.weather.apply_phase(4,true)
	var s=g.cabin.sled
	for i in range(60):await physics_frame
	g.set_process(false);g.set_physics_process(false);g.player.set_process(false);g.player.set_physics_process(false)
	s.freeze=true
	var c:=Camera3D.new();c.fov=52.;c.near=.04;c.far=750.;g.add_child(c);c.make_current()
	s.set_lamp(true)
	await shot(g,c,s,"dusk_front",Vector3(3.5,1.35,3.8),Vector3(0,.15,0),out)
	await shot(g,c,s,"dusk_rear",Vector3(-3.3,1.7,-3.5),Vector3(0,.2,0),out)
	# Neutral artistic inspection: same camera and light on both exact versions.
	g.cabin.weather.set_process(false)
	g.cabin.sun.light_color=Color(.92,.93,1);g.cabin.sun.light_energy=.78
	g.cabin.sky_env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	g.cabin.sky_env.ambient_light_color=Color(.80,.83,.88);g.cabin.sky_env.ambient_light_energy=.68
	g.cabin.sky_env.fog_enabled=false
	g.cabin.sky_env.background_mode=Environment.BG_COLOR;g.cabin.sky_env.background_color=Color(.32,.35,.39)
	g.cabin.sky_env.tonemap_exposure=1.
	await shot(g,c,s,"neutral_front",Vector3(3.5,1.35,3.8),Vector3(0,.15,0),out)
	await shot(g,c,s,"neutral_side",Vector3(4.5,1.12,-.2),Vector3(0,.17,0),out)
	await shot(g,c,s,"neutral_rear",Vector3(-3.3,1.7,-3.5),Vector3(0,.2,0),out)
	await shot(g,c,s,"neutral_suspension",Vector3(1.45,.25,1.33),Vector3(.32,-.22,.75),out)
	await g.shutdown(0)
