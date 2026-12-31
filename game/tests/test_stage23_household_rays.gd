extends SceneTree
var count:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,what:String)->void:
	count+=1
	if not ok:failed+=1;push_error("FAIL "+what)
func aim(g,id:String,pos:Vector3)->void:
	g.player.position=pos;g.player.eye.position=Vector3(0,1.55,0);g.player.aim_at(g.cabin.targets[id].global_position)
	await physics_frame;await physics_frame
	g.player.aim_at(g.cabin.targets[id].global_position)
	ck(g.ray_target()==id,"actual camera selector "+id+" got "+g.ray_target())
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.state.bed=4;g.player.active=true;g.refresh()
	await aim(g,"fridge",Vector3(-.25,0,-.55))
	await aim(g,"thermostat",Vector3(-3.17,0,.64))
	await aim(g,"weather_station",Vector3(-3.25,0,.30))
	for i in range(6):
		var id:="drawer_"+str(i)
		await aim(g,id,Vector3(g.cabin.targets[id].global_position.x,0,-.78))
	g.household.fridge_open=true;g.household.fridge_fraction=1.
	g.cabin.household_world.update(g.household,g.player,true)
	await aim(g,"breakfast",Vector3(-.34,0,-.77))
	g.household.commit("house_serve");g.cabin.household_world.update(g.household,g.player,true)
	await aim(g,"breakfast",Vector3(.5,0,-.77))
	print("STAGE23_HOUSEHOLD_RAYS ",count-failed,"/",count)
	await g.shutdown(0 if failed==0 else 1)
