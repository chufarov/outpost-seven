extends SceneTree
const SHADER="res://graphics/alpine_surface.gdshader"
const IMPORTED="res://assets/alpine_backdrop.glb"
const MEASURE=12
var path_out:=""
var label_text:=""
var next_pack:=""
var is_quick:=false
func _initialize()->void:call_deferred("run")
func med(sorted:Array)->float:
	var i:=sorted.size()/2
	return .5*(float(sorted[i-1])+float(sorted[i]))
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):path_out=arg.trim_prefix("--frames=")
		if arg.begins_with("--tag="):label_text=arg.trim_prefix("--tag=")
		if arg.begins_with("--candidate-pack="):next_pack=arg.trim_prefix("--candidate-pack=")
		if arg=="--quick":is_quick=true
	assert(not path_out.is_empty() and not label_text.is_empty())
	DirAccess.make_dir_recursive_absolute(path_out)
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await process_frame
	g.set_process(false);g.set_physics_process(false);g.player.active=false;g.player.look_enabled=false
	g.player.set_process(false);g.player.set_physics_process(false);g.cabin.sled.freeze=true
	g.state.bed=4;g.alarm_sound.stop();g.notice.text="";g.subtitle.text="";g.objective.text="";g.hint.text="";g.cross.hide();g.overlay.hide()
	g.player.eye.position=Vector3(0,1.73,0);g.player.camera.make_current()
	Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var mountain:MeshInstance3D=g.cabin.find_mesh(g.cabin.get_node("alpine_backdrop"))
	var before:Mesh=mountain.mesh
	var material:ShaderMaterial=mountain.material_override
	var before_material:ShaderMaterial=material
	var after:Mesh
	var after_material:ShaderMaterial
	var original_code:=FileAccess.get_file_as_string(SHADER)
	assert(material.shader.code.sha256_text()==original_code.sha256_text())
	print("STAGE33_SHADER ",label_text," ",original_code.sha256_text())
	if not next_pack.is_empty():
		assert(ProjectSettings.load_resource_pack(next_pack,true))
		var new_code:=FileAccess.get_file_as_string(SHADER)
		assert(new_code.sha256_text()!=original_code.sha256_text())
		var packed:=ResourceLoader.load(IMPORTED,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
		assert(packed!=null)
		var replacement:=packed.instantiate()
		after=g.cabin.find_mesh(replacement).mesh
		replacement.free()
		assert(after.get_faces()!=before.get_faces())
		assert(after.get_faces().size()==before.get_faces().size())
		assert(after.get_surface_count()==1)
		after_material=ShaderMaterial.new()
		after_material.shader=Shader.new();after_material.shader.code=new_code
		for k in ["rock_map","macro_map"]:
			after_material.set_shader_parameter(k,material.get_shader_parameter(k))
		var mesh_hash:=HashingContext.new();mesh_hash.start(HashingContext.HASH_SHA256);mesh_hash.update(after.get_faces().to_byte_array())
		print("STAGE33_ABBA_ASSETS ",original_code.sha256_text()," ",new_code.sha256_text()," ",mesh_hash.finish().hex_encode())
	var c:=Vector3(13.,0.,16.)
	var road76:Vector3=g.cabin.surface.position_at(76.)
	var road760:Vector3=g.cabin.surface.position_at(760.)
	var q:Vector3=g.rescue.opening
	var views:Array=[
		["cabin",c,Vector3(-8.,2.,-1.),4,0],
		["road760",road760,g.cabin.surface.position_at(795.)+Vector3.UP*4.6,4,0],
		["lake",q+Vector3(-3.2,0.,-19.8),q+Vector3(2.,4.5,70.),4,0],
		["west",Vector3(-12.,0.,-10.),Vector3(-75.,4.,-18.),5,0],
		["road76",road76,g.cabin.surface.position_at(111.)+Vector3.UP*3.0,5,0],
		["lake",q+Vector3(-3.2,0.,-19.8),q+Vector3(2.,4.5,70.),5,0],
		["cabin",c,Vector3(-8.,2.,-1.),4,3],
		["lake",q+Vector3(-3.2,0.,-19.8),q+Vector3(2.,4.5,70.),4,3]]
	var cam:=g.player.camera as Camera3D
	for j in views.size():
		var v:Array=views[j]
		if is_quick and j>2:break
		if not next_pack.is_empty() and j not in [0,1,2,7]:continue
		g.cabin.visual_profile.choose(v[4]);g.cabin.apply_visual_settings()
		g.cabin.weather.apply_phase(v[3],true)
		var pos:Vector3=v[1];pos.y=g.cabin.surface.height_at(pos.x,pos.z)+.06
		g.player.position=pos;g.player.aim_at(v[2])
		g.cabin.update_forest(pos,999.);g.cabin.update_land_snow(pos,true)
		g.cabin.forest_wind.set_shader_parameter("wind_strength",0.)
		await process_frame
		for i in 6:await RenderingServer.frame_post_draw
		var name:String=v[0]+"_p%d_q%d"%[v[3],v[4]]
		if next_pack.is_empty():
			var im:=root.get_texture().get_image()
			assert(im!=null and im.get_size()==Vector2i(960,540))
			assert(im.save_png(path_out.path_join(label_text+"_"+name+".png"))==OK)
			print("STAGE33_CAPTURE ",label_text," ",name," cam=",cam.global_transform," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			continue
		for b in 4:
			var candidate:bool=b in [1,2]
			mountain.mesh=after if candidate else before
			mountain.material_override=after_material if candidate else before_material
			for i in 6:await RenderingServer.frame_post_draw
			var elapsed:Array[float]=[];var draws:Array[int]=[];var prim:Array[int]=[]
			var start:=Time.get_ticks_usec()
			for i in MEASURE:
				await RenderingServer.frame_post_draw
				var now:=Time.get_ticks_usec()
				elapsed.append((now-start)*.001);start=now
				draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
				prim.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
			elapsed.sort();draws.sort();prim.sort()
			print("STAGE33_ABBA ",name," ","B" if candidate else "A"," ",b," ",JSON.stringify({"p50_ms":med(elapsed),"p95_ms":elapsed[-1],"draws_p50":med(draws),"primitives_p50":med(prim),"frames":MEASURE}))
	await g.shutdown(0)
