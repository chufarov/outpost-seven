extends SceneTree
## Uses the actual Main scene and title menu; never reads an illustration.
const Menu=preload("res://ui/main_menu.gd")
func _initialize()->void:call_deferred("capture")
func capture()->void:
	var g:Node=load("res://scenes/Main.tscn").instantiate()
	if g.get_script()==null:push_error("Main scene script unavailable");g.free();quit(1);return
	root.add_child(g)
	await process_frame
	var m:=Menu.new();g.add_child(m);m.setup(g)
	await m.capture_title()
