extends SceneTree
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in range(n):await physics_frame
func run()->void:
	RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.save_path="user://compare_drag_qa.json";await g.qa_direct("stand","")
	await g.qa_at("house_switch","interact","toggle_house_light")
	g.player.position=Vector3(.88,0,-1.02);g.player.eye.position=Vector3(0,1.60,0);g.player.aim_at(g.cabin.targets.cabinet.global_position)
	await ticks(3);g.player.aim_at(g.cabin.targets.cabinet.global_position);g.selector.clear()
	var e:=InputEventAction.new();e.action="primary";e.pressed=true;g._input(e);await ticks(24)
	for i in range(3):
		var m:=InputEventMouseMotion.new();m.screen_relative=Vector2(10.,0);g._input(m);await ticks(2)
	print("COMPARE_DRAG fraction=",g.door_amount("cabinet"))
	var dest:String=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--photo="):dest=a.trim_prefix("--photo=")
	await process_frame;RenderingServer.force_draw(false,0.);await process_frame
	root.get_texture().get_image().save_png(dest)
	await g.shutdown(0)
