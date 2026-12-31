extends RefCounted
## Optional cabin activities. No story flags, mission clock, hand ownership or save I/O.
## resolve() only offers an action; commit() changes state at hand contact.
const Weather = preload("res://graphics/arctic_weather.gd")
const HEAT_NAMES := ["экономный", "обычный", "усиленный"]
const DRY_RATES := [0.75, 1.0, 1.35]
const FRONT_NAMES := {
	Weather.Front.CLEAR: "ясно", Weather.Front.TWILIGHT: "облачные сумерки",
	Weather.Front.OVERCAST: "сплошная облачность", Weather.Front.LIGHT_SNOW: "небольшой снег",
	Weather.Front.SNOW: "снег", Weather.Front.HEAVY_SNOW: "сильный снег",
	Weather.Front.DRIFT: "позёмка", Weather.Front.BLIZZARD: "метель",
	Weather.Front.FOG: "туман", Weather.Front.CLEARING: "прояснение",
}
const NAMES := {"fridge":"Холодильник", "breakfast":"Завтрак", "breakfast_plate":"Завтрак", "thermostat":"Регулятор отопления", "weather_station":"Метеосводка"}
const DEFAULT_DRAWERS := ["drawer_0", "drawer_1", "drawer_2", "drawer_3", "drawer_4", "drawer_5"]
const SHELF_ACCESS := 0.70
var fridge_open := false
var fridge_fraction := 0.0
var drawer_open: Dictionary = {}
var drawer_fraction: Dictionary = {}
var breakfast_ready := false
var meal_count := 0
var heater_level := 1

func _init() -> void:
	configure_drawers(DEFAULT_DRAWERS)

func configure_drawers(ids: Array) -> void:
	var flags := {}
	var fractions := {}
	for id in ids:
		if id is String and id.begins_with("drawer_") and id.length() > 7:
			flags[id] = drawer_open.get(id, false)
			fractions[id] = drawer_fraction.get(id, 0.0)
	drawer_open = flags
	drawer_fraction = fractions

func label(id:String) -> String:
	return "Выдвижной ящик" if drawer_open.has(id) else str(NAMES.get(id, ""))

func resolve(kind:String, id:String, hands_free:bool = true) -> String:
	if kind != "interact" or label(id).is_empty():
		return ""
	if id == "weather_station":
		return "house_weather"
	if not hands_free:
		return "!Освободите руку."
	if drawer_open.has(id):
		return ("house_close_" if drawer_open[id] else "house_open_") + id
	match id:
		"fridge": return "house_close_fridge" if fridge_open else "house_open_fridge"
		"breakfast", "breakfast_plate":
			if breakfast_ready:
				return "house_eat"
			if id == "breakfast_plate":
				return "!Продукты в холодильнике."
			if not fridge_open or fridge_fraction < SHELF_ACCESS:
				return "!Откройте холодильник."
			return "house_serve"
		"thermostat": return "house_heat_%d" % ((heater_level + 1) % HEAT_NAMES.size())
	return ""

func hint(id:String, hands_free:bool = true) -> String:
	var action := resolve("interact", id, hands_free)
	if action.is_empty(): return ""
	if action.begins_with("!"): return action.substr(1)
	match action:
		"house_open_fridge": return "E   Открыть холодильник"
		"house_close_fridge": return "E   Закрыть холодильник"
		"house_eat": return "E   Позавтракать"
		"house_serve": return "E   Приготовить порцию завтрака"
		"house_weather": return "E   Прочитать метеосводку"
	if drawer_open.has(id):
		return "E   Задвинуть ящик" if drawer_open[id] else "E   Выдвинуть ящик"
	return "Отопление: %s · E   Переключить на %s" % [HEAT_NAMES[heater_level], HEAT_NAMES[(heater_level + 1) % HEAT_NAMES.size()]]

func commit(action:String, weather:Weather = null) -> String:
	match action:
		"house_open_fridge": fridge_open = true
		"house_close_fridge": fridge_open = false
		"house_serve":
			if not breakfast_ready and fridge_open and fridge_fraction >= SHELF_ACCESS:
				breakfast_ready = true
				return "Завтрак готов."
		"house_eat":
			if breakfast_ready:
				breakfast_ready = false
				meal_count = mini(1_000_000, meal_count + 1)
				return "Вы позавтракали."
		"house_weather": return weather_report(weather)
		"house_heat_0", "house_heat_1", "house_heat_2":
			heater_level = int(action.right(1))
			return "Отопление: %s режим." % HEAT_NAMES[heater_level]
		_:
			for prefix:String in ["house_open_", "house_close_"]:
				if action.begins_with(prefix):
					var id := action.trim_prefix(prefix)
					if drawer_open.has(id): drawer_open[id] = prefix == "house_open_"
					break
	return ""

