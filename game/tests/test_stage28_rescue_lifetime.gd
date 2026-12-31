extends SceneTree
# Test actual nodes and saves, not visibility counters alone. The evacuation
# itself is covered by the existing stage25 team/route/full-day QA.
const TEAM=preload("res://missions/day_01/rescue_team_scene.gd")
var passed:=0
var count:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	count+=1
	if ok:passed+=1;print("PASS ",label)
	else:push_error("STAGE28_LIFETIME_FAIL "+label)
func run()->void:
	var g:Node=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g);await physics_frame
	g.state.bed=4;g.player.active=false;g.alarm_sound.stop();g.overlay.hide()
	g.set_process(false);g.set_physics_process(false);g.player.set_process(false);g.player.set_physics_process(false);g.cabin.sled.freeze=true
	var r:OutpostLakeRescue=g.rescue
	var water_id:=r.water_mesh.get_instance_id()
	var guard_id:=r.scene.get_node("ThinIceGameplayBoundary").get_instance_id()
	ck(not r.scene_loaded and r.team_scene==null,"new home contains no patient or team")
	g.departure.gear.arrived=true;g.player.position=r.bank+Vector3(2.5,0,-4.)
	r.ensure_scene();r.stage=r.HANDOFF;r.pulls=r.PULL_STEPS;r.attempts=1;r.team_time=r.TEAM_DELAY;r.transfer_time=0.;r.refresh()
	r.tick(0.)
	var ongoing:=r.snapshot()
	var vehicle_id:=r.team_scene.vehicle.get_instance_id()
	var patient_id:=r.victim.get_instance_id()
	var responder_id:=r.responders[0].get_instance_id()
	var detail_id:=r.detail_root.get_instance_id()
	ck(r.scene_loaded and r.responders.size()==2 and r.victim.visible,"handoff has real crew and patient")
	ck(r.team_scene.vehicle.visible and r.team_scene.shell.collision_layer!=0,"convoy visible and collidable")
	ck(r.plan_mesh.is_visible_in_tree() and g.cabin.targets.has("rescue_victim"),"marker and real interaction targets present")
	r.stage=r.COMPLETE;r.transfer_time=TEAM.GONE-.1
	g.player.position=r.team_scene.exit_point+Vector3(10,0,1.5)
	r.tick(.2)
	ck(r.transfer_time<TEAM.GONE and r.scene_loaded and is_instance_id_valid(vehicle_id),"following convoy preserves actor and pending timeline")
	ck(r.victim.visible and r.team_scene.vehicle.visible,"patient and convoy stay visible at terminal")
	g.player.position=r.bank+Vector3(2.4,0,-4.);r.transfer_time=TEAM.GONE;r.refresh();r.tick(0.)
	ck(r.scene_loaded and not r.victim.visible and not r.team_scene.vehicle.visible,"near completed bank preserves old scene but hides departed crew")
	ck(r.team_scene.shell.collision_layer==0,"departed convoy not collidable")
	var complete:=r.snapshot()
	g.departure.gear.returned=true;g.player.position=Vector3(1.7,0,1.2);r.tick(0.)
	for i in 3:await process_frame
	ck(not r.scene_loaded and r.detail_root==null and r.team_scene==null and r.responders.is_empty(),"far completed scene releases all detail references")
	ck(not is_instance_id_valid(vehicle_id) and not is_instance_id_valid(patient_id) and not is_instance_id_valid(responder_id) and not is_instance_id_valid(detail_id),"old convoy and actual actors freed")
	ck(r.water_mesh.get_instance_id()==water_id and r.scene.get_node("ThinIceGameplayBoundary").get_instance_id()==guard_id,"permanent water and gameplay boundary identical")
	ck(r.snapshot()==complete and r.can_return(),"completed quest clocks and events unchanged")
	for id in ["rescue_bank","rescue_victim","rescue_team","rescue_beacon"]:ck(not g.cabin.targets.has(id),"retired target removed "+id)
	g.player.position=r.bank+Vector3(2.4,0,-4.);r.tick(0.);await process_frame
	ck(r.scene_loaded and r.scene.visible and r.plan_mesh.is_visible_in_tree(),"completed lake revisitable, marker restored")
	ck(r.team_scene==null and r.responders.is_empty() and not r.victim.visible and not r.wrapped.visible and not r.beacon.visible,"finished operation does not replay or respawn crew")
	ck(r.snapshot()==complete,"revisit leaves quest/save state unchanged")
	for id in ["rescue_bank","rescue_victim","rescue_team","rescue_beacon"]:ck(g.cabin.targets.has(id) and g.cabin.targets[id].collision_layer==0,"completed target is valid but inactive "+id)
	# Load the earlier real handoff checkpoint after retiring the original
	# actors and returning, proving the new release did not make old saves
	# logically irreversible.
	g.departure.gear.returned=false
	ck(r.restore(ongoing),"earlier handoff snapshot still accepted")
	r.tick(0.)
	ck(r.stage==r.HANDOFF and r.team_scene!=null and r.victim.visible and r.responders.size()==2,"old checkpoint rebuilds actors and observable rescue")
	ck(r.team_scene.vehicle.visible and r.team_scene.vehicle.get_instance_id()!=vehicle_id,"new crew instance, no dangling old actor")
	ck(r.snapshot()==ongoing,"same saved handoff clocks and events")
	var second_id:=r.detail_root.get_instance_id()
	ck(r.restore(complete),"completed checkpoint restored")
	g.departure.gear.returned=true;g.player.position=Vector3(1.7,0,1.2);r.tick(0.)
	for i in 3:await process_frame
	ck(not r.scene_loaded and not is_instance_id_valid(second_id),"repeated visit/restore/return cannot accumulate detail roots")
	ck(r.snapshot()==complete,"completed state still persists")
	print("STAGE28_RESCUE_LIFETIME ",passed,"/",count)
	await g.shutdown(0 if passed==count else 1)
