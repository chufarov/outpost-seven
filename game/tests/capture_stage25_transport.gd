extends SceneTree
## Actual Main, own diagnostic cameras at the lake, no changed environmental lighting.
const Convoy:=preload("res://world/rescue_transport25.gd")
var dest:=""
func _initialize()->void:call_deferred("run")
func snap(file:String)->void:
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("TRANSPORT_VIEW ",file," ",im.get_size()," ",im.save_png(dest.path_join(file+".png")))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):dest=a.trim_prefix("--capture-dir=")
	if dest.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	var g:Node=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await process_frame
	g.state.bed=4;g.state.support_requested=true;g.departure.gear.arrived=true;g.player.active=true;g.alarm_sound.stop();g.overlay.hide()
	var t:=Convoy.new();g.cabin.add_child(t)
	var p:Vector3=g.rescue.team_wait;t.position=p;t.rotation.y=.27;t.set_lights(true);t.set_travel(0.,0.)
	var cam:=Camera3D.new();g.add_child(cam);cam.fov=52;cam.near=.04;cam.far=750.;cam.current=true
	cam.global_position=t.to_global(Vector3(5.1,2.25,-3.3));cam.look_at(t.to_global(Vector3(0,.52,1.19)))
	await snap("25_crew_vehicle_front")
	cam.global_position=t.to_global(Vector3(-3.1,2.5,6.6));cam.look_at(t.to_global(Vector3(0,.4,2.65)))
	await snap("25_crew_pulk_bed")
	RenderingServer.render_loop_enabled=true
	await g.shutdown(0)
