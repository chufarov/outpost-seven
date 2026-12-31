extends SceneTree
# Diagnostic only. Staged runtime toggle in exact .31 pack, no gameplay mutation shipped.
var out: String
var casters: Dictionary={}
var g: Node
func _initialize()->void: call_deferred("run")
func snapshot(n:Node)->void:
	if n is GeometryInstance3D and n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		var s:=String(n.get_path())
		if n.is_visible_in_tree():
			var group:="other"
			if "alpine_backdrop" in s: group="ridge"
			elif "lake_ice_preview" in s: group="ice"
			elif "SpruceGroup_" in s: group="forest"
			elif "WinterUnderstory" in s: group="scrub"
			elif "NR700" in s: group="sled"
			elif "Player" in s: group="player"
			elif "cabin_shell" in s or "stage23_shell_finish" in s: group="shell"
			casters[n]=[n.cast_shadow,group]
	for c in n.get_children():snapshot(c)
func set_casters(exclude:String)->void:
	for n:GeometryInstance3D in casters:
		var data:Array=casters[n]
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if data[1]==exclude or exclude=="all" else int(data[0])
func cap(label:String, wait_frames:int=6)->void:
	for i in wait_frames: await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var result:=img.save_png(out.path_join(label+".png"))
	print("CAP ",label," ",img.get_size()," ",result," ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	if result!=OK: quit(24)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
	assert(not out.is_empty())
	DirAccess.make_dir_recursive_absolute(out)
	g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await process_frame
	g.set_process(false);g.set_physics_process(false);g.player.active=false;g.player.look_enabled=false
	g.player.set_process(false);g.player.set_physics_process(false);g.cabin.sled.freeze=true
	g.state.bed=4;g.alarm_sound.stop();g.notice.text="";g.subtitle.text="";g.objective.text="";g.hint.text="";g.cross.hide();g.overlay.hide()
	g.cabin.visual_profile.choose(0);g.cabin.apply_visual_settings();g.cabin.weather.apply_phase(4,true)
	g.player.eye.position=Vector3(0,1.73,0);g.player.camera.make_current()
	var sun:DirectionalLight3D=g.cabin.sun
	var p:Vector3=g.cabin.surface.position_at(76.);var q:Vector3=g.cabin.surface.position_at(111.)
	var views:Array=[["cabin",Vector3(13,0,16),Vector3(-8,2,-1)],["road",p,q+Vector3.UP*1.6]]
	for v in views:
		var pos:Vector3=v[1];pos.y=g.cabin.surface.height_at(pos.x,pos.z)+.06
		g.player.position=pos;g.player.aim_at(v[2]);g.cabin.update_forest(pos,999.);g.cabin.update_land_snow(pos,true)
		var prefix:String=v[0]+"_"
		casters.clear();await process_frame;snapshot(g)
		var groups:Dictionary={}
		for n:GeometryInstance3D in casters:
			var group:String=String(casters[n][1]);groups[group]=int(groups.get(group,0))+1
			if group=="ridge" or group=="ice":print("GEOM ",group," ",n.get_path()," ",n.global_transform*n.get_aabb())
		print("CASTERS ",prefix,groups," SUN ",sun.rotation_degrees,sun.shadow_bias,sun.shadow_normal_bias,sun.directional_shadow_max_distance," PANCAKE ",sun.directional_shadow_pancake_size)
		await cap(prefix+"stable",12)
		for group in ["ridge","ice","forest","scrub","shell","sled","player","other","all"]:
			set_casters(group);await cap(prefix+"no_"+group)
		set_casters("")
		sun.shadow_enabled=false;await cap(prefix+"off")
		sun.shadow_enabled=true
		for bias in [0.0,0.12,0.35,0.7]:
			for normal in [0.1,0.5,0.95]:
				if bias==0.12 and normal==0.95:continue
				sun.shadow_bias=bias;sun.shadow_normal_bias=normal;await cap(prefix+"bias%.2f_n%.2f"%[bias,normal])
		sun.shadow_bias=.12;sun.shadow_normal_bias=.95
		RenderingServer.directional_shadow_atlas_set_size(2048,false);await cap(prefix+"depth32")
		RenderingServer.directional_shadow_atlas_set_size(4096,true);await cap(prefix+"atlas4096")
		RenderingServer.directional_shadow_atlas_set_size(2048,true)
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS;await cap(prefix+"cascade2")
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS;await cap(prefix+"cascade4")
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
		await cap(prefix+"repeat")
	await g.shutdown(0)

