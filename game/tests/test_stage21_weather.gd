extends SceneTree
# Drive the actual weather and particle nodes in the day-one scene.
var tested:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tested+=1
	if not ok:
		failed+=1
		push_error("FAIL "+label)
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g);await process_frame
	g.set_process(false);g.set_physics_process(false)
	var w:ArcticWeather=g.cabin.weather
	check(w.snow!=null and w.drift!=null,"real weather emitters")
	var states:Dictionary={}
	for p in range(7):
		for step in range(5):states[w.front_at(p,step*float(w.FRONT_SECONDS[p])+.1)]=true
	check(states.size()==10,"ten reachable air masses in day-one itinerary")
	w.apply_phase(6,true)
	check(w.snowfall<.01 and w.wind_strength<.3,"clear polar night")
	var night_fill:float=g.cabin.sky_env.ambient_light_energy
	w.apply_phase(4)
	check(w.snowfall<.01,"narrative change does not instantly start blizzard")
	w.update_environment(.25)
	check(w.snowfall>0. and w.snowfall<.04,"bounded blend into first snowfall")
	for i in range(180):
		w.age+=.25;w.phase_elapsed+=.25;w.update_environment(.25)
	check(w.snowfall>.74 and w.wind_strength>.58,"finite transition reaches heavy snow")
	check(g.cabin.sky_env.ambient_light_energy>night_fill,"daylight above night")
	check(w.wind_direction.is_normalized(),"normalized prevailing wind")
	var bearing:=w.wind_direction
	for i in range(80):
		w.age+=.25;w.phase_elapsed+=.25;w.update_environment(.25)
	check(absf(w.wind_direction.angle_to(bearing))>.001,"prevailing wind changes direction")
	w.phase_elapsed=2.*float(w.FRONT_SECONDS[4])+1.
	for i in range(220):
		w.age+=.25;w.phase_elapsed+=.25;w.update_environment(.25)
	check(w.weather_state==w.Front.BLIZZARD and w.fog_multiplier>2.2,"blizzard veils distant terrain")
	check(is_equal_approx(g.cabin.sky_env.fog_density,float(g.cabin.visual_profile.values.fog)*w.fog_multiplier),"haze physically drives world fog")
	var cam:Camera3D=g.player.camera
	var focus:=Vector3(10,1,7)
	w.update_particles(focus,cam,g.state,false,false)
	check(w.snow.emitting and w.drift.emitting,"blizzard has separate snowfall and ground drift")
	check(Vector2(w.snow.direction.x,w.snow.direction.z).normalized().dot(w.wind_direction)>.999,"falling snow follows same wind bearing")
	check(Vector2(w.drift.direction.x,w.drift.direction.z).normalized().dot(w.wind_direction)>.999,"drifting grains follow same wind bearing")
	check(w.drift.global_position.y<focus.y+.4,"drift stays near terrain, not camera")
	w.update_particles(Vector3.ZERO,cam,g.state,false,true)
	check(not w.drift.emitting and w.snow.emitting,"calm indoor air while outside snow stays visible")
	check(w.snow.global_position.z-w.snow.emission_box_extents.z>2.48,"window-side indoor emitter excludes cabin")
	check(w.snow.mesh.material==w.drift.mesh.material and w.flake_material.shader.resource_path=="res://graphics/weather_snowflake.gdshader","falling and drifting snow use lit shelter-clipped material")
	var saved:=w.snapshot_timing()
	w.apply_phase(0,true);w.restore_timing(saved,4)
	check(w.weather_state==w.Front.BLIZZARD and is_equal_approx(w.wind_strength,saved.wind),"air mass and wind survive save-load")
	check(w.cloud_offset.is_equal_approx(Vector2(saved.offset_x,saved.offset_z)) and is_equal_approx(w.wind_direction.angle(),saved.bearing),"cloud phase and wind bearing restored")
	w.restore_timing({"version":1,"phase":4,"age":16.,"phase_elapsed":9.,"snowfall":.62,"wind":.37,"fog":1.6},4)
	check(w.snowfall==.62 and w.wind_strength==.37 and w.fog_multiplier==1.6,"stage20 save accepted")
	w.restore_timing({"version":2,"phase":4,"age":INF},4)
	check(is_finite(w.age) and w.wind_direction.is_finite(),"malformed record safe")
	w.apply_phase(6,true)
	check(g.cabin.sun.light_energy<.10 and g.cabin.sky_env.ambient_light_energy<.45 and w.clock_text().begins_with("17:30"),"polar-night narrative remains intact")
	print("STAGE21_WEATHER ",tested-failed,"/",tested)
	await g.shutdown(failed)
