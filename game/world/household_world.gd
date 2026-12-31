extends RefCounted
class_name CabinHouseholdWorld
# Physical optional household props; mission state remains in HouseholdController.
const FRIDGE_PIVOT:=Vector3(-.816,0,-1.622)
const DRAWER_X:=[.35,1.02,1.69,2.36,3.03,3.70]
const DRAWER_TRAVEL:=.34
const FRIDGE_ANGLE:=-1.42
var cabin:Node
var fridge:Node3D
var drawers:Dictionary={}
var drawer_base:Dictionary={}
var physical_fridge:=0.
var physical_drawers:Dictionary={}
var breakfast_plate:Node3D
var empty_dish:MeshInstance3D
var meal_tin:Node3D
var fridge_light:OmniLight3D
var food_mode:=-1
var thermostat_label:Label3D
var thermostat_knob:Node3D
var weather_label:Label3D
var breakfast_target:Area3D
var meal_shelf:=Vector3(-.421,1.167,-1.914)
var meal_counter:=Vector3(.50,.98,-1.82)
var ui_tick:=0.
const WEATHER_SHORT:=["ЯСНО","СУМЕРКИ","ОБЛАКА","СНЕГ","СНЕГ","СНЕГОПАД","ПОЗЁМКА","МЕТЕЛЬ","ТУМАН","ЯСНЕЕТ"]
const HEAT_SHORT:=["ЭКО","НОРМ","ТЕПЛО"]
func setup(w:Node)->void:
	cabin=w
	cabin.asset("fridge_stage23",Vector3(-.53,0,-1.92))
	# Real cavity: thin side/back and low/high support blocks rather than a solid
	# box through which the food would be visually clickable but never reachable.
	for x in [-.805,-.255]:cabin.collider(Vector3(x,.825,-1.945),Vector3(.04,1.65,.53))
	cabin.collider(Vector3(-.53,.825,-2.195),Vector3(.55,1.65,.045))
	cabin.collider(Vector3(-.53,.115,-1.92),Vector3(.55,.23,.55))
	cabin.collider(Vector3(-.53,1.62,-1.92),Vector3(.55,.06,.55))
	fridge_light=OmniLight3D.new();fridge_light.name="FridgeInteriorLight";fridge_light.position=Vector3(-.53,1.52,-1.76);fridge_light.light_color=Color(.86,.91,1.);fridge_light.light_energy=.23;fridge_light.omni_range=.60;fridge_light.shadow_enabled=false;fridge_light.visible=false;cabin.add_child(fridge_light)
	meal_tin=cabin.asset("stage23_meal_tin",Vector3(-.421,1.128,-1.914))
	fridge=cabin.asset("fridge_door_stage23",FRIDGE_PIVOT)
	cabin.objects["fridge"]=fridge
	cabin.collider(Vector3(.285,.85,.022),Vector3(.57,1.55,.045),fridge)
	cabin.target("fridge",Vector3(.50,.96,.092),.10,fridge)
	for i in range(DRAWER_X.size()):
		var id:="drawer_"+str(i);var loc:=Vector3(DRAWER_X[i],.61,-1.60)
		var mesh:Node3D=cabin.asset("stage23_kitchen_drawer",loc)
		drawers[id]=mesh;drawer_base[id]=loc;physical_drawers[id]=0.
		cabin.objects[id]=mesh
		cabin.collider(Vector3(0,0,-.175),Vector3(.60,.21,.46),mesh)
		cabin.target(id,Vector3(0,0,.065),.09,mesh)
	breakfast_plate=cabin.asset("stage24_breakfast",meal_counter);breakfast_plate.visible=false
	var dish:=breakfast_plate.find_child("Dish",true,false) as MeshInstance3D
	if dish!=null:
		empty_dish=dish.duplicate() as MeshInstance3D;cabin.add_child(empty_dish);empty_dish.name="EmptyBreakfastDish";empty_dish.global_transform=dish.global_transform;empty_dish.hide()
	breakfast_target=cabin.target("breakfast",meal_shelf,.095);cabin.set_target_enabled("breakfast",false)
	var thermostat:Node3D=cabin.asset("stage23_thermostat",Vector3(-4.070,1.35,.64));thermostat.rotation.y=PI/2.
	cabin.target("thermostat",Vector3(.028,.038,.045),.10,thermostat)
	thermostat_knob=thermostat.find_child("ThermostatKnob",true,false) as Node3D
	thermostat_label=screen_label(thermostat,Vector3(0,.091,.0325),"НОРМ",.0010)
	var receiver:Node3D=cabin.asset("stage23_weather_receiver",Vector3(-3.265,.8175,1.225));receiver.rotation.y=PI
	cabin.target("weather_station",Vector3(0,.08,.04),.095,receiver)
	weather_label=screen_label(receiver,Vector3(-.019,.087,.0385),"СНЕГ",.00125)
