extends Resource
class_name InteractionProfile
## Personal accessibility preferences, independent of the save slot.
const DEFAULT_PATH="user://interaction_settings.cfg"
const NAMES=["Реалистичный","Комфортный","Свободный","Пользовательский"]
const RANGES={
	"detection_distance":[1.5,4.0],"interaction_radius_scale":[1.0,2.0],
	"cone_degrees":[5.0,35.0],"selection_sensitivity":[0.1,1.0],
	"stabilization_seconds":[0.0,1.0],"hint_hold_seconds":[0.0,1.0],
	"aim_assist":[0.0,1.0],"hint_size":[16.0,32.0]
}
const BOOL_KEYS=["auto_select_nearest","cycle_candidates","crosshair","show_hints","show_item_name"]
const ACTIONS={
	"forward":"Вперёд","back":"Назад","left":"Влево","right":"Вправо",
	"run":"Бег","crouch":"Присесть","stand":"Встать / тормоз","freelook":"Свободный взгляд",
	"slow_walk":"Медленная ходьба","fast_walk":"Быстрый шаг","kneel":"На колено",
	"interact":"Взаимодействие","place":"Положить / транспорт","primary":"Использовать",
	"secondary":"Осмотреть","drop":"Отпустить","radio":"Связь","map":"Карта","cancel":"Отменить",
	"cycle_target":"Следующая цель","ignition":"Зажигание","lights":"Освещение транспорта",
	"reverse":"Ручной реверс","recenter":"Вернуть взгляд (транспорт)",
	"vehicle_engine":"Двигатель (транспорт)","vehicle_radio":"Рация (транспорт)","ride_view":"Камера (транспорт)"
}
const VEHICLE_MODES=["Обычный","Реалистичный"]
# Same physical button can be used in disjoint contexts, never for two
# vehicle actions or two walking actions. Headlamp and pause are shared.
const VEHICLE_ONLY=["ignition","lights","reverse","recenter","vehicle_engine","vehicle_radio","ride_view"]
const WALK_ONLY=["radio","fast_walk","run","crouch","freelook","slow_walk","kneel","secondary","drop","map","cancel","cycle_target"]
@export var vehicle_mode:int=0
@export_range(0,3) var preset:int=2
@export var detection_distance:float=4.0
@export var interaction_radius_scale:float=1.8
@export var cone_degrees:float=30.0
@export var selection_sensitivity:float=.6
@export var stabilization_seconds:float=.4
@export var hint_hold_seconds:float=.4
@export var auto_select_nearest:bool=true
@export var cycle_candidates:bool=true
@export var aim_assist:float=.8
@export var hint_size:int=20
@export var crosshair:bool=true
@export var show_hints:bool=true
@export var show_item_name:bool=true
@export var bindings:Dictionary={}
var _hint_regex:RegEx
var _hint_cache_raw:=""
var _hint_cache_id:=""
var _hint_cache_name:=""
var _hint_cache_result:=""
var _hint_cache_show_name:=false
var _hint_cache_valid:=false

func invalidate_hint_cache()->void:
	_hint_cache_valid=false


func apply_preset(index:int)->void:
	if index<0 or index>2:return
	preset=index
	detection_distance=[3.5,3.6,4.0][index]
	interaction_radius_scale=[1.1,1.35,1.8][index]
	cone_degrees=[12.0,18.0,30.0][index]
	selection_sensitivity=[1.0,.8,.6][index]
	stabilization_seconds=[.25,.35,.4][index]
	hint_hold_seconds=stabilization_seconds
	auto_select_nearest=true;cycle_candidates=true
	aim_assist=[.1,.4,.8][index]

func copy_preferences_from(source:InteractionProfile)->void:
	preset=source.preset
	vehicle_mode=source.vehicle_mode
	for key in RANGES:set(key,source.get(key))
	for key in BOOL_KEYS:set(key,source.get(key))
	bindings=source.bindings.duplicate(true)
	invalidate_hint_cache()

func save_to(path:String=DEFAULT_PATH)->Error:
	var cfg:=ConfigFile.new()
	cfg.set_value("interaction","preset",preset)
	for key in RANGES:cfg.set_value("interaction",key,get(key))
	for key in BOOL_KEYS:cfg.set_value("interaction",key,get(key))
	cfg.set_value("input","bindings",bindings)
	cfg.set_value("vehicle","mode",vehicle_mode)
	return cfg.save(path)

