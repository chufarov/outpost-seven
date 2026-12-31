extends RefCounted
class_name MorningState
const VERSION:=1
var bed:=0 # alarm, blanket, sit, stand
var cabinet_open:=false
var entry_open:=false
var door_fractions:Dictionary={}
var lamp_on:=false
var house_light_on:=false
var zone_lights:Dictionary={"bedside":true,"desk":true,"kitchen":false}
var duty_elapsed:=0.
var seated_id:=""
var tap_on:=false
var mug_water:=0.
var coffee_temp:=20.
var held:=""
var slots:Dictionary={"mug":"cupboard","holder":"brewer","paper":"shelf","spoon":"counter","jug":"counter","mic":"radio"}
var transforms:Dictionary={}
var filter_in:=false
var grounds_in:=false
var spoon_loaded:=false
var lid_open:=false
var water:=0.0
var jug_water:=1.0
var brew_started:=false
var brew_progress:=0.0
var coffee_level:=0.0
var sips:=0
var call_pending:=false
var call_emitted:=false
var call_ack:=false
var map_marked:=false
var support_requested:=false
var postcard_seen:=false
var events:Array[String]=[]
func once(event:String)->void:
	if not event in events:events.append(event)
func snapshot()->Dictionary:
	return {"version":VERSION,"bed":bed,"cabinet_open":cabinet_open,"entry_open":entry_open,"door_fractions":door_fractions.duplicate(),"lamp_on":lamp_on,"house_light_on":house_light_on,"zone_lights":zone_lights.duplicate(),"duty_elapsed":duty_elapsed,"seated_id":seated_id,"tap_on":tap_on,"mug_water":mug_water,"coffee_temp":coffee_temp,"held":held,"slots":slots.duplicate(true),"transforms":transforms.duplicate(true),"filter_in":filter_in,"grounds_in":grounds_in,"spoon_loaded":spoon_loaded,"lid_open":lid_open,"water":water,"jug_water":jug_water,"brew_started":brew_started,"brew_progress":brew_progress,"coffee_level":coffee_level,"sips":sips,"call_pending":call_pending,"call_emitted":call_emitted,"call_ack":call_ack,"map_marked":map_marked,"support_requested":support_requested,"postcard_seen":postcard_seen,"events":events.duplicate()}
func restore(data:Dictionary)->bool:
	if int(data.get("version",0))!=VERSION:return false
	for key in snapshot():
		if key in ["door_fractions","house_light_on","zone_lights","duty_elapsed","seated_id","tap_on","mug_water","coffee_temp"]:continue
		if not data.has(key):return false
	for key in ["cabinet_open","entry_open","lamp_on","filter_in","grounds_in","spoon_loaded","lid_open","brew_started","call_pending","call_emitted","call_ack","map_marked","support_requested","postcard_seen"]:
		if not data[key] is bool:return false
	if data.has("house_light_on") and not data.house_light_on is bool:return false
	if data.has("duty_elapsed") and (not (data.duty_elapsed is int or data.duty_elapsed is float) or not is_finite(float(data.duty_elapsed)) or float(data.duty_elapsed)<0 or float(data.duty_elapsed)>604800):return false
	if data.has("zone_lights"):
		if not data.zone_lights is Dictionary:return false
		for k in ["bedside","desk","kitchen"]:if not data.zone_lights.get(k) is bool:return false
	if data.has("tap_on") and not data.tap_on is bool:return false
	for k in ["mug_water","coffee_temp"]:
		if data.has(k) and (not (data[k] is int or data[k] is float) or not is_finite(float(data[k])) or float(data[k])<0 or float(data[k])>(1.001 if k=="mug_water" else 100.)):return false
	if data.has("mug_water") and float(data.mug_water)+float(data.coffee_level)>1.001:return false
	if data.has("seated_id") and (not data.seated_id is String or not data.seated_id in ["","chair_desk","chair_window","sit","bed_lie"]):return false
	if not data["held"] is String or not data["events"] is Array or not data["transforms"] is Dictionary:return false
	if not (data["bed"] is float or data["bed"] is int) or not (data["sips"] is float or data["sips"] is int):return false
	if int(data["sips"])<0:return false
	for name in data["events"]:
		if not name is String:return false
	for name in data["transforms"]:
		if not slots.has(name) or not data["transforms"][name] is Array:return false
		var vec:Array=data["transforms"][name]
		if vec.size()!=3:return false
		for q in vec:
			if not (q is float or q is int) or not is_finite(float(q)) or absf(float(q))>1500:return false
	var s=data["slots"]
	if not s is Dictionary or s.size()!=slots.size():return false
	for key in slots:
		if not s.has(key) or not s[key] is String or not s[key] in ["cupboard","brewer","shelf","counter","radio","hand","plate","prep","desk","sill","inside","surface","floor"]:return false
	var h:String=data["held"]
	if h!="" and not s.has(h):return false
	if h!="" and s[h]!="hand":return false
	var hand_count:=0
	for key in s:
		if s[key]=="hand":hand_count+=1
	if hand_count!=(0 if h=="" else 1):return false
	if int(data["bed"])<0 or int(data["bed"])>4:return false
	for key in ["water","jug_water","brew_progress","coffee_level"]:
		if not (data[key] is float or data[key] is int) or not is_finite(float(data[key])) or float(data[key])<0 or float(data[key])>1.001:return false
	if data["support_requested"] and not (data["map_marked"] and data["call_ack"]):return false
	var fractions=data.get("door_fractions",{})
	if not fractions is Dictionary:return false
	for key in fractions:
		if not key in ["entry","cabinet","lid"] or not (fractions[key] is float or fractions[key] is int) or not is_finite(float(fractions[key])) or float(fractions[key])<0. or float(fractions[key])>1.:return false
	for key in snapshot():
		if key=="version":continue
		if key=="door_fractions":door_fractions=fractions.duplicate();continue
		if key=="house_light_on":house_light_on=bool(data.get("house_light_on",true));continue
		if key=="zone_lights":zone_lights=data.get("zone_lights",{"bedside":true,"desk":true,"kitchen":house_light_on}).duplicate();continue
		if key=="duty_elapsed":duty_elapsed=float(data.get("duty_elapsed",0.));continue
		if key=="seated_id":seated_id=str(data.get("seated_id",""));continue
		if key=="tap_on":tap_on=bool(data.get("tap_on",false));continue
		if key=="mug_water":mug_water=float(data.get("mug_water",0.));continue
		if key=="coffee_temp":coffee_temp=float(data.get("coffee_temp",20.));continue
		if key=="events":events.assign(data[key])
		else:set(key,data[key])
	return true
