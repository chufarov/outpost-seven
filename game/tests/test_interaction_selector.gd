extends SceneTree
# Real Main scene, existing physical cabin colliders and interaction areas.
const Selector=preload("res://interactions/interaction_selector.gd")
var checks:=0
var failures:=0
var s:=Selector.new()
var g:Node
func _init()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if ok:print("PASS ",label)
	else:failures+=1;push_error("FAIL "+label)
func look_from(pos:Vector3,target:Vector3)->void:
	g.player.position=pos;g.player.eye.position=Vector3.ZERO
	g.player.aim_at(target)
	await physics_frame
	g.player.aim_at(target)
	await physics_frame
func run()->void:
	g=load("res://scenes/Main.tscn").instantiate();root.add_child(g)
	await process_frame
	g.player.active=false
	var targets:Dictionary=g.cabin.targets
	# Keep exact physical scene. Isolate cabin target pairs rather than set
	# quest states: hidden targets are excluded even when their meshes exist.
	for id in targets:g.cabin.set_target_enabled(id,false)
	for id in ["alarm","blanket","sit","house_switch"]:g.cabin.set_target_enabled(id,true)
	var alarm:Vector3=targets.alarm.global_position
	await look_from(alarm+Vector3(.0,.48,.9),alarm)
	check(s.select(g.player.camera,targets,{},true)=="alarm","exact ray priority at existing alarm")
	check(s.activation_target(g.player.camera,targets)=="alarm","exact alarm in reach")
	var origin:Vector3=g.player.camera.global_position
	var vec:=alarm-origin
	var near_aim:=origin+vec.rotated(Vector3.UP,deg_to_rad(20.))
	g.player.aim_at(near_aim)
	check(s.select(g.player.camera,targets,{},true)=="alarm","20 degree near miss acquires alarm in Free profile")
	check(s.ray_queries<=21,"bounded visibility query count")
	check(s.activation_target(g.player.camera,targets)=="alarm","wide near miss still reachable")
	s.set_profile("precise")
	check(s.detect_for("alarm")<2.5 and s.cone_degrees==12.,"Realistic profile narrower")
	s.set_profile("standard")
	check(s.cone_degrees==18.,"Comfort profile intermediate")
	s.set_profile("wide")
	check(s.cone_degrees==30. and s.detection_distance==4.,"Free profile maximum")
	# Move beyond physical reach with clear direct view, but still detected.
	var switch:Vector3=targets.house_switch.global_position
	for id in targets:g.cabin.set_target_enabled(id,false)
	g.cabin.set_target_enabled("house_switch",true)
	await look_from(switch+Vector3(0.,.05,2.38),switch)
	check(s.select(g.player.camera,targets,{},true)=="house_switch","detection beyond arm reach")
	check(s.activation_target(g.player.camera,targets)=="","activation denied beyond physical reach")
	# Actual rear cabin wall at z=-2.36 physically occludes the switch.
	await look_from(switch+Vector3(0.,.0,-.8),switch)
	check(s.select(g.player.camera,targets,{},true)=="","physical rear wall occludes target")
	check(s.activation_target(g.player.camera,targets)=="","activation cannot bypass rear wall")
	g.cabin.set_target_enabled("house_switch",false)
	await look_from(switch+Vector3(0.,.0,.6),switch)
	check(s.select(g.player.camera,targets,{},true)=="","disabled area cannot be selected")
	# Existing real cabin doors and furniture. Two adjacent bedside targets
	# selected without switching through physically occluded walls.
	for id in ["blanket","sit"]:g.cabin.set_target_enabled(id,true)
	var mid:Vector3=(targets.blanket.global_position+targets.sit.global_position)*.5
	await look_from(mid+Vector3(0.,.75,1.),mid)
	var a:=s.select(g.player.camera,targets,{},true)
	check(a in ["blanket","sit"],"adjacent bedside candidate acquired")
	var count:=s.candidates.size()
	check(count>=2,"adjacent bedside candidates both visible")
	var b:=s.cycle(g.player.camera,targets,1)
	check(a!=b and b in ["blanket","sit"],"cycle selects other actual bedside area")
	check(s.activation_target(g.player.camera,targets)==b,"manual cycle respected during fresh activation")
	var u:=s.total_ray_queries
	for i in 12:s.select(g.player.camera,targets)
	check(s.total_ray_queries==u,"stationary selection uses cache")
	# Slight look movement does not clear a selected visible target.
	g.player.aim_at(mid+Vector3(.03,0.,0.))
	check(s.select(g.player.camera,targets,{},true)==b,"small aim change keeps manual candidate")
	print("OUTPOST_SELECTOR_REAL_SCENE ",checks-failures,"/",checks)
	g.shutdown(1 if failures>0 else 0)