func screen_label(parent:Node3D,at:Vector3,value:String,pixel:float)->Label3D:
	var label:=Label3D.new();label.text=value;label.font_size=18;label.outline_size=0;label.pixel_size=pixel;label.modulate=Color(.73,.92,.78);label.no_depth_test=false;parent.add_child(label);label.position=at
	return label
func motion_allowed(id:String,a:float,b:float,player:Node3D)->bool:
	return fridge_clear(a,b,player) if id=="fridge" else drawer_clear(id,a,b,player)
func update_displays(household,weather:ArcticWeather,dt:float)->void:
	ui_tick+=dt
	if ui_tick<.25:return
	ui_tick=0.
	var heat:String=HEAT_SHORT[household.heater_level];var front:String=WEATHER_SHORT[clampi(weather.weather_state,0,WEATHER_SHORT.size()-1)]
	if thermostat_label.text!=heat:
		thermostat_label.text=heat
		if thermostat_knob!=null:thermostat_knob.rotation.z=deg_to_rad(40.-40.*household.heater_level)
	if weather_label.text!=front:weather_label.text=front

func overlaps_player(player:Node3D,center:Vector3,extent:Vector3,basis:Basis=Basis.IDENTITY)->bool:
	if not is_instance_valid(player):return false
	var local:=basis.inverse()*(player.global_position-center)
	var height:float=player.stance_height
	var radius:=.24
	return absf(local.x)<extent.x+radius and absf(local.z)<extent.z+radius and local.y+height>-extent.y and local.y<extent.y
func fridge_clear(a:float,b:float,player:Node3D)->bool:
	for k in range(1,9):
		var f:=lerpf(a,b,float(k)/8.);var rot:=Basis(Vector3.UP,FRIDGE_ANGLE*f)
		if overlaps_player(player,FRIDGE_PIVOT+rot*Vector3(.285,.85,.022),Vector3(.285,.775,.0225),rot):return false
	return true
func drawer_clear(id:String,a:float,b:float,player:Node3D)->bool:
	if not drawer_base.has(id):return false
	for k in range(1,9):
		var f:=lerpf(a,b,float(k)/8.)
		var center:Vector3=drawer_base[id]+Vector3(0,0,f*DRAWER_TRAVEL-.175)
		if overlaps_player(player,center,Vector3(.30,.105,.23)):return false
	return true
func can_toggle(id:String,household,player:Node3D)->bool:
	if id=="fridge":return fridge_clear(physical_fridge,0. if household.fridge_open else 1.,player)
	if drawers.has(id):return drawer_clear(id,float(physical_drawers[id]),0. if household.drawer_open[id] else 1.,player)
	return true
func update(household,player:Node3D,force:bool=false)->void:
	if not is_instance_valid(fridge):return
	var f:float=household.fridge_fraction
	if not force and not is_equal_approx(f,physical_fridge) and not fridge_clear(physical_fridge,f,player):household.fridge_fraction=physical_fridge;f=physical_fridge
	if force or not is_equal_approx(f,physical_fridge):fridge.rotation.y=FRIDGE_ANGLE*f;physical_fridge=f
	for id in drawers:
		var v:float=household.drawer_fraction[id];var old:float=physical_drawers[id]
		if not force and not is_equal_approx(old,v) and not drawer_clear(id,old,v,player):household.drawer_fraction[id]=old;v=old
		if force or not is_equal_approx(old,v):drawers[id].position=drawer_base[id]+Vector3(0,0,DRAWER_TRAVEL*v);physical_drawers[id]=v
	if fridge_light.visible!=(physical_fridge>.08):fridge_light.visible=physical_fridge>.08
	var mode:=2 if household.breakfast_ready else 1 if physical_fridge>=.70 else 0
	if force or food_mode!=mode:
		food_mode=mode;breakfast_plate.visible=household.breakfast_ready;meal_tin.visible=not household.breakfast_ready
		if empty_dish!=null:empty_dish.visible=not household.breakfast_ready and household.meal_count>0
		breakfast_target.position=meal_counter+Vector3(0,.044,0) if household.breakfast_ready else meal_shelf
		cabin.set_target_enabled("breakfast",mode!=0)
