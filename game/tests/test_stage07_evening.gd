extends SceneTree
## Focused integration fixture for the actual Main.tscn and evening module.
## It starts from a fabricated completed-rescue checkpoint, so this test does
## not replace the full morning/drive/rescue/return --qa-stage07 sequence.
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var g: Node = load("res://scenes/Main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.save_path = "user://outpost7_evening_fixture.json"
	g.state.bed = 4; g.state.call_emitted = true; g.state.call_ack = true; g.state.map_marked = true; g.state.support_requested = true
	g.player.active = true; g.player.look_enabled = true; g.alarm_sound.stop()
	for k in g.evening.REMOVE_ORDER:
		g.departure.gear.slots[k] = "worn"; g.departure.gear.secured[k] = true
	for k in ["throw_kit", "thermal", "beacon"]:
		g.departure.gear.slots[k] = "bag"
	g.departure.gear.slots.bag = "rack_vehicle"; g.departure.gear.strap_left = true; g.departure.gear.strap_right = true
	g.departure.gear.arrived = true; g.departure.gear.returned = true
	g.rescue.stage = g.rescue.COMPLETE; g.rescue.pulls = g.rescue.PULL_STEPS; g.rescue.attempts = 1
	g.player.position = Vector3(6, g.cabin.surface.height_at(6, .6) + .05, .6)
	g.cabin.weather.apply_phase(6, true); g.refresh()
	await g.evening.qa_run(g)
	print("OUTPOST_EVENING_FIXTURE ", g.qa_checks - g.qa_fails, "/", g.qa_checks)
	await g.shutdown(g.qa_fails)
