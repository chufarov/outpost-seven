extends SceneTree
# Exact mounted Stage30 scene and actual imported candidate-pack textures.
# Change only three texture handles and the shared snow fragment code,
# preserving every route mask, collision, profile and renderer slot.
const NAMES=["snow_color","snow_normal","packed_normal"]
const FILES=["valley_ground_snow_albedo.png","valley_ground_snow_normal.png","valley_road_packed_normal.png"]
const SHADERS=["", "#define SNOW_ECONOMY\n", "#define SNOW_FAR\n"]
const OTHER=["route_distance","macro_map","rock_map","route_origin","route_size"]
var out:=""
var candidate_pack:=""
var quality:=0
var phase_filter:int=-1
var only_views:PackedStringArray=[]
var baseline_shaders:Array[Shader]=[]
var candidate_shaders:Array[Shader]=[]
var old_tex:Array[Texture2D]=[]
var new_tex:Array[Texture2D]=[]
var other_params:Array[Dictionary]=[]
var land:Array[ShaderMaterial]=[]
var lake:ShaderMaterial
func _initialize()->void:call_deferred("run")
func find_lake(n:Node)->ShaderMaterial:
	if n is MeshInstance3D and n.material_override is ShaderMaterial:
		var m:ShaderMaterial=n.material_override
		if m.shader.resource_path.ends_with("lake_surface_25.gdshader"):return m
	for c in n.get_children():
		var m:=find_lake(c)
		if m!=null:return m
	return null
