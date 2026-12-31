extends SceneTree
# Optical regression. Exercise the scene, camera, environment, imported game
# textures and tone mapping together. A weather variable alone cannot prove
# the player sees the curtain where the final objective tells them to look.
# Requires a rendering display. Optional: -- --capture-dir=<absolute path>.
var out_dir := ""

func _initialize() -> void:
	call_deferred("run")

func capture_view(game: Node, camera: Camera3D, position: Vector3, direction: Vector3, label: String) -> Image:
	camera.global_position = position
	camera.look_at(position + direction, Vector3.UP)
	game.cabin.update_forest(position, 999.0)
	await process_frame
	for i in range(3):
		RenderingServer.force_draw(false, 0)
		await process_frame
	var frame := root.get_texture().get_image()
	if not out_dir.is_empty() and frame.save_png(out_dir.path_join(label + ".png")) != OK:
		push_error("Cannot save " + label)
	return frame

func curtain_fraction(frame: Image) -> float:
	# Central upper sky only; exclude the warm house, snowy ground and trees
	# around the sides. Count pale green light, not merely bright pixels.
	var w := frame.get_width()
	var h := frame.get_height()
	var seen := 0
	var total := 0
	for y in range(int(h * .09), int(h * .50), 3):
		for x in range(int(w * .23), int(w * .77), 3):
			var c := frame.get_pixel(x, y)
			if c.g - c.r > .075 and c.g - c.b > .011:
				seen += 1
			total += 1
	return float(seen) / maxf(float(total), 1.0)

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Aurora view test requires a rendering display")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):
			out_dir = a.trim_prefix("--capture-dir=")
			DirAccess.make_dir_recursive_absolute(out_dir)
	RenderingServer.render_loop_enabled = false
	var game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game.player.active = false
	game.alarm_sound.stop()
	game.overlay.hide()
	game.set_process(false)
	game.set_physics_process(false)
	game.player.set_process(false)
	game.player.set_physics_process(false)
	game.cabin.sled.freeze = true
	game.cabin.visual_profile.choose(0)
	game.cabin.apply_visual_settings()
	var camera := Camera3D.new()
	camera.fov = 65.0
	camera.near = .04
	camera.far = 750.0
	game.add_child(camera)
	camera.make_current()
	# Same location and gaze as the first-day evening objective regression.
	var spot := Vector3(6, game.cabin.surface.height_at(6, -6) + 1.78, -6)
	game.cabin.weather.apply_phase(6, true)
	var north := curtain_fraction(await capture_view(game, camera, spot, Vector3(0, .4, -1), "objective_north"))
	var south := curtain_fraction(await capture_view(game, camera, spot, Vector3(0, .4, 1), "objective_south"))
	game.cabin.weather.apply_phase(1, true)
	var daytime := curtain_fraction(await capture_view(game, camera, spot, Vector3(0, .4, -1), "daytime_north"))
	var ok := north > .018 and north > maxf(south, daytime) + .012
	print("AURORA_VIEW north=%.4f south=%.4f daytime=%.4f pass=%s" % [north, south, daytime, ok])
	if not ok:
		push_error("Expected a visible northern curtain in the final clear evening, not the southern sky or day")
	await game.shutdown(0 if ok else 1)
