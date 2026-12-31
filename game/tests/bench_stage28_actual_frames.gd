extends SceneTree
# Diagnostic route: rendered stationary/in-world camera positions, not a played
# full day. No fixed FPS and no GPU claims for software render adapters.
var destination: String
var frames := 45
var warm := 8
var rows: Array = []
func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): destination=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--sample-frames="): frames=clampi(int(arg.trim_prefix("--sample-frames=")),10,300)
	call_deferred("run")
func sample(g:Node,c:Camera3D,name:String,pos:Vector3,target:Vector3,phase:int)->void:
	RenderingServer.render_loop_enabled=false
	c.global_position=pos;c.look_at(target,Vector3.UP)
	g.cabin.weather.apply_phase(phase,true)
	g.cabin.update_forest(pos,999.)
	g.cabin.update_land_snow(pos,true)
	await process_frame
	RenderingServer.render_loop_enabled=true
	for i in warm:await RenderingServer.frame_post_draw
	var ms:Array[float]=[]
	var before:=Time.get_ticks_usec()
	var draws:Array[float]=[];var tris:Array[float]=[]
	for i in frames:
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		ms.append(float(now-before)*.001);before=now
		draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		tris.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var sorted:=ms.duplicate();sorted.sort()
	var total:=0.;var over:=0
	for v in ms:
		total+=v
		if v>=50.:over+=1
	draws.sort();tris.sort()
	var row:Dictionary={"scene":name,"samples":frames,"fps":1000.*frames/total,"slowest_1pct_mean_fps":1000./_slow_mean(sorted),"p50_ms":sorted[int(ceil(frames*.5))-1],"p95_ms":sorted[int(ceil(frames*.95))-1],"p99_ms":sorted[int(ceil(frames*.99))-1],"max_ms":sorted.back(),"frames_over_50ms":over,"draw_calls_median":draws[frames/2],"primitives_median":tris[frames/2],"objects":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),"renderer_memory_estimate_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),"static_engine_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),"raw_frame_ms":ms}
	rows.append(row);print("STAGE28_SAMPLE ",JSON.stringify(row))
	var im:=root.get_texture().get_image();im.save_png(destination.path_join(name+".png"))
	RenderingServer.render_loop_enabled=false
func _slow_mean(sorted:Array)->float:
	var count:=maxi(1,int(ceil(sorted.size()*.01)))
	var total:=0.
	for i in count:total+=float(sorted[sorted.size()-1-i])
	return total/count
func run()->void:
	if DisplayServer.get_name()=="headless" or destination.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(destination)
	var t:=Time.get_ticks_usec()
	RenderingServer.render_loop_enabled=false
	var g:Node=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	var load_ms:=float(Time.get_ticks_usec()-t)*.001
	g.state.bed=4;g.player.active=false;g.alarm_sound.stop();g.overlay.hide()
	g.set_process(false);g.set_physics_process(false);g.player.set_process(false);g.player.set_physics_process(false)
	g.cabin.sled.freeze=true
	g.cabin.visual_profile.choose(0);g.cabin.apply_visual_settings()
	Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var c:=Camera3D.new();c.fov=65.;c.near=.04;c.far=1250.;g.add_child(c);c.make_current()
	g.cabin.set_interior_light(true)
	await sample(g,c,"01_bedroom",Vector3(-2.2,1.52,-.65),Vector3(-3.2,.72,-1.7),1)
	await sample(g,c,"02_window",Vector3(.1,1.62,.65),Vector3(0,1.4,11),1)
	await sample(g,c,"03_kitchen",Vector3(1.7,1.58,1.2),Vector3(2.4,1.15,-1.7),1)
	await sample(g,c,"04_sled",g.cabin.sled.to_global(Vector3(3.5,1.35,3.8)),g.cabin.sled.to_global(Vector3(0,.15,0)),4)
	var p:Vector3=g.cabin.surface.position_at(82.);var q:Vector3=g.cabin.surface.position_at(98.)
	await sample(g,c,"05_forest",p+Vector3.UP*1.73,q+Vector3.UP*.8,4)
	p=g.cabin.surface.position_at(350.);q=g.cabin.surface.position_at(367.)
	await sample(g,c,"06_route",p+Vector3.UP*2.7,q+Vector3.UP*.6,4)
	g.rescue.ensure_scene()
	await sample(g,c,"07_bank",g.rescue.bank+Vector3(2.4,1.85,-4.),g.rescue.opening+Vector3.UP*.3,5)
	await sample(g,c,"08_ice",g.rescue.bank+Vector3(0,1.73,-.8),g.rescue.opening+Vector3.UP*.1,5)
	await sample(g,c,"09_night_home",Vector3(14,g.cabin.surface.height_at(14,17)+1.9,17),Vector3(0,3.7,0),6)
	await sample(g,c,"10_aurora",Vector3(14,g.cabin.surface.height_at(14,17)+1.9,17),Vector3(14,14,-30),6)
	var file:=FileAccess.open(destination.path_join("results.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"scope":"stationary staged real graphical frames; no fixed fps, no GPU performance claims; 1% low sample is only as many frames as recorded; no input-driven route timing","adapter":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),"window":[root.size.x,root.size.y],"startup_scene_ms":load_ms,"rows":rows},"\t"))
	file.close()
	RenderingServer.render_loop_enabled=true
	await g.shutdown(0)
