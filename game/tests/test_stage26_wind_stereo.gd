extends SceneTree
# PCM-level measurement on the shared Weather bus, never a microphone,
# speaker calibration or recording. Run with a wall-clock audio driver.
var count := 0
var bad := 0
func _initialize() -> void: call_deferred("run")
func ck(value:bool, label:String) -> void:
	count += 1
	if not value:
		bad += 1
		push_error("STAGE26_STEREO: " + label)
func wall(seconds:float) -> void:
	var deadline := Time.get_ticks_usec() + int(seconds * 1000000.0)
	while Time.get_ticks_usec() < deadline: await process_frame
func sample(tap:AudioEffectCapture) -> Vector3:
	tap.clear_buffer()
	await wall(.48)
	var frames := tap.get_frames_available()
	if frames < 1: return Vector3(-120., -120., 0.)
	var samples := tap.get_buffer(frames)
	var power_l := 0.
	var power_r := 0.
	for frame in samples:
		power_l += frame.x * frame.x
		power_r += frame.y * frame.y
	return Vector3(linear_to_db(maxf(1e-10,sqrt(power_l / frames))), linear_to_db(maxf(1e-10,sqrt(power_r / frames))), frames)
func run() -> void:
	var game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	await physics_frame; await physics_frame
	game.alarm_sound.stop()
	game.state.bed = 4
	game.player.position = Vector3(2.4,.02,.57)
	game.player.active = false
	game.refresh()
	var mix = game.cabin_wind
	# Hold the camera still during each measurement, 1.65 m left of the
	# threshold (same position/height for each sample, yaw reversed only).
	var listener := AudioListener3D.new()
	game.add_child(listener)
	listener.global_position = mix.opening.global_position - Vector3(1.65,0,0)
	listener.make_current()
	var tap := AudioEffectCapture.new()
	tap.buffer_length = 1.0
	var bus_index := AudioServer.get_bus_index("Weather")
	var insert_at := AudioServer.get_bus_effect_count(bus_index)
	AudioServer.add_bus_effect(bus_index, tap)
	await wall(.55)
	var shut := await sample(tap)
	ck(game.set_door_amount("entry", 1.), "actual door opens")
	await wall(1.15)
	var facing_a := await sample(tap)
	listener.rotate_y(PI)
	await wall(.30)
	var facing_b := await sample(tap)
	for vec in [shut, facing_a, facing_b]:
		ck(vec.z > 6000. and maxf(vec.x, vec.y) > -110., "captured a non-silent stereo block")
	ck(absf(shut.x - shut.y) < .20, "closed room: centered diffuse field")
	ck(facing_a.y - facing_a.x > 3. and facing_b.x - facing_b.y > 3., "turning 180 degrees reverses the dominant channel from the physical door")
	ck(maxf(facing_a.x, facing_a.y) - maxf(shut.x, shut.y) > 5., "exposed channel gains energy at the open door")
	print("STAGE26_STEREO_PCM: driver=", AudioServer.get_driver_name(), " rate=", AudioServer.get_mix_rate(), " closed_LR_dBFS/frames=", shut," open_right=", facing_a, " open_left=", facing_b)
	AudioServer.remove_bus_effect(bus_index,insert_at)
	print("STAGE26_WIND_STEREO ", count - bad, "/", count)
	await game.shutdown(0 if bad == 0 else 1)