func drying_multiplier() -> float:
	return float(DRY_RATES[heater_level])

## The next tendency is the actual next front on the weather controller's route
## at this story phase, not a forecast of another mission or a made-up sensor value.
func weather_report(weather:Weather) -> String:
	if not is_instance_valid(weather) or not FRONT_NAMES.has(weather.weather_state):
		return "Метеосводка недоступна."
	var p := clampi(weather.phase, 0, Weather.ROUTES.size() - 1)
	var next_front := weather.front_at(p, weather.phase_elapsed + float(Weather.FRONT_SECONDS[p]))
	var wind := "слабый" if weather.wind_strength < 0.35 else ("умеренный" if weather.wind_strength < 0.72 else "сильный")
	return "%s · Сейчас: %s, ветер %s. Далее по сводке: %s." % [weather.clock_text(), FRONT_NAMES[weather.weather_state], wind, FRONT_NAMES[next_front]]

## Optional callable(id, old_fraction, new_fraction) lets world geometry veto
## an individual step if Nathan enters the sweep. Other hinges keep moving.
func tick(dt:float, motion_allowed:Callable = Callable()) -> void:
	if not is_finite(dt) or dt <= 0.0: return
	fridge_fraction = _advance("fridge", fridge_fraction, fridge_open, dt * 1.85, motion_allowed)
	for id:String in drawer_open:
		drawer_fraction[id] = _advance(id, drawer_fraction[id], drawer_open[id], dt * 2.8, motion_allowed)

func _advance(id:String, old:float, opened:bool, step:float, allowed:Callable) -> float:
	var goal := 1.0 if opened else 0.0
	if old == goal: return old
	var candidate := move_toward(old, goal, step)
	return candidate if not allowed.is_valid() or allowed.call(id, old, candidate) else old

func snapshot() -> Dictionary:
	return {"version":1, "fridge_open":fridge_open, "fridge_fraction":fridge_fraction,
		"drawer_open":drawer_open.duplicate(), "drawer_fraction":drawer_fraction.duplicate(),
		"breakfast_ready":breakfast_ready, "meal_count":meal_count, "heater_level":heater_level}

func _number(value:Variant, low:float, high:float, integer:bool = false) -> bool:
	if not (value is int or value is float): return false
	var n := float(value)
	return is_finite(n) and n >= low and n <= high and (not integer or floor(n) == n)

## Absent in older saves: restore defaults, even if the previous session had open doors.
## A malformed new record is rejected atomically; ignored unknown drawers do not become targets.
func restore(record:Variant) -> bool:
	if record == null or (record is Dictionary and record.is_empty()):
		fridge_open = false
		fridge_fraction = 0.0
		breakfast_ready = false
		meal_count = 0
		heater_level = 1
		for id:String in drawer_open:
			drawer_open[id] = false
			drawer_fraction[id] = 0.0
		return true
	if not record is Dictionary: return false
	var d:Dictionary = record
	if not _number(d.get("version"), 1, 1): return false
	if not d.get("fridge_open") is bool or not d.get("breakfast_ready") is bool: return false
	if not _number(d.get("fridge_fraction"), 0, 1) or not _number(d.get("meal_count"), 0, 1_000_000, true) or not _number(d.get("heater_level"), 0, 2, true): return false
	if not d.get("drawer_open") is Dictionary or not d.get("drawer_fraction") is Dictionary: return false
	for id:String in drawer_open:
		if not d.drawer_open.get(id, false) is bool or not _number(d.drawer_fraction.get(id, 0.0), 0, 1): return false
	fridge_open = d.fridge_open
	fridge_fraction = float(d.fridge_fraction)
	breakfast_ready = d.breakfast_ready
	meal_count = int(d.meal_count)
	heater_level = int(d.heater_level)
	for id:String in drawer_open:
		drawer_open[id] = d.drawer_open.get(id, false)
		drawer_fraction[id] = float(d.drawer_fraction.get(id, 0.0))
	return true
