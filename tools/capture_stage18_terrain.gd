extends SceneTree
# Static inspection cameras inside real gameplay scene; no assets or lighting altered.
func _initialize()->void:call_deferred("run")
func run()->void:
	var path:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):path=arg.trim_prefix("--capture-dir=")
	RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	var c:=Camera3D.new();g.add_child(c);c.far=1250.;c.fov=75.
	c.current=true
	g.overlay.visible=false
	g.set_process(false);g.set_physics_process(false)
	var positions:Array[float]=[5.,55.,82.,190.,600.,1150.]
	for i in range(positions.size()):
		var p:Vector3=g.cabin.surface.position_at(positions[i])
		var q:Vector3=g.cabin.surface.position_at(positions[i]+12.)
		var side:=Vector3.UP.cross((q-p).slide(Vector3.UP).normalized())
		c.global_position=p+Vector3.UP*2.7+side*2.4
		c.look_at(q+Vector3.UP*.1)
		await process_frame
		RenderingServer.force_draw(false,0.);await process_frame
		RenderingServer.force_draw(false,0.);await process_frame
		root.get_texture().get_image().save_png(path.path_join(str(i)+".png"))
		print("TERRAIN_CAPTURE ",i," ",c.global_position)
	await g.shutdown(0)
