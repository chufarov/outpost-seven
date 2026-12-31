extends SceneTree
# External fixture shared by release and candidate PCK. No fixed FPS.
func _initialize()->void:
	call_deferred("run")

func capture_group(out:String,label:String,w:Node)->void:
	# Synchronous draws in one simulation step. A duplicate draw detects any
	# time-dependent scene noise before hiding *only* the actual emitters.
	var snow:CPUParticles3D=w.snow
	var drift:CPUParticles3D=w.get_node_or_null("GroundDrift")
	RenderingServer.force_draw(false,0.0)
	var a:=root.get_texture().get_image()
	a.save_png(out.path_join(label+"_on.png"))
	RenderingServer.force_draw(false,0.0)
	var b:=root.get_texture().get_image()
	b.save_png(out.path_join(label+"_repeat.png"))
	snow.hide()
	if drift:drift.hide()
	RenderingServer.force_draw(false,0.0)
	root.get_texture().get_image().save_png(out.path_join(label+"_off.png"))
	snow.show()
	if drift:drift.show()

func sample(n:int)->Dictionary:
	for i in range(10):await RenderingServer.frame_post_draw
	var ms:Array[float]=[]
	var draws:Array[int]=[]
	var tris:Array[int]=[]
	var previous:=Time.get_ticks_usec()
	for i in range(n):
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		ms.append(float(now-previous)*0.001)
		previous=now
		draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		tris.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	var ordered:=ms.duplicate()
	ordered.sort();draws.sort();tris.sort()
	var total:float=ordered.reduce(func(a,b):return a+b,0.0)
	return {"n":n,"durations_ms":ms,"mean_fps":1000.*n/total,"p50_ms":ordered[ceili(n*.5)-1],"p95_ms":ordered[ceili(n*.95)-1],"max_ms":ordered.back(),"median_draw_calls":draws[ceili(n*.5)-1],"median_primitives":tris[ceili(n*.5)-1]}

func run()->void:
	var out:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless" or out.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	seed(21741)
	var g=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g);await physics_frame
	g.set_process(false);g.set_physics_process(false)
	g.player.active=false;g.player.set_process(false);g.player.set_physics_process(false)
	g.state.bed=4;g.alarm_sound.stop();g.overlay.hide()
	g.cabin.sled.freeze=true;g.cabin.sled.set_lamp(true)
	g.cabin.visual_profile.choose(0);g.cabin.apply_visual_settings()
	var w=g.cabin.weather
	var c:=Camera3D.new();c.fov=65.;c.near=.04;c.far=750.;g.add_child(c);c.make_current()
	var s=g.cabin.sled
	c.global_position=s.to_global(Vector3(3.5,1.35,3.8))
	c.look_at(s.to_global(Vector3(0,.15,0)),Vector3.UP)
	g.cabin.update_forest(c.global_position,999.)
	w.apply_phase(4,true)
	# Exercise the game's real weather tick, including old and new emitter paths.
	w.tick(.3,g.state,g.departure.gear,true,c,false)
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var report=await sample(30)
	var drift=w.get_node_or_null("GroundDrift")
	report.merge({"adapter":RenderingServer.get_video_adapter_name(),"camera":str(c.global_transform),"phase":w.phase,"outdoor_snow":w.snow.emitting,"outdoor_drift":drift.emitting if drift else false,"viewport":str(root.get_texture().get_size()),"snowfall":w.snowfall,"graphics_profile":g.cabin.visual_profile.index,"window_mode":"windowed"})
	print("WEATHER_LIVE ", JSON.stringify(report))
	capture_group(out,"outdoor",w)
	c.global_position=Vector3(1.7,1.58,1.2);c.look_at(Vector3(-2.2,1.15,-1.7),Vector3.UP)
	g.cabin.set_interior_light(true)
	w.tick(.3,g.state,g.departure.gear,true,c,true)
	# Allow previously spawned outdoor particles time to expire.
	var t:=Time.get_ticks_msec()
	while Time.get_ticks_msec()-t<5500:await RenderingServer.frame_post_draw
	capture_group(out,"inside",w)
	report.merge({"indoor_snow":w.snow.emitting,"indoor_drift":drift.emitting if drift else false,"indoor_emitter_position":str(w.snow.global_position),"indoor_extents":str(w.snow.emission_box_extents)})
	var f:=FileAccess.open(out.path_join("results.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"  "));f.close()
	print("WEATHER_RECORDED ",out)
	await g.shutdown(0)
