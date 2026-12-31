extends SceneTree
# Shipped menu, real scene: no mock class or synthetic title background.
const Menu=preload("res://ui/main_menu.gd")
const Saves=preload("res://data/save_service.gd")
var passed:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if ok:passed+=1;print("PASS ",label)
	else:push_error("FAIL "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await process_frame
	g.save_path="user://title27_scratch.json"
	for suf in ["",".bak",".tmp"]:
		if FileAccess.file_exists(g.save_path+suf):DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path+suf))
	var state_before:String=JSON.stringify(g.state.snapshot())
	var light_before:bool=g.cabin.key_lights[0].visible
	var m=Menu.new();g.add_child(m);m.setup(g);await process_frame
	check(m.listing.get_child(1).has_focus() and m.continue_button.disabled,"new game selected without save")
	check(m.status_label.text=="Сохранений пока нет","no invented checkpoint")
	check(g.cabin.key_lights[0].visible and state_before==JSON.stringify(g.state.snapshot()),"real title interior lighting without story mutation")
	check(m.clock_label.text==g.cabin.weather.clock_text(),"title time read from weather")
	var c:Camera3D=m.camera
	var v:Rect2=root.get_visible_rect()
	for sample in [g.cabin.sled.global_position,g.cabin.sled.to_global(Vector3(0,0,-1.7)),g.cabin.sled.to_global(Vector3(0,.40,1.7)),Vector3(-3.7,1.,2.8),Vector3(3.8,1.,2.8)]:
		var screen:Vector2=c.unproject_position(sample)
		check(not c.is_position_behind(sample) and v.has_point(screen) and screen.x>v.size.x*.35,"cabin and vehicle landmarks clear of menu "+str(sample))
	m.listing.get_child(6).pressed.emit()
	check(m.page_actions.get_child(1).has_focus(),"Enter on exit confirmation defaults to Cancel")
	m.page_actions.get_child(1).pressed.emit()
	check(m.mode=="home" and m.listing.get_child(6).has_focus(),"Cancel restores invoking menu entry")
	var d:Dictionary={"state":g.state.snapshot(),"player":[g.player.position.x,g.player.position.y,g.player.position.z]}
	d.evening={"complete":true}
	check(Saves.save(d,g.save_path),"test save persisted")
	m.show_home()
	check(m.status_label.text.ends_with("Свободное исследование") and not m.continue_button.disabled,"home reads actual completed checkpoint")
	m.listing.get_child(1).pressed.emit()
	check(m.page_actions.get_child(1).has_focus(),"overwrite prompt defaults to Cancel")
	m.page_actions.get_child(1).pressed.emit()
	check(m.listing.get_child(1).has_focus(),"Cancel restores New game focus")
	m.listing.get_child(2).pressed.emit()
	check(m.page_body.text.contains("Свободное исследование") and m.page_body.text.contains("СЛОТ 01"),"load slot agrees with home")
	m.show_home();m.listing.get_child(5).pressed.emit();check(not m.status_label.visible and not m.chapter_label.visible,"secondary pages hide redundant chapter and save footer")
	check(Menu.checkpoint_name({"departure":{"gear":{"arrived":true}},"rescue":{"events":["beacon_set"]}})=="Ожидание бригады","rescue progress comes from saved events")
	check(Menu.checkpoint_name({"departure":{"gear":{"returned":true}},"rescue":{"events":["victim_handed_off"]}})=="Возвращение домой","return takes precedence over old rescue event")
	check(Menu.checkpoint_name({"state":false,"departure":[],"evening":3,"rescue":null})=="Пробуждение","malformed optional presentation data handled")
	m.leave_title(false);await process_frame
	check(state_before==JSON.stringify(g.state.snapshot()) and g.cabin.key_lights[0].visible==light_before and g.player.camera.current,"title lighting and camera restored on new game")
	for suf in ["",".bak",".tmp"]:
		if FileAccess.file_exists(g.save_path+suf):DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path+suf))
	print("STAGE27_TITLE ",passed,"/",checks)
	await g.shutdown(0 if passed==checks else 1)
