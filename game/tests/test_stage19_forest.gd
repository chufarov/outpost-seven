extends SceneTree
# Diagnostic and real-render comparison: same external script can run against
# the unmodified stage18 PCK or a later PCK. No simulation FPS claims.
func _initialize()->void:
	call_deferred("run")
func fixture(g:Node)->void:
	g.set_process(false);g.set_physics_process(false)
	g.player.active=false;g.player.look_enabled=false
	g.player.set_process(false);g.player.set_physics_process(false)
	g.state.bed=4;g.alarm_sound.stop()
	g.notice.text="";g.subtitle.text="";g.objective.text="";g.hint.text=""
	g.cross.hide();g.overlay.hide()
	g.cabin.visual_profile.choose(0);g.cabin.apply_visual_settings()
	g.cabin.weather.apply_phase(4,true)
	g.player.eye.position=Vector3(0,1.73,0);g.player.camera.make_current()
	Engine.max_fps=0
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
func transforms(g:Node)->Dictionary:
	var keys:Array[String]=[];var lods:Dictionary={};var groups:=0;var tris:=0;var mono:=0
	for group in g.cabin.forest_groups:
		var mm:MultiMesh=group.node.multimesh
		if mm.instance_count==0:continue
		groups+=1
		if mm.instance_count==1:mono+=1
		var lod:int=group.lod;var var_id:int=group.variant
		lods[lod]=int(lods.get(lod,0))+mm.instance_count
		for i in range(mm.instance_count):
			var t:Transform3D
			if DisplayServer.get_name()=="headless" and group.has("indices"):
				# Dummy rendering backend has no stored GPU transforms.
				# Validate exact tree/bucket CPU membership here; actual
				# renderer tests always read the MultiMesh transform.
				if group.indices.size()!=mm.instance_count:
					push_error("FOREST19 bucket membership count mismatch")
					continue
				var source:Dictionary=g.cabin.forest_instances[int(group.indices[i])]
				t=source.transform
			else:t=mm.get_instance_transform(i)
			keys.append("%d:%.5f:%.5f:%.5f:%.5f:%.5f:%.5f:%.5f:%.5f:%.5f:%.5f:%.5f:%.5f"%[var_id,t.origin.x,t.origin.y,t.origin.z,t.basis.x.x,t.basis.x.y,t.basis.x.z,t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z])
		for i in range(mm.mesh.get_surface_count()):tris+=int(mm.mesh.surface_get_array_index_len(i)/3.)*mm.instance_count
	keys.sort()
	var unique:=0;var last:=""
	for key in keys:
		if key!=last:unique+=1
		last=key
	var origin_hash: String="\n".join(keys).sha256_text()
	return {"count":keys.size(),"unique":unique,"groups":groups,"singleton_groups":mono,"lods":lods,"mesh_tri_sum":tris,"transform_sha256":origin_hash}
func render_sample(n:int,warm:int)->Dictionary:
	for i in range(warm):await RenderingServer.frame_post_draw
	var ms:Array[float]=[];var draws:Array[int]=[];var tris:Array[int]=[]
	var previous:=Time.get_ticks_usec()
	for i in range(n):
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		ms.append(float(now-previous)*.001);previous=now
		draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		tris.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	ms.sort();draws.sort();tris.sort()
	return {"frames":n,"p50_ms":ms[int(ceil(n*.5))-1],"min_ms":ms[0],"max_ms":ms.back(),"draw_calls_p50":draws[int(ceil(n*.5))-1],"primitives_p50":tris[int(ceil(n*.5))-1]}
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g);await process_frame
	fixture(g)
	var out:="";var frames:=10;var warm:=4
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--forest-bench-frames="):frames=clampi(int(arg.trim_prefix("--forest-bench-frames=")),4,100)
	var base:=transforms(g)
	print("FOREST19_BASE ",JSON.stringify(base))
	var checks:=1;var fails:=0
	if base.transform_sha256!="9cc324ddeab1cb5f84f5b1f9976daac720293ab54832755ec0d4ecae9a075de3":fails+=1
	var views:Array=[]
	views.append(["near_cabin",Vector2(9,17),Vector3(12,3,21)])
	views.append(["cabin_forest",Vector2(15,9),Vector3(-12,3,10)])
	for progress in [76.,220.]:
		var p:Vector3=g.cabin.surface.position_at(progress)
		var aim:Vector3=g.cabin.surface.position_at(progress+16.)
		aim.y+=3.1
		views.append(["road_"+str(int(progress)),Vector2(p.x,p.z),aim])
	for v in views:
		var pos2:Vector2=v[1]
		var y:float=g.cabin.surface.height_at(pos2.x,pos2.y)
		g.player.position=Vector3(pos2.x,y+.01,pos2.y)
		g.player.eye.position=Vector3(0,1.73,0)
		g.player.aim_at(v[2]);g.cabin.update_forest(g.player.global_position,999.)
		await process_frame
		var st:=transforms(g)
		checks+=3
		if st.count!=415:fails+=1
		if st.unique!=415:fails+=1
		if st.transform_sha256!=base.transform_sha256:fails+=1
		print("FOREST19_VIEW ",v[0]," ",JSON.stringify(st))
		if DisplayServer.get_name()!="headless" and out!="":
			var on:=await render_sample(frames,warm)
			var im:=root.get_texture().get_image()
			var code:=im.save_png(out+"/"+str(v[0])+".png")
			checks+=1
			if code!=OK:fails+=1
			for group in g.cabin.forest_groups:group.node.visible=false
			var off:=await render_sample(frames,warm)
			for group in g.cabin.forest_groups:group.node.visible=true
			print("FOREST19_RENDER ",v[0]," on=",JSON.stringify(on)," off=",JSON.stringify(off))
	# Travel/jump/four graphics presets, all exact positions and species.
	for profile in range(4):
		g.cabin.visual_profile.choose(profile);g.cabin.apply_visual_settings()
		for progress in [0.,100.,190.,500.,760.,300.,10.]:
			var p:Vector3=g.cabin.surface.position_at(progress)
			g.cabin.update_forest(p,.4)
			var st:=transforms(g)
			checks+=3
			if st.count!=415:fails+=1
			if st.unique!=415:fails+=1
			if st.transform_sha256!=base.transform_sha256:fails+=1
	# Route timing / exact GPU counts above are intentionally separate.
	print("FOREST19_QA ",checks-fails,"/",checks," renderer=",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," viewport=",root.size)
	await g.shutdown(fails)
