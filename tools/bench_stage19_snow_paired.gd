extends SceneTree
# Controlled paired render run on the exact Stage18 PCK. Neither models nor
# environment nor camera changes between the two shader variants.
func _initialize()->void:call_deferred("run")
var rows:Array=[]
var directory:=""
var variants:Array[Shader]=[]
var params:Dictionary={}
var near_mat:ShaderMaterial
var far_mat:ShaderMaterial
var surfaces:Array[MeshInstance3D]=[]
func gather(n:Node)->void:
	if n is MeshInstance3D:surfaces.append(n)
	for c in n.get_children():
		if not c is StaticBody3D:gather(c)
func sample(g:Node,cam:Camera3D,mat:ShaderMaterial,tag:String,view:String,repetition:int,n:int)->void:
	for m in surfaces:
		if tag=="baseline":
			m.material_override=mat
			continue
		var b:=m.global_transform*m.get_aabb()
		var p:=cam.global_position
		var distance:=Vector2(p.x-clampf(p.x,b.position.x,b.end.x),p.z-clampf(p.z,b.position.z,b.end.z)).length()
		m.material_override=far_mat if distance>64. else near_mat
	for i in range(12):await RenderingServer.frame_post_draw
	if repetition==0:root.get_texture().get_image().save_png(directory.path_join(view+"_"+tag+".png"))
	var elapsed:Array[float]=[];var prev:=Time.get_ticks_usec()
	for i in range(n):
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec();elapsed.append(float(now-prev)/1000.);prev=now
	var total:=0.;for x in elapsed:total+=x
	var sorted:=elapsed.duplicate();sorted.sort()
	var result:={"view":view,"variant":tag,"rep":repetition,"frames":n,"fps":1000.*n/total,"p50_ms":sorted[int(ceil(n*.5))-1],"p95_ms":sorted[int(ceil(n*.95))-1],"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)}
	rows.append(result);print("SNOW_BENCH ",JSON.stringify(result))
func run()->void:
	var path:="";var far_path:="";var n:=24
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):directory=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--shader="):path=arg.trim_prefix("--shader=")
		if arg.begins_with("--frames="):n=int(arg.trim_prefix("--frames="))
		if arg.begins_with("--far-shader="):far_path=arg.trim_prefix("--far-shader=")
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	var mat:=g.cabin.find_mesh(g.cabin.get_node("terrain_near_stage18")).material_override as ShaderMaterial
	variants.append(mat.shader);var opt:=Shader.new();opt.code=FileAccess.get_file_as_string(path);variants.append(opt)
	near_mat=ShaderMaterial.new();near_mat.shader=opt
	far_mat=ShaderMaterial.new();var far_shader:=Shader.new();far_shader.code=FileAccess.get_file_as_string(far_path);far_mat.shader=far_shader
	for key in ["route_distance","snow_color","snow_normal","packed_normal","macro_map","rock_map","route_origin","route_size"]:
		params[key]=mat.get_shader_parameter(key);near_mat.set_shader_parameter(key,params[key])
		if key not in ["snow_normal","packed_normal"]:far_mat.set_shader_parameter(key,params[key])
	gather(g.cabin.get_node("terrain_near_stage18"));gather(g.cabin.get_node("valley_ground_stage18"))
	Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	g.overlay.hide();g.set_process(false);g.set_physics_process(false);g.cabin.sled.freeze=true
	var cam:=Camera3D.new();g.add_child(cam);cam.far=1250.;cam.fov=55.;cam.current=true
	var configs:Array=[["exterior",Vector3(7.5,1.19,11.8),Vector3(0,1.7,0)]]
	var p:Vector3=g.cabin.surface.position_at(82.);var q:Vector3=g.cabin.surface.position_at(94.)
	var side:=Vector3.UP.cross((q-p).slide(Vector3.UP).normalized())
	configs.append(["road",p+Vector3.UP*2.7+side*2.4,q+Vector3.UP*.1])
	for config in configs:
		cam.global_position=config[1];cam.look_at(config[2]);g.cabin.update_forest(cam.global_position,999.)
		await process_frame
		for repetition in range(2):
			var order:=["baseline","candidate"] if repetition==0 else ["candidate","baseline"]
			for tag in order:await sample(g,cam,mat,tag,config[0],repetition,n)
	var f:=FileAccess.open(directory.path_join("results.json"),FileAccess.WRITE);f.store_string(JSON.stringify({"adapter":RenderingServer.get_video_adapter_name(),"viewport":[root.size.x,root.size.y],"scope":"Controlled same-process software rendering; static real game scene; not GPU performance; no gameplay simulation timing","rows":rows},"\t"));f.close()
	await g.shutdown(0)
