extends SceneTree
# Fixed player camera, no additional lights or diagnostic materials.
# Can be run externally with either the .24 PCK or the new compiled PCK.
var dest:=""
func _initialize()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):dest=a.trim_prefix("--capture-dir=")
	RenderingServer.render_loop_enabled=false
	call_deferred("run")
func shot(label:String)->bool:
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();RenderingServer.render_loop_enabled=false
	return not im.is_empty() and im.save_png(dest.path_join(label+".png"))==OK
func ticks(n:int)->void:
	for i in n:await physics_frame
func aim(g:Node,p:Vector3,target:Vector3)->void:
	g.player.position=p;g.player.velocity=Vector3.ZERO;g.player.aim_at(target);await ticks(3)
	g.player.aim_at(target);await ticks(2);g.player.aim_at(target);g.selector.clear()
func run()->void:
	if dest.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(dest)
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await ticks(2)
	g.alarm_sound.stop();await g.qa_direct("stand","");g.player.eye.position=Vector3(0,1.54,0)
	g.overlay.hide();g.cabin.set_interior_light(true);g.headlamp.set_mounted(true);g.headlamp.set_mode(2)
	var leaf:Node3D=g.cabin.objects.entry
	var t:=leaf.to_global(Vector3(.0805,1.010,.811))
	# Fixed comparison while kneeling just in front of the outside face.
	g.player.position=Vector3(4.79,0,1.13);g.player.restore_stance(1.16,true)
	await aim(g,g.player.position,t)
	print("PORCH_VIEW ",g.player.camera.global_position," target=",g.activation_target())
	var ok:=await shot("porch_handle")
	var e:=InputEventAction.new();e.action="primary";e.pressed=true;g._input(e);await ticks(24)
	print("PORCH_CAPTURE_DRAG ",g.drag_id)
	ok=await shot("porch_mouse_grab") and ok
	RenderingServer.render_loop_enabled=true
	print("STAGE25_PORCH_RENDER ",ok)
	await g.shutdown(0 if ok else 1)
