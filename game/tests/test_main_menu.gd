extends SceneTree
## Integration check uses the same scene, title script and menu buttons shipped.
const Menu=preload("res://ui/main_menu.gd")
const Saves=preload("res://data/save_service.gd")
var checks:=0
var failures:=0
func test(ok:bool,label:String)->void:
	checks+=1
	if ok:print("PASS ",label)
	else:failures+=1;push_error("FAIL "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
	var g:Node=load("res://scenes/Main.tscn").instantiate()
	if g.get_script()==null:push_error("Main scene script unavailable");g.free();quit(1);return
	root.add_child(g)
	await process_frame
	g.save_path="user://outpost7_menu_qa_only.json"
	for path in [g.save_path,g.save_path+".bak",g.save_path+".tmp"]:
		if FileAccess.file_exists(path):DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var start_state:String=JSON.stringify(g.state.snapshot());var start_pos:Vector3=g.player.position
	var m:=Menu.new();g.add_child(m);m.setup(g)
	test(m.active and g.paused,"live title pauses gameplay")
	test(m.camera.current and m.camera != g.player.camera,"real outside title camera")
	test(g.cabin.weather.phase==6,"evening weather only for title")
	test(JSON.stringify(g.state.snapshot())==start_state,"no story state advanced")
	test(m.listing.get_child_count()==7,"seven menu entries")
	test(m.continue_button.disabled,"continue disabled if save missing")
	(m.listing.get_child(2) as Button).pressed.emit();test(m.mode=="page" and "не найдено" in m.page_body.text,"missing-save load page")
	m.show_home();(m.listing.get_child(5) as Button).pressed.emit();test(m.mode=="page" and "Godot" in m.page_body.text,"credits page opens")
	m.show_home();(m.listing.get_child(6) as Button).pressed.emit();test(m.mode=="page" and m.page_actions.get_child_count()==2,"exit asks confirmation")
	var esc:=InputEventKey.new();esc.physical_keycode=KEY_ESCAPE;esc.pressed=true;m._input(esc);test(m.mode=="home","Escape returns to main list")
	(m.listing.get_child(3) as Button).pressed.emit();test(m.mode=="graphics" and g.graphics_menu.visible,"real graphics menu reused")
	g.graphics_menu.close();await process_frame;await process_frame
	test(m.mode=="home" and not g.overlay.visible,"graphics return to title")
	(m.listing.get_child(4) as Button).pressed.emit();test(m.mode=="controls" and g.settings_panel.visible,"real controls panel reused")
	g.close_control_settings();await process_frame;await process_frame
	test(m.mode=="home" and not g.overlay.visible,"controls return to title")
	var pos:Vector3=g.player.position
	Saves.save({"state":g.state.snapshot(),"player":[pos.x,pos.y,pos.z]},g.save_path)
	m.show_home();test(not m.continue_button.disabled,"valid save enables Continue")
	(m.listing.get_child(2) as Button).pressed.emit();test("СЛОТ 01" in m.page_body.text,"load slot is visible")
	m.show_home();(m.listing.get_child(1) as Button).pressed.emit();test(m.mode=="page" and "заново" in m.page_body.text and m.page_actions.get_child_count()==2,"new-game overwrite warning")
	m.show_home();m.continue_button.pressed.emit();await process_frame;await process_frame
	test(not g.paused and g.player.camera.current,"Continue returns to active first-person camera")
	test(g.cabin.weather.phase==0,"morning weather restored after Continue")
	test(JSON.stringify(g.state.snapshot())==start_state and g.player.position.distance_to(start_pos)<.2,"save restored without story advancement")
	for path in [g.save_path,g.save_path+".bak",g.save_path+".tmp"]:
		if FileAccess.file_exists(path):DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("OUTPOST_MENU_QA ",checks-failures,"/",checks)
	await g.shutdown(1 if failures else 0)
