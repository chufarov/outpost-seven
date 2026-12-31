extends SceneTree
# Diagnostic camera placement and arrived-at-lake fixture; rescue progression
# uses live player input and the actual Main.tscn world, not a Blender render.
const QA=preload("res://tests/rescue_route_qa.gd")
var out_dir:=""
var before:=false
func _init()->void:
	# Step live scene/physics quickly between genuine GPU viewport readbacks.
	RenderingServer.render_loop_enabled=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof-dir="):out_dir=arg.trim_prefix("--proof-dir=")
		if arg=="--before":before=true
	if out_dir=="":
		push_error("Missing --proof-dir");quit(2);return
	call_deferred("run")
func shot(g:Node,file:String)->void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im:=g.get_viewport().get_texture().get_image()
	var err:=im.save_png(out_dir.path_join(file))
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
	await QA.action(g,"interact","rescue_locate");await QA.action(g,"radio","rescue_report")
	await QA.bag(g,"rescue_fetch_line");await QA.approach(g,r.bank+Vector3(0,0,-.8),r.opening)
	await QA.action(g,"interact","rescue_prepare")
	# Same player/work-area/camera pose before and after the change; the throw
	# misses on the bank side of the water, within the player's actual view.
	var gaze:Vector3=r.opening+Vector3(4.,.20,-2.)
	await QA.approach(g,r.bank+Vector3(0,0,-.8),gaze)
	await QA.action(g,"primary","rescue_throw")
	for i in range(120):await physics_frame
	var fixed_view:Vector3=r.opening+Vector3(2.4,-.40,-4.)
	g.player.aim_at(fixed_view)
	for i in range(60):await physics_frame
	g.check(r.missed==1,"one actual camera-aimed miss")
	if before:
		g.check(not r.flight_bag.visible and r.hand_name=="gear_throw","0.23 instantly returned missed kit to hand")
		await shot(g,"01_before_instant_return.png")
	else:
		g.check(r.flight_bag.visible and r.hand_name=="","missed kit remains in world")
		await shot(g,"02_after_landed.png")
		for i in range(2):
			await QA.action(g,"primary","rescue_retrieve")
			for f in range(45):await physics_frame
		g.player.aim_at(fixed_view)
		g.check(r.flight_bag.visible and r.hand_name=="","kit stays visible after two strokes")
		await shot(g,"03_after_two_strokes.png")
		await QA.action(g,"primary","rescue_retrieve")
		for f in range(45):await physics_frame
		g.check(r.stage==r.PREPARE and r.hand_name=="gear_throw","third stroke returns physical kit requiring reprepare")
		await shot(g,"04_after_recovered.png")
	print("RESCUE_PROOF ",g.qa_checks-g.qa_fails,"/",g.qa_checks," before=",before)
	RenderingServer.render_loop_enabled=true
	await g.shutdown(0 if g.qa_fails==0 else 1)
