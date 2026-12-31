extends SceneTree
# Diagnostic camera placement and arrived-at-lake fixture; rescue progression
# uses live player input and the actual Main.tscn world, not a Blender render.
const QA=preload("res://tests/rescue_route_qa.gd")
const OUT="res://../docs/captures07/rescue/"
func _init()->void:
	# Step live scene/physics quickly between genuine GPU viewport readbacks.
	RenderingServer.render_loop_enabled=false
	call_deferred("run")
func shot(g:Node,file:String)->void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im:=g.get_viewport().get_texture().get_image()
	var err:=im.save_png(ProjectSettings.globalize_path(OUT+file))
	print("RESCUE_CAPTURE ",file," ",im.get_width(),"x",im.get_height()," status ",err)
	RenderingServer.render_loop_enabled=false
func run()->void:
	var g:Node=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.save_path="user://rescue_capture_qa.json"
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
	print("RESCUE_CAPTURE_WORLD_READY")
	await QA.approach(g,r.opening+Vector3(0,0,-6.2),r.target_position()+Vector3(0,.15,0))
	g.headlamp.set_mounted(true);g.headlamp.set_mode(2)
	if "--capture-rescue-remainder" not in OS.get_cmdline_user_args():await shot(g,"01_victim_in_game.png")
	else:print("RESCUE_CAPTURE_FIRST_PREVIOUSLY_VERIFIED")
	await QA.action(g,"interact","rescue_locate");await QA.action(g,"radio","rescue_report")
	await QA.bag(g,"rescue_fetch_line");await QA.approach(g,r.bank+Vector3(0,0,-.8),r.opening)
	await QA.action(g,"interact","rescue_prepare")
	await QA.approach(g,r.bank+Vector3(0,0,-.8),r.target_position())
	await QA.action(g,"primary","rescue_throw")
	for i in range(90):await physics_frame
	for i in range(3):await QA.action(g,"primary","rescue_pull")
	g.player.aim_at(r.target_position()+Vector3.UP*.1)
	await shot(g,"02_live_rope_pull.png")
	for i in range(5):await QA.action(g,"primary","rescue_pull")
	await QA.bag(g,"rescue_fetch_wrap");await QA.approach(g,r.shore+Vector3(0,0,-1.15),r.target_position());await QA.action(g,"interact","rescue_wrap")
	await QA.bag(g,"rescue_fetch_beacon");await QA.approach(g,r.bank+Vector3(0,0,-.9),r.bank+Vector3.UP*.65);await QA.action(g,"interact","rescue_beacon")
	for i in range(270):await physics_frame
	var center:Vector3=r.shore.lerp(r.team_wait,.45)+Vector3.UP*.65
	await QA.approach(g,r.bank+Vector3(2.4,0,-4),center)
	await shot(g,"03_survivor_handoff.png")
	print("RESCUE_CAPTURE_COMPLETE ",g.qa_checks-g.qa_fails,"/",g.qa_checks," stage=",r.stage)
	RenderingServer.render_loop_enabled=true
	await g.shutdown(0 if g.qa_fails==0 else 1)
