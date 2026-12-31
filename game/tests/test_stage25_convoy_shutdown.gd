extends SceneTree
# Isolated arrived-at-lake fixture; beacon, handoff and early repack enter by
# the same visible player input as the game. Timelines run on real physics ticks.
const QA=preload("res://tests/rescue_route_qa.gd")
const TEAM=preload("res://missions/day_01/rescue_team_scene.gd")
var passed:=0
var count:=0
func check(ok:bool,label:String)->void:
	count+=1
	if ok:passed+=1;print("PASS ",label)
	else:push_error(label)
func _init()->void:call_deferred("run")
func disk(d:Dictionary)->Dictionary:return JSON.parse_string(JSON.stringify(d))
func run()->void:
	var g:Node=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await process_frame
	g.save_path="user://convoy_shutdown_qa.json"
	g.state.bed=4;g.state.support_requested=true;g.state.call_ack=true;g.state.call_emitted=true;g.state.map_marked=true;g.state.call_pending=false
	for id in OutpostEquipment.WEAR:
		g.departure.gear.slots[id]="worn";g.departure.gear.secured[id]=true
	for id in OutpostEquipment.PACK:g.departure.gear.slots[id]="bag"
	g.departure.gear.slots.bag="rack_vehicle";g.departure.gear.strap_left=true;g.departure.gear.strap_right=true
	g.departure.gear.arrived=true
	var p:Vector3=g.cabin.surface.position_at(g.cabin.surface.length-53.)
	g.cabin.sled.position=p+Vector3.UP*.62;g.cabin.sled.rotation=Vector3.ZERO;g.cabin.sled.freeze=true
	g.player.active=true;g.player.position=p+Vector3(1,.1,0)
	g.alarm_sound.stop();g.refresh();g.rescue.ensure_scene()
	var r:OutpostLakeRescue=g.rescue
	var d:=r.snapshot();d.stage=r.SET_BEACON;d.pulls=r.PULL_STEPS;d.attempts=1;d.events=["victim_wrapped","beacon_retrieved"]
	check(r.restore(d),"load real stage immediately before beacon; no crew allocated")
	check(r.team_scene==null,"no crew or vehicle before their cue")
	await QA.approach(g,r.bank+Vector3(0,0,-.9),r.bank+Vector3.UP*.65)
	check(await QA.action(g,"interact","rescue_beacon",false),"activate real beacon by player input")
	var engine:AudioStreamPlayer3D=r.team_scene.vehicle.engine_audio
	await physics_frame
	check(engine.playing and engine.stream!=null,"live convoy sound active before close")
	g.shutdown(0)
	await process_frame
	check(not engine.playing and engine.stream==null,"main shutdown releases convoy stream")
	print("STAGE25_CONVOY_SHUTDOWN ",passed,"/",count)
	if passed!=count or g.qa_fails!=0:quit(1)