func load_from(path:String=DEFAULT_PATH)->Error:
	var cfg:=ConfigFile.new()
	var result:=cfg.load(path)
	if result!=OK:return result
	var p:Variant=cfg.get_value("interaction","preset",2)
	preset=clampi(int(p),0,3) if p is int else 2
	for key in RANGES:
		var v:Variant=cfg.get_value("interaction",key,get(key))
		if (v is float or v is int) and is_finite(float(v)):
			var val:float=clampf(float(v),RANGES[key][0],RANGES[key][1])
			set(key,int(val) if key=="hint_size" else val)
	for key in BOOL_KEYS:
		var v:Variant=cfg.get_value("interaction",key,get(key))
		if v is bool:set(key,v)
	var vm:Variant=cfg.get_value("vehicle","mode",0)
	vehicle_mode=clampi(int(vm),0,1) if vm is int else 0
	var saved:Variant=cfg.get_value("input","bindings",{})
	bindings=saved.duplicate(true) if saved is Dictionary else {}
	invalidate_hint_cache()
	return OK

static func event_for(code:Dictionary)->InputEvent:
	if code.get("kind")=="key" and code.get("code") is int and code.code>0:
		var e:=InputEventKey.new();e.physical_keycode=code.code as Key;return e
	if code.get("kind")=="mouse" and code.get("code") in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_XBUTTON1,MOUSE_BUTTON_XBUTTON2]:
		var e:=InputEventMouseButton.new();e.button_index=code.code as MouseButton;return e
	return null

static func code_for(event:InputEvent)->Dictionary:
	if event is InputEventKey and event.physical_keycode>0:return {"kind":"key","code":int(event.physical_keycode)}
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_XBUTTON1,MOUSE_BUTTON_XBUTTON2]:return {"kind":"mouse","code":int(event.button_index)}
	return {}

static func equivalent(a:InputEvent,b:InputEvent)->bool:
	return code_for(a)==code_for(b) and not code_for(a).is_empty()

func requested_event(action:String)->InputEvent:
	if bindings.get(action) is Dictionary:
		var e:=event_for(bindings[action])
		if e!=null:return e
	if InputMap.has_action(action):
		var current:=InputMap.action_get_events(action)
		if current.size()>0:return current[0]
	return null

static func disjoint_context(a:String,b:String)->bool:
	return (a in VEHICLE_ONLY and b in WALK_ONLY) or (b in VEHICLE_ONLY and a in WALK_ONLY)

func conflict(action:String,event:InputEvent)->String:
	for other in InputMap.get_actions():
		if str(other)==action or str(other).begins_with("ui_") or disjoint_context(action,str(other)):continue
		for e in InputMap.action_get_events(other):
			if equivalent(e,event):return str(other)
		if bindings.get(other) is Dictionary:
			var e:=event_for(bindings[other])
			if e!=null and equivalent(e,event):return str(other)
	return ""

func bind(action:String,event:InputEvent)->bool:
	if not ACTIONS.has(action) or not InputMap.has_action(action):return false
	var code:=code_for(event)
	if code.is_empty() or (event is InputEventKey and (event.physical_keycode==KEY_ESCAPE or event.ctrl_pressed or event.alt_pressed or event.meta_pressed)):return false
	if conflict(action,event)!="":return false
	bindings[action]=code
	return true

func apply_input_bindings()->void:
	invalidate_hint_cache()
	for action in bindings.keys():
		if not ACTIONS.has(action) or not InputMap.has_action(action) or not bindings[action] is Dictionary:continue
		var e:=event_for(bindings[action])
		if e==null or (e is InputEventKey and e.physical_keycode==KEY_ESCAPE) or conflict(action,e)!="":continue
		InputMap.action_erase_events(action)
		InputMap.action_add_event(action,e)

