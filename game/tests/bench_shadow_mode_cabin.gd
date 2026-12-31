extends SceneTree
var g:Node
var c:Camera3D
var categories:Dictionary={}
var output:String
func _initialize()->void:
	call_deferred("run")
func categorize()->void:
	for child in g.cabin.get_children():
		if not child is Node3D:continue
		var nm:=String(child.name)
		if child is MultiMeshInstance3D: category("forest",child);continue
		if child is StaticBody3D or child is Area3D:continue
		if nm=="NR700":category("sled",child);continue
		if nm in ["cabin_shell","cabin_glass","LowerPaneFrost","stage23_shell_finish","stage24_entry_frame"]:category("shell",child);continue
		if nm.begins_with("valley_ground") or nm.begins_with("terrain_near") or nm.begins_with("alpine_backdrop") or nm.begins_with("lake_ice"):category("land",child);continue
		if child is Light3D or child is WorldEnvironment:continue
		if nm=="NorthernWinter":category("weather",child);continue
		category("cabin_misc",child)
	category("player",g.player)
func category(id:String,n:Node3D)->void:
	if not categories.has(id):categories[id]=[]
	categories[id].append([n,n.visible])
func sample(name:String, capture:bool=false)->void:
	for i in 6:await RenderingServer.frame_post_draw
	var ms:Array[float]=[]
	var calls:Array[float]=[]
	var prim:Array[float]=[]
	var p:=Time.get_ticks_usec()
	for i in 12:
		await RenderingServer.frame_post_draw
		var t:=Time.get_ticks_usec();ms.append(float(t-p)*.001);p=t
		calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME));prim.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	calls.sort();prim.sort()
	print("PROBE ",name," ms ",ms.reduce(func(acc, v):return acc+v,0.)/ms.size()," draws ",calls[6]," tris ",prim[6])
	if capture:root.get_texture().get_image().save_png(output.path_join(name+".png"))
func run()->void:
	output=OS.get_cmdline_user_args()[0];DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.state.bed=4;g.player.active=false;g.alarm_sound.stop();g.overlay.hide()
	g.set_process(false);g.set_physics_process(false);g.player.set_process(false);g.player.set_physics_process(false)
	g.cabin.sled.freeze=true;g.cabin.visual_profile.choose(0);g.cabin.apply_visual_settings()
	Engine.max_fps=0;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	c=Camera3D.new();c.fov=65.;c.near=.04;c.far=1250.;g.add_child(c);c.make_current()
	g.cabin.set_interior_light(true)
	c.global_position=Vector3(1.7,1.58,1.2);c.look_at(Vector3(2.4,1.15,-1.7),Vector3.UP)
	g.cabin.weather.apply_phase(1,true);g.cabin.update_forest(c.global_position,999.);g.cabin.update_land_snow(c.global_position,true)
	await process_frame
	# Exact fixed geometry, same scene and camera. Baseline preserves original caster.
	if is_instance_valid(g.main_menu):g.main_menu.hide()
	var sun:DirectionalLight3D=g.cabin.sun
	print("PROFILE ",sun.directional_shadow_max_distance," shadow distance; compare two-split to orthogonal, same lights")
	RenderingServer.render_loop_enabled=true
	var views:=[["kitchen",Vector3(1.7,1.58,1.2),Vector3(2.4,1.15,-1.7),1],
		["bedroom",Vector3(-2.2,1.52,-.65),Vector3(-3.2,.72,-1.7),1],
		["window",Vector3(.1,1.62,.65),Vector3(0,1.4,11),1],
		["night",Vector3(14,g.cabin.surface.height_at(14,17)+1.9,17),Vector3(0,3.7,0),6]]
	if "--outside" in OS.get_cmdline_user_args():
		var sled_pos:Vector3=g.cabin.sled.to_global(Vector3(3.5,1.35,3.8))
		var sled_target:Vector3=g.cabin.sled.to_global(Vector3(0,.15,0))
		var p:Vector3=g.cabin.surface.position_at(82.);var q:Vector3=g.cabin.surface.position_at(98.)
		var p2:Vector3=g.cabin.surface.position_at(350.);var q2:Vector3=g.cabin.surface.position_at(367.)
		views=[["sled",sled_pos,sled_target,4],["forest",p+Vector3.UP*1.73,q+Vector3.UP*.8,4],["route",p2+Vector3.UP*2.7,q2+Vector3.UP*.6,4]]
	for view in views:
		c.global_position=view[1];c.look_at(view[2],Vector3.UP)
		g.cabin.weather.apply_phase(view[3],true);g.cabin.update_forest(c.global_position,999.);g.cabin.update_land_snow(c.global_position,true)
		var n:String=view[0]
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS;await sample(n+"_A1",true)
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL;await sample(n+"_B1",true)
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL;await sample(n+"_B2")
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS;await sample(n+"_A2")
	await g.shutdown(0)
