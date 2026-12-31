extends SceneTree
# Drive the real entry scene, including door collision/hinge and the ordinary
# indoor/outdoor branch. No substitute audio assets or resynthesized signals.
var checks := 0
var errors := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok:bool, label:String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("STAGE26_AUDIO: " + label)

func settle(ticks:int) -> void:
	for i in ticks: await physics_frame

func run() -> void:
	var game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	await settle(3)
	game.alarm_sound.stop()
	var mix = game.cabin_wind
	var field:AudioStreamPlayer = mix.field
	var inlet:AudioStreamPlayer3D = mix.opening
	var original:AudioStreamWAV = load("res://audio/wind.wav")
	var loop := field.stream as AudioStreamWAV
	check(loop != null and loop.data == original.data and inlet.stream == loop, "original samples shared without editing the imported WAV")
	check(loop.loop_mode == AudioStreamWAV.LOOP_FORWARD and loop.loop_end == roundi(original.mix_rate * original.get_length()), "loop covers the original four seconds")
	var idx := AudioServer.get_bus_index(field.bus)
	check(idx >= 0 and AudioServer.get_bus_send(idx) == &"Weather" and inlet.bus == &"Weather", "both paths feed Weather, only the bed receives filtering")
	check(AudioServer.get_bus_effect_count(idx) == 1 and mix.lowpass == AudioServer.get_bus_effect(idx, 0), "single real filter on the field")
	check(field.playing and not inlet.playing, "closed entry has diffuse wind only")
	var threshold:Vector3 = game.cabin.objects.entry.to_global(Vector3(.04,1.10,.51))
	check(inlet.global_position.is_equal_approx(threshold) and inlet.get_parent() == game, "opening is fixed in the world")
	check(inlet.max_distance <= 12. and inlet.unit_size < 2., "3D wind has a bounded local range")
	game.state.bed = 4
	game.player.position = Vector3(2.4,0,.4)
	game.player.active = false
	game.refresh()
	await settle(60)
	var closed_db := field.volume_db
	var closed_cut:float = mix.lowpass.cutoff_hz
	check(closed_cut < 500. and closed_db < -22., "house closed: muffled and quiet")
	check(game.set_door_amount("entry", .45), "ordinary entry movement partially opens")
	await settle(60)
	var half_db := inlet.volume_db
	check(inlet.playing and half_db > -30. and half_db < -11., "partly open door emits attenuated 3D wind")
	check(game.set_door_amount("entry", 1.), "ordinary entry opens fully")
	await settle(90)
	check(inlet.playing and inlet.volume_db > half_db + 4. and mix.lowpass.cutoff_hz > closed_cut + 400., "wider actual aperture increases direct sound and opens ambient spectrum")
	check(inlet.global_position.is_equal_approx(threshold), "source does not swing with the leaf")
	check(field.volume_db < -19., "opening door does not turn the entire house into outdoors")
	var full_db := inlet.volume_db
	game.player.position = Vector3(6.,0.,.6)
	await settle(100)
	check(field.volume_db > closed_db + 9. and mix.lowpass.cutoff_hz > 11000., "crossing actual threshold restores exterior mix")
	check(not inlet.playing, "no double sound outside after crossfade")
	var outdoor_db := field.volume_db
	# Standalone comparisons hold the weather constant to isolate the speed input.
	for i in 120: mix.update(1./60., false, 1., .50, 0.)
	var stationary := field.volume_db
	for i in 120: mix.update(1./60., false, 1., .50, 12.)
	check(field.volume_db > stationary + 3.8, "existing transport speed drives outdoor gain")
	game.player.position = Vector3(2.4,0.,.4)
	await settle(75)
	check(inlet.playing and field.volume_db < outdoor_db - 5., "re-entering with door open restores local source")
	check(game.set_door_amount("entry", 0.), "ordinary door closes")
	await settle(85)
	check(not inlet.playing and mix.lowpass.cutoff_hz < 430., "closed inlet does not keep an inaudible player running")
	print("STAGE26_ACOUSTICS_DB closed=%.2f half_portal=%.2f open_portal=%.2f outdoors=%.2f" % [closed_db,half_db,full_db,outdoor_db])
	# Explicit cleanup used on quit; the engine frees emitter nodes on scene change.
	mix.stop()
	check(not inlet.playing and not field.playing and inlet.stream == null and field.stream == null, "both streams release at shutdown")
	print("STAGE26_CABIN_AUDIO ", checks - errors, "/", checks)
	await game.shutdown(0 if errors == 0 else 1)