func variant(use_new:bool)->void:
	for i in land.size():
		var m:=land[i]
		m.shader=candidate_shaders[i] if use_new else baseline_shaders[i]
		for k in other_params[i]:m.set_shader_parameter(k,other_params[i][k])
		for j in (1 if i==2 else 3):m.set_shader_parameter(NAMES[j],new_tex[j] if use_new else old_tex[j])
	if lake!=null:
		lake.set_shader_parameter("powder_color",new_tex[0] if use_new else old_tex[0])
		lake.set_shader_parameter("grain_normal",new_tex[1] if use_new else old_tex[1])
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--candidate-pack="):candidate_pack=a.trim_prefix("--candidate-pack=")
		if a.begins_with("--benchmark-profile="):quality=int(a.trim_prefix("--benchmark-profile="))
		if a.begins_with("--phase="):phase_filter=int(a.trim_prefix("--phase="))
		if a.begins_with("--only-views="):only_views=a.trim_prefix("--only-views=").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	var g=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g);await process_frame
	g.set_process(false);g.set_physics_process(false);g.player.active=false;g.player.look_enabled=false
	g.player.set_process(false);g.player.set_physics_process(false);g.cabin.sled.freeze=true
	g.state.bed=4;g.alarm_sound.stop();g.notice.text="";g.subtitle.text="";g.objective.text="";g.hint.text="";g.cross.hide();g.overlay.hide()
	g.cabin.visual_profile.choose(quality);g.cabin.apply_visual_settings()
	g.player.eye.position=Vector3(0,1.73,0);g.player.camera.make_current()
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	land=g.cabin.land_snow_materials
	var base_common:=FileAccess.get_file_as_string("res://graphics/world_snow_common.gdshaderinc")
	for i in land.size():
		var bs:=Shader.new();bs.code="shader_type spatial;\nrender_mode diffuse_burley, specular_schlick_ggx;\n"+SHADERS[i]+base_common
		baseline_shaders.append(bs)
		var p:Dictionary={}
		for k in OTHER:p[k]=land[i].get_shader_parameter(k)
		other_params.append(p)
	for j in 3:old_tex.append(land[0].get_shader_parameter(NAMES[j]))
	if not ProjectSettings.load_resource_pack(candidate_pack,true):push_error("SNOW_CANDIDATE_MOUNT_FAILED");quit(2);return
	var common:=FileAccess.get_file_as_string("res://graphics/world_snow_common.gdshaderinc")
	if common==base_common:push_error("SNOW_CANDIDATE_SHADER_NOT_CHANGED");quit(2);return
	print("SNOW_SHADER_DIGEST base=",base_common.sha256_text()," candidate=",common.sha256_text())
	for i in land.size():
		var shader:=Shader.new();shader.code="shader_type spatial;\nrender_mode diffuse_burley, specular_schlick_ggx;\n"+SHADERS[i]+common
		candidate_shaders.append(shader)
	for j in 3:
		var tex:=ResourceLoader.load("res://assets/"+FILES[j],"Texture2D",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as Texture2D
		if tex==null or tex.get_width()!=512 or tex.get_height()!=512:push_error("SNOW_CANDIDATE_TEXTURE_INVALID");quit(2);return
		var im:=tex.get_image();var old_im:Image=old_tex[j].get_image()
		if im==null or old_im==null or not im.has_mipmaps() or im.get_data()==old_im.get_data():push_error("SNOW_CANDIDATE_TEXTURE_NOT_CHANGED");quit(2);return
		var h1:=HashingContext.new();h1.start(HashingContext.HASH_SHA256);h1.update(old_im.get_data())
		var h2:=HashingContext.new();h2.start(HashingContext.HASH_SHA256);h2.update(im.get_data())
		print("SNOW_EXACT_TEXTURE ",FILES[j]," bytes_old=",old_im.get_data().size()," bytes_new=",im.get_data().size()," old=",h1.finish().hex_encode()," new=",h2.finish().hex_encode())
		new_tex.append(tex)
	lake=find_lake(g.cabin)
	print("SNOW_RENDER_CONFIG adapter=",RenderingServer.get_video_adapter_name()," size=",root.size," sectors=",g.cabin.land_snow_sectors.size()," lake=",lake!=null)
	var views:Array=[["cabin_forest",Vector3(13,0,16),Vector3(-8,2,-1)],["cabin_west",Vector3(-12,0,-10),Vector3(-75,2,-18)]]
	for n in [76.,760.]:
		var p:Vector3=g.cabin.surface.position_at(n)
		var target:Vector3=g.cabin.surface.position_at(n+35.)
		views.append(["road_"+str(int(n)),p,target+Vector3.UP*1.6])
	# Nearby road shoulder aimed down, where granular shading is most noticeable.
	var p:Vector3=g.cabin.surface.position_at(76.);var q:Vector3=g.cabin.surface.position_at(83.)
	var side:=Vector3.UP.cross((q-p).slide(Vector3.UP).normalized())
	views.append(["shoulder",p+side*2.7,q+side*3.4-Vector3.UP*.1])
	for phase in ([4,5] if phase_filter<0 else [phase_filter]):
		g.cabin.weather.apply_phase(phase,true)
		for v in views:
			if not only_views.is_empty() and not str(v[0]) in only_views:continue
			var pos:Vector3=v[1];pos.y=g.cabin.surface.height_at(pos.x,pos.z)+.06
			g.player.position=pos;g.player.aim_at(v[2]);g.cabin.update_forest(pos,999.);g.cabin.update_land_snow(pos,true)
			await process_frame
			var label:String=v[0]+"_p"+str(phase)
			for i in 8:await RenderingServer.frame_post_draw
			for rep in 4:
				var tag:String=["A","B","B","A"][rep]
				variant(tag=="B")
				for i in 8:await RenderingServer.frame_post_draw
				var ms:Array[float]=[];var draws:Array[int]=[];var prim:Array[int]=[]
				var begin:=Time.get_ticks_usec()
				for k in 18:
					await RenderingServer.frame_post_draw
					var now:=Time.get_ticks_usec();ms.append(float(now-begin)*.001);begin=now
					draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
					prim.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
				ms.sort();draws.sort();prim.sort()
				root.get_texture().get_image().save_png(out.path_join(label+"_"+tag+str(rep)+".png"))
				print("SNOW_ABBA ",label," ",tag," ",rep," ",JSON.stringify({"p50_ms":median(ms),"p95_ms":ms[17],"draws_p50":draws[8],"primitives_p50":prim[8],"frames":18}))
	await g.shutdown(0)
func median(a:Array[float])->float:return (a[8]+a[9])*.5
