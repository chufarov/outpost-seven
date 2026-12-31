extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.set_process(false);g.set_physics_process(false)
	var weather:ArcticWeather=g.cabin.weather
	weather.age=45.;weather.phase_elapsed=25.;weather.update_environment(.26)
	var before:=weather.snapshot_timing()
	var menu=load("res://ui/main_menu.gd").new();g.add_child(menu);menu.setup(g);menu.set_process(false)
	weather.age+=9.;weather.phase_elapsed+=9.;weather.update_environment(1.)
	menu.leave_title(false)
	var after:=weather.snapshot_timing()
	var ok:=true
	for key in ["phase","age","phase_elapsed","cover","bearing","offset_x","offset_z","snowfall","wind","fog"]:
		if not is_equal_approx(float(before[key]), float(after[key])):ok=false;push_error("FAIL menu changed "+key)
	print("STAGE22_MENU_WEATHER ","10/10" if ok else "FAIL")
	await g.shutdown(0 if ok else 1)
