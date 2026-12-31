extends SceneTree
# Diagnostic only: replay the same authored rescue states, static cameras and
# weather; measure actual rendered intervals and process RAM. Not a native GPU
# benchmark and not a manual/real-time full day traversal.
const TEAM=preload("res://missions/day_01/rescue_team_scene.gd")
var g:Node
var c:Camera3D
var dest:String
var rows:Array=[]
var graphical:=true
func _initialize()->void:call_deferred("run")
func memory()->Dictionary:
	var r:Dictionary={}
	# procfs reports zero file size; read the actual running game's status
	# via cat with an explicit PID. This is diagnostic only and never runs in
	# normal gameplay or on Windows.
	if OS.get_name()=="Linux":
		for suffix in ["status","smaps_rollup"]:
			var lines:Array=[]
			if OS.execute("/bin/cat",["/proc/%d/%s"%[OS.get_process_id(),suffix]],lines,false)==0 and not lines.is_empty():
				for l in String(lines[0]).split("\n"):
					var fields:=l.split(":")
					if fields.size()==2 and fields[0] in ["VmRSS","VmHWM","Pss","Private_Clean","Private_Dirty","Rss"]:
						r[fields[0]+"_KiB"]=int(fields[1].strip_edges().split(" ")[0])
	r["engine_static_bytes"]=OS.get_static_memory_usage()
	r["render_memory_estimate_bytes"]=Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	r["nodes"]=Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	r["resources"]=Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
	r["objects"]=Performance.get_monitor(Performance.OBJECT_COUNT)
	return r
func sample(name:String,pos:Vector3,target:Vector3,phase:int)->void:
	c.global_position=pos;c.look_at(target,Vector3.UP)
	g.cabin.weather.apply_phase(phase,true);g.cabin.update_forest(pos,999.);g.cabin.update_land_snow(pos,true)
	await process_frame
	var ms:Array[float]=[]
	var draws:Array[float]=[];var tris:Array[float]=[]
	if graphical:
		RenderingServer.render_loop_enabled=true
		for i in 12:await RenderingServer.frame_post_draw
		var prev:=Time.get_ticks_usec()
		for i in 24:
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec();ms.append(float(now-prev)*.001);prev=now
			draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME));tris.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	else:
		for i in 24:await process_frame
	var row:=memory()
	row["name"]=name;row["rescue_loaded"]=g.rescue.scene_loaded
	row["rescuer_count"]=g.rescue.responders.size()
	if graphical:
		row["raw_frame_ms"]=ms
		draws.sort();tris.sort();row["median_draws"]=draws[12];row["median_primitives"]=tris[12]
		var total:=0.;for x in ms:total+=x
		row["fps"]=24000./total
		root.get_texture().get_image().save_png(dest.path_join(name+".png"))
		RenderingServer.render_loop_enabled=false
	rows.append(row)
	print("RESCUE_LIFETIME ",JSON.stringify(row))
func run()->void:
	for item in OS.get_cmdline_user_args():
		if item.begins_with("--capture-dir="):dest=item.trim_prefix("--capture-dir=")
	if dest.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(dest)
	graphical=DisplayServer.get_name()!="headless"
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.state.bed=4;g.player.active=false;g.alarm_sound.stop();g.overlay.hide()
	g.set_process(false);g.set_physics_process(false);g.player.set_process(false);g.player.set_physics_process(false)
	g.cabin.sled.freeze=true;g.cabin.visual_profile.choose(0);g.cabin.apply_visual_settings()
	Engine.max_fps=0
	if graphical:DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	c=Camera3D.new();c.fov=65.;c.near=.04;c.far=1250.;g.add_child(c);c.make_current()
	g.cabin.set_interior_light(true)
	var r:OutpostLakeRescue=g.rescue
	await sample("01_home_before",Vector3(1.7,1.58,1.2),Vector3(2.4,1.15,-1.7),1)
	g.departure.gear.arrived=true
	g.player.position=r.bank+Vector3(2.5,0,-4.)
	r.ensure_scene();r.stage=r.HANDOFF;r.pulls=r.PULL_STEPS;r.attempts=1;r.team_time=r.TEAM_DELAY;r.transfer_time=0.;r.refresh()
	r.tick(0.)
	await sample("02_crew_arrived",r.bank+Vector3(4.,1.8,-5.),r.team_wait+Vector3.UP*.66,5)
	# Valid completed state after the authored evacuation clock ended.
	r.stage=r.COMPLETE;r.transfer_time=TEAM.GONE;r.refresh();r.tick(0.)
	await sample("03_empty_bank",r.bank+Vector3(2.4,1.85,-4.),r.opening+Vector3.UP*.3,5)
	g.departure.gear.returned=true;g.player.position=Vector3(1.7,0,1.2)
	r.tick(0.)
	for i in 8:await process_frame
	await sample("04_returned_home",Vector3(1.7,1.58,1.2),Vector3(2.4,1.15,-1.7),6)
	g.player.position=r.bank+Vector3(2.4,0,-4.);r.tick(0.)
	for i in 8:await process_frame
	await sample("05_revisit_bank",r.bank+Vector3(2.4,1.85,-4.),r.opening+Vector3.UP*.3,5)
	g.player.position=Vector3(1.7,0,1.2);r.tick(0.)
	for i in 8:await process_frame
	await sample("06_return_again",Vector3(1.7,1.58,1.2),Vector3(2.4,1.15,-1.7),6)
	var output:=FileAccess.open(dest.path_join("results.json"),FileAccess.WRITE)
	output.store_string(JSON.stringify({"scope":"matched stationary graphical frames after staged authored states; not a full playthrough","renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"rows":rows},"\t"))
	output.close()
	RenderingServer.render_loop_enabled=true
	await g.shutdown(0)
