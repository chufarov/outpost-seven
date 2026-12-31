extends RefCounted
class_name OutpostSave
const TERRAIN_REVISION:=34
const PATH:="user://outpost7_morning_v1.json"
static func save(data:Dictionary,path:String=PATH)->bool:
	var tmp:=path+".tmp"
	var f:=FileAccess.open(tmp,FileAccess.WRITE)
	if f==null:return false
	f.store_string(JSON.stringify(data));f.flush();f.close()
	var check=JSON.parse_string(FileAccess.get_file_as_string(tmp))
	if not check is Dictionary:return false
	var abs:=ProjectSettings.globalize_path(path);var ab:=ProjectSettings.globalize_path(tmp)
	if FileAccess.file_exists(path):
		if DirAccess.copy_absolute(abs,abs+".bak")!=OK:return false
	return DirAccess.rename_absolute(ab,abs)==OK
static func load_data(path:String=PATH)->Dictionary:
	for p in [path,path+".bak"]:
		if FileAccess.file_exists(p):
			var d=JSON.parse_string(FileAccess.get_file_as_string(p))
			if d is Dictionary:return d
	return {}


# Older saves store world coordinates on the former snow surface. Shift only
# records which fall on an actual drift, using the same triangle interpolation.
# The parsed old save is not written back. A new save already uses new heights.
static func migrate_terrain(data:Dictionary,surface:ValleySurface)->void:
	var saved=data.get("terrain_revision",0)
	if (saved is int or saved is float) and saved>=TERRAIN_REVISION:return
	lift_point(data.get("player"),surface)
	var departure=data.get("departure")
	if departure is Dictionary:
		var sled=departure.get("vehicle")
		if sled is Dictionary:lift_point(sled.get("position"),surface)
		lift_marks(departure.get("tracks"),surface)
	lift_marks(data.get("footprints"),surface)
	var state=data.get("state")
	if state is Dictionary and state.get("slots") is Dictionary and state.get("transforms") is Dictionary:
		for id in state.transforms:
			if state.slots.get(id) in ["surface","floor"]:lift_point(state.transforms[id],surface)
	data["terrain_revision"]=TERRAIN_REVISION

static func lift_marks(data:Variant,surface:ValleySurface)->void:
	var records=data.get("records") if data is Dictionary else data
	if not records is Array:return
	for row in records:lift_point(row,surface)

static func lift_point(elements:Variant,surface:ValleySurface)->void:
	if not elements is Array or elements.size()<3:return
	for i in 3:
		var v=elements[i]
		if not (v is int or v is float) or not is_finite(float(v)) or absf(float(v))>1500.:return
	var lift:=surface.snowdrift_height(float(elements[0]),float(elements[2]))
	if lift>0.:elements[1]=float(elements[1])+lift
