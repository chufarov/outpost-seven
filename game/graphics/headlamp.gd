extends Node3D
class_name RescueHeadlamp
const MODES:=["Выключен","Рассеянный","Рабочий","Дальний"]
var mode:=0
var mounted:=false
var binding:=KEY_T
var flood:SpotLight3D
var spot:SpotLight3D
var model:Node3D
func load_binding()->void:
	var cfg:=ConfigFile.new();if cfg.load("user://headlamp.cfg")==OK:binding=int(cfg.get_value("controls","key",KEY_T))
	if not InputMap.has_action("headlamp"):InputMap.add_action("headlamp")
	if not bind_key(binding,false):bind_key(KEY_T,false)

func _ready()->void:
	load_binding()
	var p:=load("res://assets/gear_headlamp.glb") as PackedScene
	if p!=null:model=p.instantiate();model.position=Vector3(0,.075,.10);add_child(model);model.visible=false
	flood=SpotLight3D.new();flood.name="WideHeadlamp";flood.position=Vector3(0,.075,-.025);flood.light_color=Color(.84,.91,1.);flood.spot_angle=53.;flood.spot_attenuation=1.65;flood.spot_range=9.;flood.light_energy=.55;add_child(flood)
	spot=SpotLight3D.new();spot.name="FocusedHeadlamp";spot.position=Vector3(0,.075,-.025);spot.light_color=Color(.88,.94,1.);spot.spot_angle=18.;spot.spot_attenuation=1.4;spot.spot_range=25.;add_child(spot)
	apply_mode()
func cycle()->int:
	if not mounted:return mode
	mode=(mode+1)%MODES.size();apply_mode();return mode
func set_mode(n:int)->void:
	mode=clampi(n,0,3);apply_mode()
func set_mounted(v:bool)->void:
	if mounted==v:return
	mounted=v;apply_mode()
func apply_mode()->void:
	if not is_instance_valid(flood):return
	if is_instance_valid(model):model.visible=mounted
	flood.visible=mounted and mode>0
	spot.visible=mounted and mode>=2
	flood.light_energy=[0.,.62,1.12,.84][mode];flood.spot_range=[1.,9.,14.,14.][mode]
	spot.light_energy=[0.,0.,2.2,4.0][mode];spot.spot_range=[1.,1.,24.,42.][mode];spot.spot_angle=18. if mode<3 else 13.
func apply_quality(q:int)->void:
	if is_instance_valid(spot):spot.shadow_enabled=q>=1
	if is_instance_valid(flood):flood.shadow_enabled=false

func bind_key(k:int,persist:=true)->bool:
	if k<=0:return false
	for action in InputMap.get_actions():
		if action=="headlamp" or str(action).begins_with("ui_"):continue
		for e in InputMap.action_get_events(action):
			if e is InputEventKey and int(e.physical_keycode)==k:return false
	binding=k;InputMap.action_erase_events("headlamp");var event:=InputEventKey.new();event.physical_keycode=k;InputMap.action_add_event("headlamp",event)
	if persist:var cfg:=ConfigFile.new();cfg.set_value("controls","key",binding);cfg.save("user://headlamp.cfg")
	return true
