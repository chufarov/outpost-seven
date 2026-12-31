extends SceneTree
# Unmodified shader loaded by each exact pack. Matched camera/weather;
# only the wind animation is stopped on the compared frames, not in the game.
func _initialize()->void: call_deferred("run")
func run()->void:
	var out:=""
	var tag:=""
	var profiles:Array[int]=[0,1,2,3]
	var near_only:=false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--tag="):tag=a.trim_prefix("--tag=")
		if a=="--quick":profiles=[0];near_only=true
	assert(not out.is_empty() and not tag.is_empty())
	DirAccess.make_dir_recursive_absolute(out)
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await process_frame
	g.set_process(false);g.set_physics_process(false);g.player.active=false;g.player.look_enabled=false
	g.player.set_process(false);g.player.set_physics_process(false);g.cabin.sled.freeze=true
	g.state.bed=4;g.alarm_sound.stop();g.notice.text="";g.subtitle.text="";g.objective.text="";g.hint.text="";g.cross.hide();g.overlay.hide()
	g.player.eye.position=Vector3(0,1.73,0);g.player.camera.make_current()
	Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var shader:Shader=g.cabin.forest_wind.shader
	print("STAGE32_SHADER ",tag," ",shader.code.sha256_text())
	var views:Array=[["cabin",Vector3(13,0,16),Vector3(-8,2,-1)],["west",Vector3(-12,0,-10),Vector3(-75,2,-18)]]
	for n in [76.,760.]:
		var p:Vector3=g.cabin.surface.position_at(n)
		var q:Vector3=g.cabin.surface.position_at(n+35.)
		views.append(["road"+str(int(n)),p,q+Vector3.UP*1.6])
	var hole:Vector3=g.rescue.opening
	views.append(["lake",hole+Vector3(3.0,0.,4.0),hole])
	var count:=0
	for profile in profiles:
		g.cabin.visual_profile.choose(profile);g.cabin.apply_visual_settings()
		for phase in ([4,5] if profile==0 else [4]):
			g.cabin.weather.apply_phase(phase,true)
			var subset:Array=([views[0],views[2]] if near_only else views) if profile==0 else [views[0],views[2]]
			for v in subset:
				var pos:Vector3=v[1];pos.y=g.cabin.surface.height_at(pos.x,pos.z)+.06
				g.player.position=pos;g.player.aim_at(v[2]);g.cabin.update_forest(pos,999.);g.cabin.update_land_snow(pos,true)
				g.cabin.forest_wind.set_shader_parameter("wind_strength",0.)
				await process_frame
				for i in 8:await RenderingServer.frame_post_draw
				var filename:String=tag+"_"+v[0]+"_p%d_q%d.png"%[phase,profile]
				var im:=root.get_texture().get_image()
				if im==null or im.get_size()!=Vector2i(960,540) or im.save_png(out.path_join(filename))!=OK:push_error("STAGE32_CAPTURE_FAILED "+filename);quit(2);return
				count+=1
				print("STAGE32_CAPTURE ",filename," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," shadow=",g.cabin.sun.shadow_enabled)
	# Diagnostic control only: compare the color pass with sun shadows disabled
	# in both runs. The released scene, and every capture above, preserves shadows.
	g.cabin.visual_profile.choose(0);g.cabin.apply_visual_settings();g.cabin.weather.apply_phase(4,true)
	var control_pos:=Vector3(13,0,16);control_pos.y=g.cabin.surface.height_at(control_pos.x,control_pos.z)+.06
	g.player.position=control_pos;g.player.aim_at(Vector3(-8,2,-1))
	g.cabin.update_forest(control_pos,999.);g.cabin.update_land_snow(control_pos,true)
	g.cabin.forest_wind.set_shader_parameter("wind_strength",0.)
	g.cabin.sun.shadow_enabled=false
	await process_frame
	for i in 8:await RenderingServer.frame_post_draw
	var control:=root.get_texture().get_image()
	if control==null or control.get_size()!=Vector2i(960,540) or control.save_png(out.path_join(tag+"_control_no_sun.png"))!=OK:
		push_error("STAGE32_CONTROL_FAILED");quit(2);return
	g.cabin.sun.shadow_enabled=true
	print("STAGE32_EXACT_CAPTURES ",count," + one control")
	await g.shutdown(0)
