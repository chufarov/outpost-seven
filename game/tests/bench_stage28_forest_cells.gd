extends SceneTree
# Same source trees/LOD/camera; vary ONLY far-cell grouping.
var rows:Array=[]
var out:=""
func _initialize()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
	call_deferred("run")
func set_cell(g:Node,cell:float,p:Vector3)->void:
	for tree in g.cabin.forest_instances:
		var t:Transform3D=tree.transform
		tree.keys[2]="2:%d:%d:%d"%[int(tree.variant),int(floor(t.origin.x/cell)),int(floor(t.origin.z/cell))]
	g.cabin.update_forest(p,999.)
func test(g:Node,c:Camera3D,name:String,cell:float,rep:int)->void:
	RenderingServer.render_loop_enabled=false
	set_cell(g,cell,c.global_position)
	await process_frame
	RenderingServer.render_loop_enabled=true
	for i in 7:await RenderingServer.frame_post_draw
	var ms:Array[float]=[];var prev:=Time.get_ticks_usec()
	for i in 20:
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec();ms.append(float(now-prev)*.001);prev=now
	var elapsed:=0.
	for x in ms:elapsed+=x
	ms.sort()
	var result:Dictionary={"scene":name,"cell":cell,"rep":rep,"fps":20000./elapsed,"p95_ms":ms[18],"groups":g.cabin.forest_groups.size(),"draws":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"tris":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)}
	rows.append(result);print("CELLS ",JSON.stringify(result))
	if rep==0:root.get_texture().get_image().save_png(out.path_join("%s_%d.png"%[name,int(cell)]))
	RenderingServer.render_loop_enabled=false
func run()->void:
	if DisplayServer.get_name()=="headless" or out.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	var g:Node=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.state.bed=4;g.player.active=false;g.alarm_sound.stop();g.overlay.hide()
	g.set_process(false);g.set_physics_process(false);g.player.set_process(false);g.player.set_physics_process(false);g.cabin.sled.freeze=true
	g.cabin.visual_profile.choose(0);g.cabin.apply_visual_settings();g.cabin.weather.apply_phase(4,true)
	Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var c:=Camera3D.new();c.fov=65.;c.near=.04;c.far=1250.;g.add_child(c);c.make_current()
	for p in [20.,82.,350.]:
		var a:Vector3=g.cabin.surface.position_at(p);var b:Vector3=g.cabin.surface.position_at(p+16.)
		c.global_position=a+Vector3.UP*2.7;c.look_at(b+Vector3.UP*.8)
		for rep in 2:
			var order:=[72.,108.,128.] if rep==0 else [128.,108.,72.]
			for cell in order:await test(g,c,"route_%d"%int(p),cell,rep)
	var f:=FileAccess.open(out.path_join("results.json"),FileAccess.WRITE);f.store_string(JSON.stringify(rows,"\t"));f.close()
	RenderingServer.render_loop_enabled=true
	await g.shutdown(0)
