extends SceneTree
# Standalone equipment simulation regression. Does not claim rendered/GPU evidence.
const Gear = preload("res://missions/day_01/equipment_state.gd")
var passed := 0
var failed := 0

func check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error(label)

func _initialize() -> void:
	var g = Gear.new()
	for id: String in Gear.WEATHER_RATES:
		g.slots[id] = "worn"
	g.slots.glove_r = "rack"
	g.tick_clothing(10.0, true, 1.0, false)
	check(g.snow_cover > g.weather_for("trousers").snow, "shoulders collect more loose snow than trousers")
	check(g.weather_for("boot_l").snow > g.snow_cover, "boot collects separate snow crust")
	check(g.weather_for("glove_r") == Gear.DRY, "indoor glove does not receive outdoor snowfall")
	check(g.wetness == 0.0 and g.weather_for("parka").ice == 0.0, "fresh dry snow does not create liquid water or ice")
	var old_parka_snow: float = g.snow_cover
	g.tick_clothing(18.0, true, 0.0, true)
	check(is_equal_approx(g.snow_cover, old_parka_snow), "no snowfall means no new loose snow")
	check(g.weather_for("glove_l").wet > g.weather_for("boot_l").wet, "hands in rescue contact receive more water than boots")
	check(g.weather_for("boot_l").wet > g.wetness and g.wetness > 0.0, "boots retain more contact water than the parka")
	var icy: Dictionary = g.weather_for("glove_l")
	g.tick_clothing(5.0, true, 0.0, false)
	var frozen: Dictionary = g.weather_for("glove_l")
	check(frozen.ice > icy.ice and frozen.wet < icy.wet, "existing outdoor moisture freezes gradually")
	check(is_equal_approx(frozen.ice + frozen.wet, icy.ice + icy.wet), "freezing transfers water rather than creating it")
	g.slots.glove_l = "rack"
	g.tick_clothing(0.5, true, 1.0, true)
	var hung: Dictionary = g.weather_for("glove_l")
	check(hung.snow < frozen.snow and hung.ice < frozen.ice and hung.drying, "gear left on cabin drying bench thaws while the wearer is away")
	var stored: Dictionary = g.snapshot()
	var saved = Gear.new()
	check(saved.restore(JSON.parse_string(JSON.stringify(stored))), "v1 save JSON round-trip succeeds")
	for id: String in Gear.WEATHER_RATES:
		var a: Dictionary = saved.weather_for(id)
		var b: Dictionary = g.weather_for(id)
		check(is_equal_approx(a.snow, b.snow) and is_equal_approx(a.wet, b.wet) and is_equal_approx(a.ice, b.ice) and a.drying == b.drying, "save keeps " + id)
	stored.garment_weather.parka.snow = 0.0
	check(g.snow_cover > 0.0, "snapshot is independent")
	var sample: Dictionary = g.weather_for("parka")
	sample.wet = 1.0
	check(g.wetness < 1.0, "render sample cannot mutate the model")
	for _i in range(10):
		g.tick_clothing(120.0, true, 0.0, false)
	check(g.weather_for("glove_l") == Gear.DRY, "a hung glove dries completely; no permanent frost")
	var legacy: Dictionary = g.snapshot()
	legacy.erase("garment_weather")
	legacy.snow_cover = 0.3
	legacy.wetness = 0.4
	check(saved.restore(legacy) and is_equal_approx(saved.snow_cover, 0.3) and is_equal_approx(saved.wetness, 0.4), "legacy weather restored without inventing garment histories")
	check(saved.weather_for("boot_l") == Gear.DRY and saved.weather_for("parka").ice == 0.0, "old save only knows parka snow and wetness")
	saved.snow_cover = 0.7
	saved.wetness = 0.1
	check(is_equal_approx(saved.weather_for("parka").snow, 0.7) and is_equal_approx(saved.weather_for("parka").wet, 0.1), "legacy API writes update garment samples")
	var unchanged: Dictionary = saved.weather_for("parka")
	for invalid_dt: float in [NAN, INF, -1.0, 0.0]:
		saved.tick_clothing(invalid_dt, true, 1.0, true)
	check(saved.weather_for("parka") == unchanged, "nonfinite or non-positive dt is ignored")
	saved.tick_clothing(0.5, true, NAN, false)
	check(is_equal_approx(saved.snow_cover, 0.7), "invalid snowfall is ignored")
	var corrupt: Dictionary = legacy.duplicate(true)
	corrupt.garment_weather = {"parka": {"snow": -2, "wet": INF, "ice": "unknown", "drying": "yes"}, "glove_r": {"snow": 4.0, "ice": NAN}}
	check(saved.restore(corrupt) and saved.weather_for("parka") == Gear.DRY and saved.weather_for("glove_r").snow == 1.0 and saved.weather_for("glove_r").ice == 0.0, "malformed optional weather data cannot poison a valid route save")
	saved.tick_clothing(1e20, true, 1e20, true)
	var bounded := true
	for id: String in Gear.WEATHER_RATES:
		var state: Dictionary = saved.weather_for(id)
		for field: String in ["snow", "wet", "ice"]:
			var v: float = state[field]
			bounded = bounded and is_finite(v) and v >= 0.0 and v <= 1.0
	check(bounded, "saturated inputs keep every garment finite and bounded")
	check(saved.weather_for("non_garment") == Gear.DRY, "unknown keys are neutral")
	var slow = Gear.new()
	var fast = Gear.new()
	slow.slots.parka = "worn"
	fast.slots.parka = "worn"
	slow.tick_clothing(10.0, true, 0.4, true)
	for _i in range(600):
		fast.tick_clothing(1.0 / 60.0, true, 0.4, true)
	check(absf(slow.wetness - fast.wetness) < 0.00001 and absf(slow.snow_cover - fast.snow_cover) < 0.00001 and absf(slow.weather_for("parka").ice - fast.weather_for("parka").ice) < 0.00001, "continuous exposure is independent of frame rate")
	print("STAGE22_CLOTHING checks=", passed + failed, " passed=", passed, " failed=", failed)
	quit(1 if failed else 0)
