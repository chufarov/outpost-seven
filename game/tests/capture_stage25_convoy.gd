extends SceneTree
# Regression proof from the actual source or exported Main scene. Only prior
# departure and camera positions are fixtures; all rescue actions are player inputs.
const QA=preload("res://tests/rescue_route_qa.gd")
var out_dir:=""
func _init()->void:
	RenderingServer.render_loop_enabled=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--convoy-proof-dir="):out_dir=arg.trim_prefix("--convoy-proof-dir=")
	call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func shot(g:Node,file:String)->void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im:=g.get_viewport().get_texture().get_image()
	var err:=im.save_png(out_dir.path_join(file))
	print("CONVOY_CAPTURE ",file," ",im.get_size()," err=",err)
	RenderingServer.render_loop_enabled=false
func run()->void:
	if out_dir.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(out_dir)
	var g:Node=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g);await process_frame
	g.save_path="user://convoy_capture_qa.json"
	g.state.bed=4;g.state.support_requested=true;g.state.call_ack=true;g.state.call_emitted=true;g.state.map_marked=true;g.state.call_pending=false
	for id in OutpostEquipment.WEAR:
		g.departure.gear.slots[id]="worn";g.departure.gear.secured[id]=true
	for id in OutpostEquipment.PACK:g.departure.gear.slots[id]="bag"
	g.departure.gear.slots.bag="rack_vehicle";g.departure.gear.strap_left=true;g.departure.gear.strap_right=true
	g.departure.gear.arrived=true
	var p:Vector3=g.cabin.surface.position_at(g.cabin.surface.length-53.)
	g.cabin.sled.position=p+Vector3.UP*.62;g.cabin.sled.rotation=Vector3.ZERO;g.cabin.sled.freeze=true
	g.player.active=true;g.player.position=p+Vector3(1,.1,0);g.player.eye.position=Vector3(0,1.73,0)
	g.alarm_sound.stop();g.refresh();g.rescue.ensure_scene()
	var r:OutpostLakeRescue=g.rescue
	await QA.approach(g,r.bank+Vector3(0,0,-.8),r.target_position()+Vector3(0,.15,0))
	g.headlamp.set_mounted(true);g.headlamp.set_mode(2)
	await QA.action(g,"interact","rescue_locate");await QA.action(g,"radio","rescue_report")
	await QA.bag(g,"rescue_fetch_line");await QA.approach(g,r.bank+Vector3(0,0,-.8),r.opening)
	await QA.action(g,"interact","rescue_prepare")
	await QA.approach(g,r.bank+Vector3(0,0,-.8),r.target_position())
	await QA.action(g,"primary","rescue_throw");await ticks(90)
	for i in range(8):await QA.action(g,"primary","rescue_pull")
	await QA.bag(g,"rescue_fetch_wrap");await QA.approach(g,r.shore+Vector3(0,0,-1.15),r.target_position());await QA.action(g,"interact","rescue_wrap")
	await QA.bag(g,"rescue_fetch_beacon");await QA.approach(g,r.bank+Vector3(0,0,-.9),r.bank+Vector3.UP*.65);await QA.action(g,"interact","rescue_beacon")
	var center:Vector3=r.shore.lerp(r.team_wait,.60)+Vector3.UP*.8
	var viewpoint:Vector3=r.bank+Vector3(2.4,0,-4.)
	await QA.approach(g,viewpoint,center)
	await shot(g,"01_beacon_wait.png")
	var wait_frames:=int(ceil(r.TEAM_DELAY*60.))
	var extended:=r.get_property_list().any(func(v:Dictionary)->bool:return v.name=="team_scene")
	if extended:
		await ticks(720)
		var transport:Node3D=r.get("team_scene").vehicle
		var pos:=transport.global_position
		await QA.approach(g,pos+Vector3(5,0,6),pos+Vector3.UP*.9)
		await shot(g,"07_approaching_vehicle.png")
		await QA.approach(g,viewpoint,center)
		await ticks(maxi(0,int(ceil((r.TEAM_DELAY-r.team_time)*60.))-120))
	else:await ticks(maxi(0,wait_frames-120))
	await shot(g,"02_arrival_in_progress.png")
	await ticks(180)
	g.check(r.stage==r.HANDOFF and r.team_time>=r.TEAM_DELAY and r.responders.size()==2,"actual team ready")
	await QA.approach(g,viewpoint,center);await shot(g,"03_group_arrived.png")
	await QA.approach(g,r.team_wait+Vector3(0,0,-1.1),r.team_wait+Vector3.UP*.9)
	await QA.action(g,"interact","rescue_handoff")
	await QA.approach(g,viewpoint,center);await shot(g,"04_handoff_begins.png")
	await ticks(300);await shot(g,"05_after_handoff_5sec.png")
	await ticks(420);await shot(g,"06_after_handoff_12sec.png")
	if extended:
		await ticks(60)
		var transport:Node3D=r.get("team_scene").vehicle
		var pos:=transport.global_position
		await QA.approach(g,pos+Vector3(4,0,5),pos+Vector3.UP*.7)
		await shot(g,"08_patient_in_pulk.png")
		await QA.approach(g,viewpoint,center)
		await ticks(1020)
		pos=transport.global_position
		await QA.approach(g,pos+Vector3(6,0,8),pos+Vector3.UP*.6)
		await shot(g,"09_evacuating_convoy.png")
	print("CONVOY_PROOF ",g.qa_checks-g.qa_fails,"/",g.qa_checks," stage=",r.stage)
	RenderingServer.render_loop_enabled=true
	await g.shutdown(0 if g.qa_fails==0 else 1)
