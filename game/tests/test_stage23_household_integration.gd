extends SceneTree
var count:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,what:String)->void:
	count+=1
	if not ok:failed+=1;push_error("FAIL "+what)
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	var c:CabinWorld=g.cabin
	var w:CabinHouseholdWorld=c.household_world
	g.state.bed=4;g.player.active=true;g.player.position=Vector3(0,0,.4)
	g.refresh()
	ck(w.fridge!=null and w.drawers.size()==6 and c.targets.has("thermostat") and c.targets.has("weather_station"),"real objects and targets")
	var ids:Array[String]=["fridge","drawer_0","drawer_1","drawer_2","drawer_3","drawer_4","drawer_5"]
	for id in ids:
		ck(g.resolve("interact",id)=="house_open_"+id,"resolve "+id)
		ck(g.perform("interact",id),"begin "+id);await g.wait_idle()
		for i in range(45):await physics_frame
		ck(is_equal_approx(w.physical_fridge if id=="fridge" else float(w.physical_drawers[id]),1.),"physical open "+id)
	ck(is_equal_approx(w.fridge.rotation.y,-1.42) and w.fridge_light.visible,"hinge and lamp")
	ck(c.targets.breakfast.collision_layer==2 and w.meal_tin.visible,"shelf reachable when opened")
	ck(g.perform("interact","breakfast"),"serve");await g.wait_idle()
	ck(w.breakfast_plate.visible and not w.meal_tin.visible,"plate visible and tin removed")
	ck(g.perform("interact","breakfast"),"eat");await g.wait_idle()
	ck(g.household.meal_count==1 and not w.breakfast_plate.visible,"repeatable meal")
	ck(g.perform("interact","thermostat"),"thermostat");await g.wait_idle()
	ck(g.household.heater_level==2,"heat state")
	ck(g.perform("interact","weather_station"),"forecast");await g.wait_idle()
	ck(not g.household.weather_report(c.weather).is_empty(),"real weather report")
	g.player.position=Vector3(.35,0,-1.28)
	ck(not w.can_toggle("drawer_0",g.household,g.player),"occupied drawer sweep blocked")
	g.player.position=Vector3(0,0,.4)
	var saved:Dictionary=g.household.snapshot()
	for id in ids:
		ck(g.perform("interact",id),"close "+id);await g.wait_idle()
		for i in range(45):await physics_frame
		ck(is_zero_approx(w.physical_fridge if id=="fridge" else float(w.physical_drawers[id])),"closed "+id)
	ck(not w.fridge_light.visible and c.targets.breakfast.collision_layer==0,"closed fridge blocks food")
	ck(g.household.restore(saved),"restore actual household");w.update(g.household,g.player,true)
	ck(w.fridge.rotation.y< -1.4 and w.physical_drawers.drawer_5==1. and g.household.meal_count==1,"restored pose and meal count")
	print("STAGE23_HOUSEHOLD_INTEGRATION ",count-failed,"/",count)
	await g.shutdown(0 if failed==0 else 1)