static func binding_text(event:InputEvent)->String:
	if event is InputEventKey:
		match event.physical_keycode:
			KEY_SPACE:return "ПРОБЕЛ"
			KEY_BACKSPACE:return "BACKSPACE"
			KEY_ESCAPE:return "ESC"
			_:return OS.get_keycode_string(event.physical_keycode).to_upper()
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:return "ЛКМ"
			MOUSE_BUTTON_RIGHT:return "ПКМ"
			MOUSE_BUTTON_MIDDLE:return "СКМ"
			MOUSE_BUTTON_XBUTTON1:return "МЫШЬ 4"
			MOUSE_BUTTON_XBUTTON2:return "МЫШЬ 5"
	return "—"

static func action_text(action:String)->String:
	if not InputMap.has_action(action):return "—"
	var events:=InputMap.action_get_events(action)
	return binding_text(events[0]) if not events.is_empty() else "—"

func format_hint(raw:String,id:String="",item_name:String="")->String:
	if not show_hints or raw.is_empty():return ""
	var mapping={"E":"interact","F":"place","R":"radio","G":"drop","Q":"call","T":"headlamp","L":"lights","M":"map","I":"ignition","V":"reverse","ПРОБЕЛ":"stand","ЛКМ":"primary","ПКМ":"secondary","TAB":"equipment","BACKSPACE":"cancel"}
	# Replace tokens in one pass so E rebound to F does not get replaced twice.
	if _hint_regex==null:
		_hint_regex=RegEx.new()
		_hint_regex.compile("(?<![А-Яа-яЁёA-Za-z0-9_])(BACKSPACE|ПРОБЕЛ|ЛКМ|ПКМ|TAB|[EFRGQTLMIV])(?![А-Яа-яЁёA-Za-z0-9_])")
	var result:=""
	var cursor:=0
	for token in _hint_regex.search_all(raw):
		result+=raw.substr(cursor,token.get_start()-cursor)
		var key:=token.get_string()
		var replacement:=action_text(mapping[key])
		result+=key if replacement=="—" else replacement
		cursor=token.get_end()
	result+=raw.substr(cursor)
	if show_item_name and not id.is_empty() and not item_name.is_empty() and not result.to_lower().contains(item_name.to_lower()):
		result=item_name+"  ·  "+result
	return result

func apply_hud(hint:Label,cross:Label,raw:String,id:String="",item_name:String="",gameplay_visible:bool=true)->void:
	hint.visible=gameplay_visible and show_hints
	cross.visible=gameplay_visible and crosshair
	if hint.get_theme_font_size("font_size")!=hint_size:hint.add_theme_font_size_override("font_size",hint_size)
	if not _hint_cache_valid or raw!=_hint_cache_raw or id!=_hint_cache_id or item_name!=_hint_cache_name or show_item_name!=_hint_cache_show_name:
		_hint_cache_raw=raw;_hint_cache_id=id;_hint_cache_name=item_name;_hint_cache_show_name=show_item_name
		_hint_cache_valid=true;_hint_cache_result=format_hint(raw,id,item_name) if show_hints else ""
	if not show_hints:
		hint.text="";_hint_cache_valid=false
	elif hint.text!=_hint_cache_result:hint.text=_hint_cache_result

static func register_vehicle_defaults()->Key:
	var ride_view_key:=KEY_B
	for e in InputMap.action_get_events("headlamp"):
		if e is InputEventKey and e.physical_keycode==KEY_B:ride_view_key=KEY_N
	for pair in [["ignition",KEY_I],["lights",KEY_L],["reverse",KEY_V],["recenter",KEY_C],["ride_view",ride_view_key],["vehicle_engine",KEY_R],["vehicle_radio",KEY_Q]]:
		register_vehicle_action(pair[0],pair[1])
	return ride_view_key

static func register_vehicle_action(action:String,key:Key)->void:
	if not InputMap.has_action(action):InputMap.add_action(action)
	if not InputMap.action_get_events(action).is_empty():return
	# Existing remapped headlamps and controls from live saves must remain valid.
	for candidate in [key,KEY_N,KEY_J,KEY_K,KEY_H,KEY_U,KEY_O,KEY_P,KEY_X,KEY_1,KEY_2]:
		var e:=InputEventKey.new();e.physical_keycode=candidate
		if new().conflict(action,e)=="":
			InputMap.action_add_event(action,e)
			return

