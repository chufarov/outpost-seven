extends RefCounted
## One diffuse field plus a point source at the actual entry, both reading
## the project's existing wind loop. No per-object scripts or new recordings.
const FIELD_BUS := &"OS7_CabinWind"
const WEATHER := &"Weather"
const SILENT_DB := -64.0

var field:AudioStreamPlayer
var opening:AudioStreamPlayer3D
var lowpass:AudioEffectLowPassFilter

func setup(room:Node3D, threshold:Vector3) -> void:
	var index := AudioServer.get_bus_index(FIELD_BUS)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, FIELD_BUS)
		AudioServer.set_bus_send(index, WEATHER)
	# Audio buses persist through scene changes. Reuse this dedicated filter
	# rather than adding another to the shared Weather bus on every new game.
	for i in AudioServer.get_bus_effect_count(index):
		var effect := AudioServer.get_bus_effect(index, i)
		if effect is AudioEffectLowPassFilter:
			lowpass = effect
			break
	if not lowpass:
		lowpass = AudioEffectLowPassFilter.new()
		lowpass.resonance = 0.5
		AudioServer.add_bus_effect(index, lowpass)
	lowpass.cutoff_hz = 420.0
	var loop := (preload("res://audio/wind.wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	field = AudioStreamPlayer.new()
	field.name = "DiffuseWind"
	field.stream = loop
	field.bus = FIELD_BUS
	field.volume_db = -26.0
	room.add_child(field)
	field.play()
	opening = AudioStreamPlayer3D.new()
	opening.name = "EntryWind"
	opening.stream = loop
	opening.bus = WEATHER
	opening.volume_db = SILENT_DB
	opening.unit_size = 1.65
	opening.max_db = 0.0
	opening.max_distance = 11.0
	room.add_child(opening)
	opening.global_position = threshold

func update(dt:float, inside:bool, door_fraction:float, strength:float, ride_speed_ms:float) -> void:
	var wind := clampf(strength, 0.0, 1.0)
	var aperture := smoothstep(0.0, 1.0, clampf(door_fraction, 0.0, 1.0))
	var factor := 1.0 - exp(-5.0 * maxf(dt, 0.0))
	var field_db := (-26.0 + wind * 3.0 + aperture * 2.0) if inside else (-13.0 + wind * 5.0 + clampf(absf(ride_speed_ms) / 12.0, 0.0, 1.0) * 4.0)
	field.volume_db = lerpf(field.volume_db, field_db, factor)
	var cutoff := lerpf(420.0, 960.0, aperture) if inside else 12500.0
	if absf(lowpass.cutoff_hz - cutoff) > 1.0:
		lowpass.cutoff_hz = lerpf(lowpass.cutoff_hz, cutoff, factor)
	# The listener hears an open aperture *at the door* only from indoors;
	# outside, the same source would double the free field. Attenuation and
	# stereo separation are handled by Godot from the actual camera.
	var inlet := inside and aperture > 0.002
	var goal := clampf(-10.0 + wind * 4.0 + linear_to_db(maxf(aperture, 0.0001)), SILENT_DB, 0.0) if inlet else SILENT_DB
	if inlet and not opening.playing:
		opening.volume_db = SILENT_DB
		opening.play(fmod(field.get_playback_position() + 0.73, opening.stream.get_length()))
	if opening.playing:
		opening.volume_db = lerpf(opening.volume_db, goal, factor)
		if not inlet and opening.volume_db < SILENT_DB + 0.5:
			opening.stop()
			opening.volume_db = SILENT_DB

func stop() -> void:
	for player in [field, opening]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
