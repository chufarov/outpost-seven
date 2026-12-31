extends SceneTree
# Standalone household regression. No rendering, game save files, or mission shortcuts.
const House = preload("res://missions/day_01/household_controller.gd")
const Gear = preload("res://missions/day_01/equipment_state.gd")
const Weather = preload("res://graphics/arctic_weather.gd")
var passed := 0
var failed := 0

func check(ok:bool, description:String) -> void:
	if ok: passed += 1
	else:
		failed += 1
		push_error(description)

func _initialize() -> void:
	var h := House.new()
	check(h.fridge_fraction == 0.0 and h.drawer_open.size() == 6 and h.drying_multiplier() == 1.0, "legacy defaults")
	check(h.resolve("interact", "radio") == "" and h.resolve("drop", "fridge") == "", "other gameplay is untouched")
	var initial := h.snapshot()
	check(h.resolve("interact", "breakfast").begins_with("!") and h.commit("house_serve") == "", "cannot take a portion through a shut fridge")
	check(h.hint("thermostat") != "" and h.resolve("interact", "fridge", false).begins_with("!") and h.snapshot() == initial, "prompts cannot change state and occupied hands are respected")
	h.commit(h.resolve("interact", "fridge"))
	h.commit(h.resolve("interact", "drawer_2"))
	h.tick(0.10)
	check(h.fridge_open and h.fridge_fraction > 0.0 and h.fridge_fraction < 0.70 and h.resolve("interact", "breakfast").begins_with("!"), "shelf not yet accessible through opening door")
	var stored := h.snapshot()
	var r := House.new()
	check(r.restore(JSON.parse_string(JSON.stringify(stored))) and is_equal_approx(r.fridge_fraction, h.fridge_fraction) and r.drawer_open.drawer_2 and is_equal_approx(r.drawer_fraction.drawer_2, h.drawer_fraction.drawer_2), "mid-swing JSON roundtrip")
	var old_drawer:float = r.drawer_fraction.drawer_2
	r.tick(1.0, func(id:String, _old:float, _next:float)->bool: return id != "drawer_2")
	check(r.fridge_fraction == 1.0 and r.drawer_fraction.drawer_2 == old_drawer, "one obstructed sweep does not jam other doors")
	r.tick(1.0)
	check(r.drawer_fraction.drawer_2 == 1.0 and r.drawer_fraction.drawer_5 == 0.0, "independent drawer resumes after clearing")
	var tampered := r.snapshot()
	tampered.drawer_open.drawer_2 = false
	check(r.drawer_open.drawer_2, "snapshot does not alias state")
	r.commit(r.resolve("interact", "breakfast"))
	r.commit("house_serve")
	check(r.breakfast_ready and r.meal_count == 0, "one portion served at a time")
	r.commit(r.resolve("interact", "fridge"))
	r.tick(1.0)
	var meal := r.snapshot()
	var second := House.new()
	check(second.restore(meal) and second.resolve("interact", "breakfast_plate") == "house_eat" and second.fridge_fraction == 0.0, "served food remains after closing fridge and reloading")
	second.commit(second.resolve("interact", "breakfast_plate"))
	second.commit("house_eat")
	check(second.meal_count == 1 and not second.breakfast_ready, "one served portion cannot be eaten twice")
	second.commit(second.resolve("interact", "fridge"))
	second.tick(1.0)
	second.commit(second.resolve("interact", "breakfast"))
	second.commit(second.resolve("interact", "breakfast_plate"))
	check(second.meal_count == 2, "breakfast can be repeated independently of story")
	var gear_normal := Gear.new()
	var gear_high := Gear.new()
	gear_normal.wetness = 0.8
	gear_high.wetness = 0.8
	second.commit(second.resolve("interact", "thermostat"))
	gear_high.tick_clothing(10.0, true, 0.7, false, second.drying_multiplier())
	gear_normal.tick_clothing(10.0, true, 0.7, false)
	check(second.heater_level == 2 and gear_high.wetness < gear_normal.wetness, "higher heat dries racked parka faster while Nathan is away")
	var normal_out := Gear.new()
	var high_out := Gear.new()
	normal_out.slots.parka = "worn"; high_out.slots.parka = "worn"
	normal_out.wetness = 0.8; high_out.wetness = 0.8
	normal_out.tick_clothing(10, true, 0.8, true)
	high_out.tick_clothing(10, true, 0.8, true, second.drying_multiplier())
	check(normal_out.weather_for("parka") == high_out.weather_for("parka"), "thermostat cannot heat worn outdoor gear")
	second.commit(second.resolve("interact", "thermostat"))
	check(second.heater_level == 0 and second.drying_multiplier() < 1.0, "economy mode has a distinct effect")
	var weather := Weather.new()
	weather.phase = 4; weather.phase_elapsed = Weather.FRONT_SECONDS[4] * 2.0
	weather.weather_state = weather.front_at(weather.phase, weather.phase_elapsed); weather.wind_strength = 0.95
	var forecast := second.commit(second.resolve("interact", "weather_station", false), weather)
	check(forecast.contains(weather.clock_text()) and forecast.contains("метель") and forecast.contains("ветер сильный") and forecast.ends_with("снег."), "live weather, clock, wind and scripted next front")
	weather.free()
	check(second.commit("house_weather").contains("недоступна"), "no fabricated reading when weather is absent")
	var checkpoint := second.snapshot()
	for invalid in ["bogus", INF, NAN, -1.0, 3.0, 1.5]:
		var broken := checkpoint.duplicate(true)
		broken.heater_level = invalid
		check(not second.restore(broken) and second.snapshot() == checkpoint, "malformed state is atomic: " + str(invalid))
	var broken := checkpoint.duplicate(true)
	broken.drawer_open.drawer_2 = "open"
	check(not second.restore(broken) and second.snapshot() == checkpoint, "malformed drawer cannot partially assign save")
	check(second.restore(null) and second.snapshot() == initial, "old save resets all optional state")
	print("STAGE23_HOUSEHOLD checks=", passed + failed, " passed=", passed, " failed=", failed)
	quit(0 if failed == 0 else 1)
