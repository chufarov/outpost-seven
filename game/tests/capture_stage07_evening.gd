extends SceneTree
## Graphical evidence from the completed full-route QA save copied to an isolated XDG directory.
## All images are actual Godot framebuffers, not Blender or generated art.
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var g: Node = load("res://scenes/Main.tscn").instantiate()
	if g.get_script() == null:
		push_error("Main scene script failed to load");g.free();quit(1);return
	root.add_child(g)
	print("EVENING_CAPTURE_MAIN_READY")
	await process_frame
	g.save_path = "user://outpost7_return_qa.json"
	g.restore_game()
	print("EVENING_CAPTURE_SAVED_STATE_RESTORED")
	if not g.evening.complete or not g.evening.journal_written or not g.evening.aurora_seen or not g.rescue.can_return() or not g.departure.gear.returned:
		push_error("Full-route save not completed")
		await g.shutdown(1)
		return
	g.player.active = false
	g.player.look_enabled = false
	g.alarm_sound.stop()
	g.notice.text = ""; g.subtitle.text = ""; g.hint.text = ""; g.objective.text = ""; g.cross.hide();g.overlay.hide()
	var out := "user://captures07_evening"
	DirAccess.make_dir_recursive_absolute(out)
	var exterior_y: float = g.cabin.surface.height_at(7.5, 11.8) + .05
	var north_y: float = g.cabin.surface.height_at(6, -6) + .05
	var views: Array = [
		["full_route_written_journal", Vector3(-2.99,0,.60), Vector3(0,1.27,0), Vector3(-2.99,.81,1.20)],
		["full_route_gear_drying", Vector3(2.42,0,.24), Vector3(0,1.73,0), Vector3(3.69,.95,-.43)],
		["full_route_returned_night_home", Vector3(7.5,exterior_y,11.8), Vector3(0,1.73,0), Vector3(0,4.0,0)],
		["full_route_aurora_gaze", Vector3(6,north_y,-6), Vector3(0,1.73,0), Vector3(6,north_y+9.73,-26)]
	]
	if "--single-evening-frame" in OS.get_cmdline_user_args():
		views = [views[0], views[2]]
	for v in views:
		g.player.position = v[1];g.player.eye.position = v[2];g.player.aim_at(v[3]);g.cabin.update_forest(g.player.global_position, 999.)
		print("EVENING_CAPTURE_FRAME_WAIT ", v[0]);await process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		if im == null:
			push_error("Framebuffer unavailable: " + str(v[0]));continue
		var result := im.save_png(out + "/" + str(v[0]) + ".png")
		print("OUTPOST_EVENING_CAPTURE ", v[0], " status=", result, " viewport=", im.get_size(), " complete=", g.evening.complete, " renderer=", RenderingServer.get_current_rendering_method(), " adapter=", RenderingServer.get_video_adapter_name(), " static_particles=", "--weather-static" in OS.get_cmdline_user_args())
	await g.shutdown(0)
