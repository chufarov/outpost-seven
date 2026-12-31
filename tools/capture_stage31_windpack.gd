extends SceneTree
# Exact source / pack camera capture, no shader or material substitutions.
func _initialize()->void:call_deferred("run")
func run()->void:
	var out:="";var prefix:="";var profiles:Array[int]=[0]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--tag="):prefix=a.trim_prefix("--tag=")
		if a=="--all-profiles":profiles=[0,1,2,3]
	DirAccess.make_dir_recursive_absolute(out)
	var g=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g);await process_frame
	g.set_process(false);g.set_physics_process(false);g.player.active=false;g.player.look_enabled=false
	g.player.set_process(false);g.player.set_physics_process(false);g.cabin.sled.freeze=true
	g.state.bed=4;g.alarm_sound.stop();g.notice.text="";g.subtitle.text="";g.objective.text="";g.hint.text="";g.cross.hide();g.overlay.hide()
	g.player.eye.position=Vector3(0,1.73,0);g.player.camera.make_current()
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var m:ShaderMaterial=g.cabin.land_snow_materials[0]
	var count:=0
	for k in ["snow_color","snow_normal","packed_normal"]:
		var tex:Texture2D=m.get_shader_parameter(k)
		var im:Image=tex.get_image()
		if tex.get_width()!=512 or tex.get_height()!=512 or im==null or not im.has_mipmaps():push_error("SNOW_TEXTURE_INVALID "+k);quit(2);return
		count+=1
		print("SNOW_TEXTURE ",k," size=",im.get_size()," format=",im.get_format()," mipmaps=",im.get_mipmap_count()," resource=",tex.resource_path)
	var views:Array=[["cabin_forest",Vector3(13,0,16),Vector3(-8,2,-1)],["cabin_west",Vector3(-12,0,-10),Vector3(-75,2,-18)]]
	for n in [76.,760.]:
		var p:Vector3=g.cabin.surface.position_at(n)
		var target:Vector3=g.cabin.surface.position_at(n+35.)
		views.append(["road_"+str(int(n)),p,target+Vector3.UP*1.6])
	var p:Vector3=g.cabin.surface.position_at(76.);var q:Vector3=g.cabin.surface.position_at(83.)
	var side:=Vector3.UP.cross((q-p).slide(Vector3.UP).normalized())
	views.append(["shoulder",p+side*2.7,q+side*3.4-Vector3.UP*.1])
	var hole:Vector3=g.rescue.opening
	views.append(["lake",hole+Vector3(3.0,0.,4.0),hole])
	for profile in profiles:
		g.cabin.visual_profile.choose(profile);g.cabin.apply_visual_settings()
		for phase in ([4,5] if profile==0 else [5]):
			g.cabin.weather.apply_phase(phase,true)
			for v in (views if profile==0 else [views[0],views[2],views[5]]):
				var pos:Vector3=v[1];pos.y=g.cabin.surface.height_at(pos.x,pos.z)+.06
				g.player.position=pos;g.player.aim_at(v[2]);g.cabin.update_forest(pos,999.);g.cabin.update_land_snow(pos,true)
				await process_frame
				for i in 12:await RenderingServer.frame_post_draw
				var filename:String=prefix+"_"+v[0]+"_p"+str(phase)+"_q"+str(profile)+".png"
				var im:=root.get_texture().get_image()
				if im==null or im.get_size()!=Vector2i(960,540) or im.save_png(out.path_join(filename))!=OK:push_error("SNOW_CAPTURE_FAILED "+filename);quit(2);return
				count+=1
				print("SNOW_CAPTURE ",filename," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	print("STAGE31_CAPTURE ",count,"/",(24 if profiles.size()==4 else 15))
	await g.shutdown(0)
