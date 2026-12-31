extends SceneTree
const QA=preload("res://tests/rescue_route_qa.gd")
var g:Node
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	# Manual F5 intentionally cancels, automatic checkpoints never do. All
	# transactions below are handled by the real Day controller and disk save.
	g.state.bed=4;g.refresh();g.save_path="user://autosave_household_test.json"
	g.check(g.perform("interact","cabinet"),"start cancellable ordinary cabinet transaction")
	g.request_autosave();g.check(g.autosave_pending and g.tx.active_id!=0 and not g.state.cabinet_open,"automatic checkpoint remains pending during contact")
	g.save_game();g.check(not g.autosave_pending and g.tx.active_id==0 and not g.state.cabinet_open,"explicit save still cancels uncommitted action")
	g.check(g.perform("interact","cabinet"),"start second cabinet transaction")
	g.request_autosave();g.cancel_action();await process_frame;await process_frame
	g.check(not g.autosave_pending and not g.state.cabinet_open and not OutpostSave.load_data(g.save_path).state.cabinet_open,"player cancellation flushes pending checkpoint without altering state")
	g.check(g.perform("interact","cabinet"),"start third cabinet transaction")
	g.request_autosave();await g.wait_idle();await process_frame;await process_frame
	g.check(not g.autosave_pending and g.state.cabinet_open and OutpostSave.load_data(g.save_path).state.cabinet_open,"pending checkpoint flushes actual committed state to disk")
	g.save_path="user://lake_arrival_baseline.json";g.restore_game();await ticks(2);g.save_path="user://delayed_repack_test.json"
	var r:OutpostLakeRescue=g.rescue;r.ensure_scene();r.refresh();g.player.active=true
	g.check(g.departure.gear.arrived and not g.departure.gear.returned and r.stage==r.LOCATE,"actual arrival checkpoint loaded")
	await QA.approach(g,r.bank+Vector3(0,0,-.8),r.target_position()+Vector3(0,.15,0));g.headlamp.set_mounted(true);g.headlamp.set_mode(2)
	await QA.action(g,"interact","rescue_locate");await QA.action(g,"radio","rescue_report")
	await QA.bag(g,"rescue_fetch_line")
	await QA.approach(g,r.bank+Vector3(0,0,-.8),r.opening);await QA.action(g,"interact","rescue_prepare");await QA.approach(g,r.bank+Vector3(0,0,-.8),r.target_position())
	await QA.action(g,"primary","rescue_throw");await ticks(90);g.check(r.stage==r.PULL,"line reaches victim")
	for i in range(8):await QA.action(g,"primary","rescue_pull")
	await QA.bag(g,"rescue_fetch_wrap");await QA.approach(g,r.shore+Vector3(0,0,-1.15),r.target_position());await QA.action(g,"interact","rescue_wrap")
	await QA.bag(g,"rescue_fetch_beacon");await QA.approach(g,r.bank+Vector3(0,0,-.9),r.bank+Vector3.UP*.65);await QA.action(g,"interact","rescue_beacon")
	var center:Vector3=r.shore.lerp(r.team_wait,.60)+Vector3.UP*.8;var viewpoint:Vector3=r.bank+Vector3(2.4,0,-4.)
	await ticks(720);var transport:Node3D=r.team_scene.vehicle;var pos:Vector3=transport.global_position;await QA.approach(g,pos+Vector3(5,0,6),pos+Vector3.UP*.9)
	await QA.approach(g,viewpoint,center);await ticks(maxi(0,ceili((r.TEAM_DELAY-r.team_time)*60.))+30)
	await QA.approach(g,r.team_wait+Vector3(0,0,-1.1),r.team_wait+Vector3.UP*.9);await QA.action(g,"interact","rescue_handoff");await QA.approach(g,viewpoint,center)
	await ticks(300);await ticks(420)
	print("DELAY STATE stage=",r.stage," active=",r.active()," transfer=",r.transfer_time," arrived=",g.departure.gear.arrived," returned=",g.departure.gear.returned," riding=",g.departure.riding," paused=",g.paused," held=",g.state.held," gear=",g.departure.gear.held)
	var t:Vector3=g.cabin.targets.bag.global_position
	for a in [0.,PI/2.,PI,PI*1.5]:
		await QA.approach(g,t+Vector3(cos(a)*1.25,0,sin(a)*1.25),t)
		print("BAG VIEW ray=",g.ray_target()," activation=",g.activation_target()," resolve=",g.resolve("interact",g.activation_target())," player=",g.player.global_position," sled=",g.cabin.sled.global_position)
		if g.ray_target()=="bag":break
	var before:int=g.trace.size();await QA.action(g,"interact","rescue_repack",false)
	print("DELAY REP attempted=",g.trace.slice(before)," stage=",r.stage," notice=",g.notice.text)
	g.check(r.can_return(),"delayed repack after 12 simulation seconds")
	await process_frame;await process_frame
	var disk:Dictionary=OutpostSave.load_data(g.save_path)
	g.check(not g.autosave_pending and int(disk.rescue.stage)==r.COMPLETE and disk.rescue.events.has("team_loaded_lee") and disk.rescue.events.has("equipment_collected"),"both overlapping milestone and repack committed to disk")
	g.restore_game();await process_frame
	g.check(r.can_return() and r.events.count("equipment_collected")==1 and r.events.count("team_loaded_lee")==1,"restoring final checkpoint replays neither action nor convoy milestone")
	print("STAGE29_AUTOSAVE ",g.qa_checks-g.qa_fails,"/",g.qa_checks," stage=",r.stage)
	await g.shutdown(g.qa_fails)
