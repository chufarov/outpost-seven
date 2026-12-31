extends RefCounted
class_name OutpostEquipment
const WEAR=["trousers","boot_l","boot_r","parka","portable_radio","helmet","glove_l","glove_r"]
const PACK=["throw_kit","thermal","beacon"]
var held:=""
var slots:Dictionary={"trousers":"rack","boot_l":"rack","boot_r":"rack","parka":"rack","portable_radio":"rack","helmet":"rack","glove_l":"rack","glove_r":"rack","bag":"rack","throw_kit":"rack","thermal":"rack","beacon":"rack"}
var secured:Dictionary={}
var bag_open:=false
var strap_left:=false
var strap_right:=false
var pending_secure:=""
var arrived:=false
var returned:=false
var dash_cleared:=false
# Per-second deposition, rescue contact, freezing and indoor evaporation.
# These dimensionless values drive appearance, not a medical/temperature model.
const WEATHER_RATES := {
	"parka": Vector4(0.0050, 0.008, 0.0014, 0.0025),
	"trousers": Vector4(0.0025, 0.012, 0.0020, 0.0030),
	"boot_l": Vector4(0.0060, 0.024, 0.0038, 0.0022),
	"boot_r": Vector4(0.0060, 0.024, 0.0038, 0.0022),
	"glove_l": Vector4(0.0038, 0.035, 0.0028, 0.0040),
	"glove_r": Vector4(0.0038, 0.035, 0.0028, 0.0040),
}
const DRY := {"snow": 0.0, "wet": 0.0, "ice": 0.0, "drying": false}
var _weather: Dictionary = {}

# Existing scripts and v1 saves treat these as parka values. Writes must also
# be reflected in the per-item simulation (including direct writes by tools).
var snow_cover: float:
	get: return _weather.parka.snow
	set(value): _weather.parka.snow = _unit(value)
var wetness: float:
	get: return _weather.parka.wet
	set(value): _weather.parka.wet = _unit(value)

func _init() -> void:
	for key in WEATHER_RATES:
		_weather[key] = DRY.duplicate()

static func _unit(value: Variant) -> float:
	if not (value is float or value is int) or not is_finite(float(value)):
		return 0.0
	return clampf(float(value), 0.0, 1.0)

# Return an independent sample. Rendering can sample at its material update
# cadence; callers cannot mutate the underlying simulation through this view.
func weather_for(garment: String) -> Dictionary:
	return _weather.get(garment, DRY).duplicate()

func tick_clothing(dt: float, outdoors: bool, snowfall: float, rescue_contact: bool, cabin_drying: float = 1.0) -> void:
	if not is_finite(dt) or dt <= 0.0:
		return
	# Physics normally supplies ~1/60s. A paused or suspended game must not
	# simulate many minutes of exposure in a single frame on resume.
	var elapsed := minf(dt, 120.0)
	var snow_rate := _unit(snowfall)
	var room_heat := clampf(cabin_drying, 0.75, 1.35) if is_finite(cabin_drying) else 1.0
	for item: String in WEATHER_RATES:
		var s: Dictionary = _weather[item]
		var slot: String = slots[item]
		var worn := slot == "worn"
		var outside := (outdoors and (worn or slot == "hand")) or slot == "rack_vehicle"
		var rates: Vector4 = WEATHER_RATES[item]
		if outside:
			s.drying = false
			# Water freezes only if there is actually water on this item.
			# Contact comes from the rescue action, not merely being at the lake.
			var water_in := rates.y * elapsed if worn and rescue_contact else 0.0
			var freeze := minf(minf(float(s.wet) + water_in, rates.z * elapsed), 1.0 - float(s.ice))
			s.wet = clampf(float(s.wet) + water_in - freeze, 0.0, 1.0)
			s.ice = clampf(float(s.ice) + freeze, 0.0, 1.0)
			s.snow = minf(1.0, float(s.snow) + elapsed * snow_rate * rates.x)
		else:
			if s.snow == 0.0 and s.wet == 0.0 and s.ice == 0.0:
				s.drying = false
				continue
			# Rack is the interior drying bench and stays indoors even when
			# Nathan goes back outside. Meltwater is retained before evaporation.
			var melt := minf(float(s.snow), elapsed * 0.013)
			var thaw := minf(float(s.ice), elapsed * 0.007)
			var evaporation := rates.w * elapsed * (1.8 if slot == "rack" else 1.0)
			# Only gear known to be in the cabin receives the thermostat effect.
			# A rack remains indoors even if the wearer is at the lake.
			if slot == "rack" or (not outdoors and (worn or slot == "hand")):
				evaporation *= room_heat
			s.snow = maxf(0.0, float(s.snow) - melt)
			s.ice = maxf(0.0, float(s.ice) - thaw)
			s.wet = clampf(float(s.wet) + 0.72 * melt + thaw - evaporation, 0.0, 1.0)
			s.drying = s.wet > 0.0 or s.snow > 0.0 or s.ice > 0.0

