extends SceneTree
# Run with a real renderer, the untouched previous PCK and the new game path.
# Identical coordinates, camera direction, phase, quality and resolution.
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false);g.set_physics_process(false)
	g.player.active=false;g.player.look_enabled=false
	g.player.set_process(false);g.player.set_physics_process(false)
	g.state.bed=4;g.alarm_sound.stop()
	g.notice.text="";g.subtitle.text="";g.objective.text="";g.hint.text=""
	g.cross.hide();g.overlay.hide()
	g.cabin.visual_profile.choose(0);g.cabin.apply_visual_settings()
	g.cabin.weather.apply_phase(4,true)
	g.player.eye.position=Vector3(0,1.73,0);g.player.camera.make_current()
	var out:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			out=arg.trim_prefix("--capture-dir=")
	var checks:=0;var fails:=0
	var count:=0
	for group in g.cabin.forest_groups:
		count+=group.node.multimesh.instance_count
	print("FOREST_DATA ",g.cabin.forest_meshes.size()," meshes ",g.cabin.forest_groups.size()," spatial groups ",count," instances")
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
		g.player.aim_at(v[2])
		g.cabin.update_forest(g.player.global_position,999.)
		await process_frame
		var lods:Dictionary={}
		var tris:=0;var active_count:=0
		for group in g.cabin.forest_groups:
			var mm:MultiMesh=group.node.multimesh
			var lod:int=group.lod
			lods[lod]=int(lods.get(lod,0))+mm.instance_count
			active_count+=mm.instance_count
			for i in range(mm.mesh.get_surface_count()):
				tris+=int(mm.mesh.surface_get_array_index_len(i)/3.)*mm.instance_count
		checks+=1
		if active_count!=count:fails+=1
		print("FOREST_VIEW ",v[0]," instances=",active_count," lods=",lods," total_submitted_mesh_triangles=",tris)
		if out!="" and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var im:=root.get_texture().get_image()
			if im!=null and not im.is_empty():
				var code:=im.save_png(out+"/"+str(v[0])+".png")
				print("FOREST_CAPTURE ",v[0]," ",im.get_size()," code ",code)
				checks+=1
				if code!=OK:fails+=1
			else:fails+=1
	if g.cabin.forest_meshes.size()==24:
		for i in range(8):
			var tri:Array[int]=[]
			for lod in range(3):
				var mesh:Mesh=g.cabin.forest_meshes[lod*8+i]
				checks+=1
				if mesh.get_surface_count()!=1:fails+=1
				tri.append(int(mesh.surface_get_array_index_len(0)/3.))
			checks+=1
			if not (tri[0]>tri[1] and tri[1]>tri[2] and tri[2]<1500):fails+=1
			print("FOREST_VARIANT ",i," triangle_count ",tri)
	print("FOREST_QA ",checks-fails,"/",checks," renderer=",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name())
	await g.shutdown(fails)
