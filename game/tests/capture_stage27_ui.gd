extends SceneTree
# Same route and keyboard choices on old and new builds; no synthetic image.
func _initialize()->void:call_deferred("run")
func shot(out:String,name:String)->void:
	await process_frame;await process_frame;RenderingServer.force_draw(false,0.);await process_frame
	var image:=root.get_texture().get_image();print("UI27_CAPTURE ",name," ",image.get_size()," ",image.save_png(out.path_join(name+".png")))
func run()->void:
	var out:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless" or out.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(out);RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	var menu=load("res://ui/main_menu.gd").new();g.add_child(menu);menu.setup(g);menu.set_process(false)
	await shot(out,"title")
	menu.listing.get_child(5).pressed.emit();await shot(out,"credits")
	menu.show_home();menu.listing.get_child(1).pressed.emit()
	if menu.active:menu.page_actions.get_child(0).pressed.emit()
	await process_frame;await shot(out,"wake")
	g.set_pause(true);await shot(out,"pause")
	await g.shutdown(0)
