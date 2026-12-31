extends SceneTree
# Diagnostic camera position only. Real game HUD, item, and placement preview.
func _initialize()->void:call_deferred("run")
func shot(name:String)->void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://captures08")
	root.get_texture().get_image().save_png("user://captures08/"+name+".png")
	RenderingServer.render_loop_enabled=false
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await process_frame
	g.state.bed=4;g.state.house_light_on=true;g.player.active=false;g.player.qa_no_camera_effects=true;g.alarm_sound.stop()
	g.refresh()
	g.open_interaction_settings();await shot("interaction_settings")
	g.interaction_menu.hide();g.paused=false;g.player.active=false
	g.state.slots.mug="hand";g.state.held="mug";g.refresh()
	g.player.position=Vector3(2.85,0,-.55);g.player.eye.position=Vector3(0,1.73,0);g.player.aim_at(Vector3(3.0,.98,-1.80))
	await physics_frame;await physics_frame
	for i in range(12):await physics_frame
	await shot("free_place_preview")
	await g.shutdown(0)
