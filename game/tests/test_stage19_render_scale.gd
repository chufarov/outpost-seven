extends SceneTree
# Isolated preferences fixture; normal saved profile untouched.
var checked:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checked+=1
	if not ok:failed+=1;push_error("FAIL "+label)
	else:print("PASS ",label)
func run()->void:
	var path:="user://stage19_render_scale_qa.cfg"
	var p:=OutpostVisualProfiles.new()
	for i in range(4):
		p.choose(i);check(is_equal_approx(float(p.values.render_scale),1.),"profile %d preserves native render default"%i)
	p.choose(0);p.values.render_scale=.8;p.save_file(path)
	var q:=OutpostVisualProfiles.new();q.load_file(path)
	check(is_equal_approx(float(q.values.render_scale),.8),"scale persists")
	var cfg:=ConfigFile.new();cfg.set_value("graphics","profile",0);cfg.save(path)
	q.load_file(path);check(is_equal_approx(float(q.values.render_scale),1.),"old settings default native")
	cfg.set_value("graphics","render_scale",.15);cfg.save(path);q.load_file(path)
	check(is_equal_approx(float(q.values.render_scale),.65),"invalid low scale clamped")
	cfg.set_value("graphics","render_scale",2.);cfg.save(path);q.load_file(path)
	check(is_equal_approx(float(q.values.render_scale),1.),"invalid high scale clamped")
	cfg.set_value("graphics","render_scale","text");cfg.save(path);q.load_file(path)
	check(is_equal_approx(float(q.values.render_scale),1.),"nonnumeric scale ignored")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	var v:Viewport=g.get_viewport();g.cabin.visual_profile.choose(0);g.cabin.visual_profile.values.render_scale=.8;g.cabin.apply_visual_settings()
	check(is_equal_approx(v.scaling_3d_scale,.8),"actual viewport 3D scale applied")
	g.graphics_menu.open();check(is_equal_approx(float(g.graphics_menu.sliders.render_scale.value),.8),"settings display actual scale")
	g.graphics_menu.fill_preset(3);check(is_equal_approx(float(g.graphics_menu.sliders.render_scale.value),1.),"Ultra resets native pixels")
	g.cabin.visual_profile.choose(3);g.cabin.apply_visual_settings();check(is_equal_approx(v.scaling_3d_scale,1.),"actual viewport full res Ultra")
	print("STAGE19_RENDER_SCALE ",checked-failed,"/",checked)
	await g.shutdown(failed)
