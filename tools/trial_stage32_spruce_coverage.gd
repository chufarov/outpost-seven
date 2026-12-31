extends SceneTree
# Diagnostic only: material overrides on the exact .31 scene. No edit to the shipped pack.
var out: String
var g: Node
var mat: ShaderMaterial
var orig: Shader
var trial: Shader
var tree_shadow: Dictionary={}
var variant: Array[Dictionary]=[]
func _initialize()->void: call_deferred("run")
func cap(label:String, wait_frames:int=6)->void:
	for i in wait_frames: await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var result:=img.save_png(out.path_join(label+".png"))
	print("CAP ",label," ",img.get_size()," ",result," ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	if result!=OK:quit(24)
func setup_material(sh:Shader,cut:float,mip:float)->void:
	if mat.shader!=sh: mat.shader=sh
	mat.set_shader_parameter("needle_atlas",load("res://graphics/textures/stage18_spruce_needles.png"))
	mat.set_shader_parameter("wind_strength",0.)
	mat.set_shader_parameter("wind_direction",g.cabin.weather.wind_direction)
	if sh==trial:
		mat.set_shader_parameter("shadow_cutoff",cut)
		mat.set_shader_parameter("shadow_mip_bias",mip)
func run()->void:
	var requested: String="0"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--diag-profiles="):requested=a.trim_prefix("--diag-profiles=")
	assert(not out.is_empty());DirAccess.make_dir_recursive_absolute(out)
	g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await process_frame
	g.set_process(false);g.set_physics_process(false);g.player.active=false;g.player.look_enabled=false
	g.player.set_process(false);g.player.set_physics_process(false);g.cabin.sled.freeze=true
	g.state.bed=4;g.alarm_sound.stop();g.notice.text="";g.subtitle.text="";g.objective.text="";g.hint.text="";g.cross.hide();g.overlay.hide()
	g.player.eye.position=Vector3(0,1.73,0);g.player.camera.make_current()
	mat=g.cabin.forest_wind
	orig=mat.shader;assert(orig.code.contains("texture(needle_atlas, UV)"))
	trial=Shader.new()
	trial.code=orig.code.replace("varying vec3 local_point;","uniform float shadow_cutoff = .42;\nuniform float shadow_mip_bias = 0.0;\nvarying vec3 local_point;").replace("texture(needle_atlas, UV)","texture(needle_atlas, UV, IN_SHADOW_PASS ? shadow_mip_bias : 0.0)").replace("if (atlas.a < 0.23)","if (atlas.a < (IN_SHADOW_PASS ? shadow_cutoff : 0.23))")
	var p:Vector3=g.cabin.surface.position_at(76.);var q:Vector3=g.cabin.surface.position_at(111.)
	var views:Array=[["cabin",Vector3(13,0,16),Vector3(-8,2,-1)],["road",p,q+Vector3.UP*1.6]]
	for idx_string in requested.split(","):
		var idx:=int(idx_string)
		g.cabin.visual_profile.choose(idx);g.cabin.apply_visual_settings();g.cabin.weather.apply_phase(4,true)
		for v in views:
			var pos:Vector3=v[1];pos.y=g.cabin.surface.height_at(pos.x,pos.z)+.06
			g.player.position=pos;g.player.aim_at(v[2]);g.cabin.update_forest(pos,999.);g.cabin.update_land_snow(pos,true)
			var prefix:String=v[0]+"_q%d_"%idx
			setup_material(orig,0.,0.);await cap(prefix+"stable",12)
			for label in [["a32",.32,0.],["a40",.40,0.],["a48",.48,0.],["a56",.56,0.],["a64",.64,0.],["a48m1",.48,1.],["a48m2",.48,2.],["a48mneg1",.48,-1.]]:
				setup_material(trial,float(label[1]),float(label[2]));await cap(prefix+String(label[0]))
			setup_material(orig,0.,0.);await cap(prefix+"repeat")
			tree_shadow.clear()
			for bucket in g.cabin.forest_groups:
				var tree:MultiMeshInstance3D=bucket.node
				tree_shadow[tree]=tree.cast_shadow;tree.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			await cap(prefix+"no_forest")
			for tree:MultiMeshInstance3D in tree_shadow: tree.cast_shadow=int(tree_shadow[tree])
	await g.shutdown(0)

