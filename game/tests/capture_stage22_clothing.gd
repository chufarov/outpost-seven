extends SceneTree
# Actual rig, same view and illumination; prepared weather inputs are explicit QA fixtures.
func _initialize()->void:call_deferred("run")
func shot(g:Node,c:Camera3D,out:String,name:String)->void:
	await process_frame;RenderingServer.force_draw(false,0.);await process_frame
	print("STAGE22_VIEW ",name," ",root.get_texture().get_image().save_png(out.path_join(name+".png")))
func run()->void:
	var out:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless" or out.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(out);RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.state.bed=4;g.player.active=false;g.alarm_sound.stop();g.overlay.hide();g.set_process(false);g.set_physics_process(false);g.player.set_physics_process(false)
	for item in OutpostEquipment.WEAR:g.departure.gear.slots[item]="worn"
	g.body.update_outfit(g.departure.gear.slots);g.body.visible=true;g.body.display_body=true;g.body.set_rider_head_visible(true)
	var p:=Vector3(10.,0.,9.);p.y=g.cabin.surface.height_at(p.x,p.z)+.035;g.player.position=p;g.player.rotation.y=0.;g.cabin.weather.apply_phase(4,true)
	var c:=Camera3D.new();c.fov=52.;c.near=.04;c.far=750.;g.add_child(c);c.make_current();await process_frame
	var centre:Vector3=g.body.global_position+Vector3.UP*.94;c.global_position=centre+Vector3(1.05,.08,2.4);c.look_at(centre,Vector3.UP);g.cabin.update_forest(c.global_position,999.)
	g.body.weather_tick(.26,0.,0.,g.departure.gear);await shot(g,c,out,"dry_back")
	g.departure.gear.tick_clothing(90.,true,.92,true);g.body.weather_tick(.26,g.departure.gear.snow_cover,g.departure.gear.wetness,g.departure.gear);await shot(g,c,out,"snow_wet_back")
	g.departure.gear.tick_clothing(90.,true,.92,true);g.body.weather_tick(.26,g.departure.gear.snow_cover,g.departure.gear.wetness,g.departure.gear);await shot(g,c,out,"heavy_exposure_back")
	c.global_position=centre+Vector3(-1.3,.12,-2.35);c.look_at(centre,Vector3.UP);g.cabin.update_forest(c.global_position,999.);await shot(g,c,out,"heavy_exposure_front")
	g.departure.gear.tick_clothing(120.,false,0.,false);g.body.weather_tick(.26,g.departure.gear.snow_cover,g.departure.gear.wetness,g.departure.gear);await shot(g,c,out,"thawing_front")
	await g.shutdown(0)