func _restore_weather(data: Dictionary) -> void:
	var saved: Variant = data.get("garment_weather")
	for item: String in WEATHER_RATES:
		var clean := DRY.duplicate()
		# Older saves recorded the parka only; don't invent a history for
		# previously untracked items. The legacy fields also serve as fallback.
		if item == "parka":
			clean.snow = _unit(data.get("snow_cover", 0.0))
			clean.wet = _unit(data.get("wetness", 0.0))
		if saved is Dictionary and saved.get(item) is Dictionary:
			var entry: Dictionary = saved[item]
			for key: String in ["snow", "wet", "ice"]:
				if entry.has(key):
					clean[key] = _unit(entry[key])
			clean.drying = entry.get("drying") is bool and entry.drying and (clean.snow > 0.0 or clean.wet > 0.0 or clean.ice > 0.0)
		_weather[item] = clean

var route_events:Array[String]=[]
func dressed()->bool:
	for key in WEAR:if slots[key]!="worn" or not secured.get(key,false):return false
	return true
func packed()->bool:
	for key in PACK:if slots[key]!="bag":return false
	return true
func ready_to_ride()->bool:return dressed() and packed() and not bag_open and slots.bag=="rack_vehicle" and strap_left and strap_right and held==""
func ready_to_drive_free()->bool:
	return dressed() and held=="" and (slots.bag!="rack_vehicle" or (strap_left and strap_right))
func remove_next()->String:
	for i in range(WEAR.size()-1,-1,-1):
		var key:String=WEAR[i]
		if slots[key]=="worn":return key
	return ""
func missing()->String:
	for key in WEAR:
		if slots[key]!="worn" or not secured.get(key,false):return key
	for key in PACK:
		if slots[key]!="bag":return key
	if bag_open:return "bag_open"
	if slots.bag!="rack_vehicle":return "bag"
	if not strap_left:return "strap_left"
	if not strap_right:return "strap_right"
	return ""
func snapshot()->Dictionary:
	return {"version":1,"slots":slots.duplicate(true),"secured":secured.duplicate(true),"held":held,"pending_secure":pending_secure,"bag_open":bag_open,"strap_left":strap_left,"strap_right":strap_right,"arrived":arrived,"returned":returned,"dash_cleared":dash_cleared,"snow_cover":snow_cover,"wetness":wetness,"garment_weather":_weather.duplicate(true),"route_events":route_events.duplicate()}
func restore(d:Dictionary)->bool:
	if d.is_empty():return true # stage 01 save compatibility
	if int(d.get("version",0))!=1 or not d.get("slots") is Dictionary or not d.get("secured") is Dictionary:return false
	for key in slots:if not d.slots.has(key) or not d.slots[key] in ["rack","hand","worn","bag","rack_vehicle","ground"]:return false
	if not d.get("held") is String or not d.get("pending_secure") is String:return false
	if d.held!="" and (not slots.has(d.held) or d.slots[d.held]!="hand"):return false
	var hands:=0
	for v in d.slots.values():if v=="hand":hands+=1
	if hands!=(0 if d.held=="" else 1):return false
	for name in ["bag_open","strap_left","strap_right","arrived"]:if not d.get(name) is bool:return false
	if not d.get("route_events") is Array:return false
	slots=d.slots.duplicate(true);secured=d.secured.duplicate(true);held=d.held;pending_secure=d.pending_secure;bag_open=d.bag_open;strap_left=d.strap_left;strap_right=d.strap_right;arrived=d.arrived;returned=bool(d.get("returned",false));dash_cleared=bool(d.get("dash_cleared",arrived));route_events.assign(d.route_events)
	_restore_weather(d)
	return true
