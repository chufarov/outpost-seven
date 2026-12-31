extends SceneTree
# Diagnostic camera framing of the actual victim in Main, not a Blender render.
# Pass -- --capture-lee-proof-dir=/absolute/folder. First frame uses normal player camera; close view uses
# the identical active game world, actor, weather and lights, with camera moved for inspection.
const QA = preload("res://tests/rescue_route_qa.gd")
var out_dir := ""
func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-lee-proof-dir="):out_dir=arg.trim_prefix("--capture-lee-proof-dir=")
	RenderingServer.render_loop_enabled=false
	call_deferred("run")
func shot(name: String) -> void:
	RenderingServer.render_loop_enabled=true
	for i in 3: await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("LEE25_VIEW ",name," ",im.get_size()," err=",im.save_png(out_dir+"/"+name+".png"))
	RenderingServer.render_loop_enabled=false
func run() -> void:
	if out_dir=="":quit(1);return
	var g:Node=load("res://scenes/Main.tscn").instantiate()
	root.add_child(g);await process_frame
	g.save_path="user://lee25-visual-only.json"
	g.state.bed=4;g.state.support_requested=true;g.state.call_ack=true;g.state.call_emitted=true;g.state.map_marked=true;g.state.call_pending=false
	for id in OutpostEquipment.WEAR:
		g.departure.gear.slots[id]="worn";g.departure.gear.secured[id]=true
	for id in OutpostEquipment.PACK:g.departure.gear.slots[id]="bag"
	g.departure.gear.slots.bag="rack_vehicle";g.departure.gear.strap_left=true;g.departure.gear.strap_right=true
	g.departure.gear.arrived=true;g.player.active=true
	g.alarm_sound.stop();g.refresh();g.rescue.ensure_scene()
	var r:OutpostLakeRescue=g.rescue
	await QA.approach(g,r.opening+Vector3(0,0,-6.2),r.target_position()+Vector3(0,.15,0))
	g.headlamp.set_mounted(true);g.headlamp.set_mode(2)
	for i in 5: await physics_frame
	await shot("lake_Lee_player_view")
	var cam:=Camera3D.new();root.add_child(cam);cam.fov=39;cam.near=.04
	var face:Vector3=r.victim.global_position+Vector3.UP*1.63
	cam.global_position=face+Vector3(.34,.11,-1.09);cam.look_at(face-Vector3.UP*.1);cam.current=true
	await shot("lake_Lee_diagnostic_close")
	print("LEE25_ACTUAL_WORLD ",r.victim.get_path()," rig=",r.victim.skeleton.get_bone_count())
	RenderingServer.render_loop_enabled=true
	await g.shutdown(0)
