extends RefCounted
## Playback of the single existing NR700 sample. No artificial RPM/fuel
## readings, synthesized layers, physics changes or duplicate idle/load loops.
const SOURCE := preload("res://audio/engine.wav")
const SILENT_DB := -58.0
const CUTOFF_SECONDS := .20

var player: AudioStreamPlayer3D
var was_running := false
var stop_left := 0.
var stop_from_db := SILENT_DB
var stop_from_pitch := .88

func setup(vehicle: Node3D) -> AudioStreamPlayer3D:
	player = AudioStreamPlayer3D.new()
	player.name = "EngineAtHood"
	var loop := SOURCE.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.mix_rate * loop.get_length())
	player.stream = loop
	player.position = Vector3(0,.15,.68)
	player.unit_size = 2.
	player.max_distance = 50.
	player.volume_db = SILENT_DB
	vehicle.add_child(player)
	return player

func tick(dt:float, running:bool, gas:float, speed_fraction:float, tractive_effort:float) -> void:
	if not is_instance_valid(player) or not player.stream: return
	if running:
		# A newly fired engine catches from low pitch. Torque is the actual
		# normalized longitudinal force in the physics solver, not speed or RPM.
		if not was_running:
			stop_left = 0.
			if not player.playing:
				player.pitch_scale = .57
				player.volume_db = -38.
				player.play()
		var gas01 := clampf(gas,0.,1.)
		var motion := clampf(absf(speed_fraction),0.,1.)
		var effort := clampf(tractive_effort,0.,1.)
		var target_pitch := .88 + gas01*.68 + motion*.16
		var target_db := -22. + gas01*4. + effort*7. + motion*1.5
		player.pitch_scale = lerpf(player.pitch_scale,target_pitch,1.-exp(-dt*(5.2 if target_pitch>player.pitch_scale else 3.2)))
		player.volume_db = lerpf(player.volume_db,target_db,1.-exp(-dt*11.))
	else:
		if was_running:
			stop_left = CUTOFF_SECONDS
			stop_from_db = player.volume_db
			stop_from_pitch = player.pitch_scale
		if stop_left > 0.:
			stop_left = maxf(0.,stop_left-dt)
			var life := stop_left / CUTOFF_SECONDS
			player.pitch_scale = lerpf(.55,stop_from_pitch,life)
			player.volume_db = lerpf(SILENT_DB,stop_from_db,life)
		if stop_left <= 0. and player.playing: player.stop()
	was_running = running
