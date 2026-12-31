extends SceneTree
# Structural + paired visual checks for the new forest understory. A view
# manifest records actual plant/camera positions, then the same external
# script captures the previous PCK at the identical coordinates.
var checks:=0
var fails:=0
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		fails+=1
		push_error("STAGE30_FAIL "+label)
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
	Engine.max_fps=0
	var out:=""
	var manifest:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--views="):manifest=arg.trim_prefix("--views=")
	var scrub:Node3D=g.cabin.get_node_or_null("WinterUnderstory")
	var views:Array=[]
	if scrub!=null:
		var transforms:Array[Transform3D]=[]
		var max_ground_error:=0.
		var ground_hits:=0
		await physics_frame
		await physics_frame
		var tri_count:=0
		var mesh_ids:Dictionary={}
		var mat_ids:Dictionary={}
		for patch in scrub.get_children():
			var mm:MultiMesh=patch.multimesh
			var planted:Array=patch.get_meta("planted")
			ck(planted.size()==mm.instance_count and mm.instance_count>0,"batch count")
			ck(patch.visibility_range_end==100. and patch.visibility_range_end_margin==7.,"culling")
			ck(mm.mesh.get_surface_count()==1,"single draw surface")
			mesh_ids[mm.mesh.get_rid()]=true
			mat_ids[patch.material_override.get_rid()]=true
			tri_count+=mm.instance_count*int(mm.mesh.surface_get_array_index_len(0)/3.)
			for t:Transform3D in planted:
				var p:Vector3=t.origin
				ck(float(g.cabin.surface.nearest(p).distance)>=7.2 and p.z<=810. and Vector2(p.x,p.z).length()>=8.5,"scrub off road, outside rescue")
				ck(absf(p.y-g.cabin.surface.height_at(p.x,p.z)+.060)<.002,"root at source snow surface")
				ck(transforms.all(func(other:Transform3D)->bool:return other.origin.distance_to(p)>=1.15),"no overlapping crowns")
				var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.7,p-Vector3.UP*.7,1)
				var hit:Dictionary=g.cabin.get_world_3d().direct_space_state.intersect_ray(ray)
				if not hit.is_empty():
					ground_hits+=1
					max_ground_error=maxf(max_ground_error,absf(float(hit.position.y)-p.y))
					ck(p.y-float(hit.position.y)<.045 and float(hit.position.y)-p.y<.22,"buried root measured by physical ray")
				else:ck(false,"root actual ground collision missing")
				transforms.append(t)
		ck(mesh_ids.size()==3 and mat_ids.size()==1,"three reusable mesh RIDs, one mat RID")
		ck(scrub.find_children("*","CollisionObject3D",true,false).is_empty(),"preserve original traversable collision world")
		ck(transforms.size()>=60 and transforms.size()<=170,"sparse natural brush groups, hard count budget")
		ck(tri_count<=115000,"hard submitted triangle budget")
		print("STAGE30_GROUND ",ground_hits," max_error_m=",max_ground_error)
		print("STAGE30_SCRUB ",transforms.size()," plants ",scrub.get_child_count()," groups ",tri_count," tris ",mesh_ids.size()," meshes ",mat_ids.size()," material")
		# Individual camera positions are based on actual new plants, not
		# arranged for a separate renderer. Compare baseline at same positions.
		if manifest!="" and not FileAccess.file_exists(manifest):
			for search_progress in [20.,76.,220.,500.]:
				var center:Vector3=g.cabin.surface.position_at(search_progress)
				var plants:=transforms.duplicate()
				plants.sort_custom(func(a:Transform3D,b:Transform3D)->bool:return a.origin.distance_squared_to(center)<b.origin.distance_squared_to(center))
				var p:Vector3=plants[0].origin
				var direction:Vector3=(center-p).slide(Vector3.UP).normalized()
				var eye_pos:=p+direction*2.7
				eye_pos.y=g.cabin.surface.height_at(eye_pos.x,eye_pos.z)+.03
				var target:=p+Vector3.UP*.43
				views.append({"name":"understory_"+str(int(search_progress)),"p":[eye_pos.x,eye_pos.y,eye_pos.z],"target":[target.x,target.y,target.z]})
			var f:=FileAccess.open(manifest,FileAccess.WRITE)
			f.store_string(JSON.stringify(views))
	if manifest!="" and FileAccess.file_exists(manifest):
		views=JSON.parse_string(FileAccess.get_file_as_string(manifest))
	if out!="" and DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(out)
		for v in views:
			var p:=Vector3(float(v.p[0]),float(v.p[1]),float(v.p[2]))
			var target:=Vector3(float(v.target[0]),float(v.target[1]),float(v.target[2]))
			g.player.position=p
			g.player.aim_at(target);g.cabin.update_forest(p,999.)
			await process_frame
			for i in 6:await RenderingServer.frame_post_draw
			var ms:Array[float]=[]
			var begin:=Time.get_ticks_usec()
			for i in 12:
				await RenderingServer.frame_post_draw
				var n:=Time.get_ticks_usec()
				ms.append((n-begin)*.001);begin=n
			ms.sort()
			var im:=root.get_texture().get_image()
			ck(im.save_png(out.path_join(v.name+".png"))==OK,"actual view "+v.name)
			print("STAGE30_VIEW ",v.name," median_ms=",ms[5]," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	print("STAGE30_QA ",checks-fails,"/",checks)
	await g.shutdown(0 if fails==0 else 1)
