extends RefCounted
## Two voices retain each landing's world position until its short tail ends.
## Original takes are preloaded. A per-material shuffle bag avoids a fixed
## four-step cycle, adjacent duplicate takes, and per-step disk/resource loads.
const WOOD := [
	preload("res://audio/wood_step_0.wav"), preload("res://audio/wood_step_1.wav"),
	preload("res://audio/wood_step_2.wav"), preload("res://audio/wood_step_3.wav")]
const SNOW := [
	preload("res://audio/snow_step_0.wav"), preload("res://audio/snow_step_1.wav"),
	preload("res://audio/snow_step_2.wav"), preload("res://audio/snow_step_3.wav")]
var voices: Array[AudioStreamPlayer3D] = []
var bags := {&"wood": [], &"snow": []}
var last_take := {&"wood": -1, &"snow": -1}
var rng := RandomNumberGenerator.new()

func setup(room:Node3D) -> void:
	rng.randomize()
	for side in 2:
		var p := AudioStreamPlayer3D.new()
		p.name = "LeftBootContact" if side == 0 else "RightBootContact"
		p.bus = &"Foley"
		p.unit_size = 1.
		p.max_distance = 9.
		room.add_child(p)
		voices.append(p)

func plant(contact:Dictionary, speed:float, crouched:bool) -> void:
	var surface := StringName(contact.get("surface",&""))
	if not bags.has(surface): return
	var bag: Array = bags[surface]
	if bag.is_empty():
		bag.assign([0,1,2,3])
		for i in range(3,0,-1):
			var j := rng.randi_range(0,i)
			var tmp: int = bag[i]; bag[i] = bag[j]; bag[j] = tmp
		if bag.back() == last_take[surface]:
			var tmp: int = bag[0]; bag[0] = bag[3]; bag[3] = tmp
	var take: int = bag.pop_back()
	last_take[surface] = take
	var p := voices[clampi(int(contact.side),0,1)]
	var pace := clampf(speed/3.5,0.,1.)
	p.stream = WOOD[take] if surface == &"wood" else SNOW[take]
	p.volume_db = -26. + 6.*pace - (3. if crouched else 0.)
	p.pitch_scale = .94 + .10*pace + rng.randf_range(-.025,.025)
	p.global_position = contact.position
	p.play()

func stop() -> void:
	for p in voices:
		p.stop()
		p.stream = null
