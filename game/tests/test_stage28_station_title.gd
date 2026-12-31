extends SceneTree
## Entry-point regression. Isolated user-data directory required: no real saves are modified.
const Saves=preload("res://data/save_service.gd")
const State=preload("res://missions/day_01/day_state.gd")
const SLOT:="user://qa_stage28_boot_only.json"
var count:=0
var failed:=0
func check(ok:bool,msg:String)->void:
	count+=1
	if ok:print("PASS ",msg)
	else:failed+=1;push_error("FAIL "+msg)
func _initialize()->void:call_deferred("run")
func run()->void:
	for path in [SLOT,SLOT+".tmp",SLOT+".bak"]:
		if FileAccess.file_exists(path):DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var path:=ProjectSettings.get_setting("application/run/main_scene") as String
	check(path=="res://scenes/StationTitle.tscn","project main is lightweight station")
	var m:Node=load(path).instantiate();root.add_child(m);current_scene=m
	m.save_path=SLOT;m.show_home();await process_frame
	check(m.active and m.listing.get_child_count()==7,"interactive seven-entry Russian menu")
	check(not ResourceLoader.has_cached("res://scenes/Main.tscn"),"Main is not loaded")
	for asset in ["nathan_body_stage15","lee_carver_stage25","nr700_body_stage20","cabin_shell","valley_ground_stage18"]:
		check(not ResourceLoader.has_cached("res://assets/"+asset+".glb"),asset+" not resident at title")
	check(m.continue_button.disabled,"no save: continue disabled")
	m.open_load();check("не найдено" in m.page_body.text,"empty-slot page")
	m.show_home();m.open_credits();check("Godot" in m.page_body.text,"credits page")
	m.show_home();m.exit_request();check(m.page_actions.get_child_count()==2 and m.page_actions.get_child(1).has_focus(),"exit cancel focused")
	m.show_home();m.open_graphics();check(m.graphics_menu.visible and m.graphics_menu.preset.item_count==4 and m.graphics_menu.sliders.has("render_scale"),"actual four profiles + 3D settings without world")
	m.graphics_menu.close();check(m.mode=="home","settings return")
	m.open_controls();check(m.settings_panel.visible and m.settings_widgets.has("fov"),"actual camera controls without world")
	m.open_interaction_settings();check(m.interaction_menu.visible and m.interaction_menu.buttons.has("vehicle_engine") and m.interaction_menu.buttons.has("cycle_target"),"physical remapping and vehicle preferences available")
	m.interaction_menu.close();check(m.settings_panel.visible,"interaction returns to camera")
	m.close_control_settings();m.show_home()
	check(not ResourceLoader.has_cached("res://assets/gear_headlamp.glb") and not ResourceLoader.has_cached("res://scenes/Main.tscn"),"settings never construct a 3D headlamp or day")
	var resume:bool="--test-continue" in OS.get_cmdline_user_args()
	if resume:
		var st:=State.new();st.bed=4;st.lamp_on=true
		Saves.save({"state":st.snapshot(),"player":[-1.6,0.0,0.7]},SLOT)
		m.show_home();check(not m.continue_button.disabled,"valid save enables continue")
		m.new_game_request();check("заново" in m.page_body.text and m.page_actions.get_child(1).has_focus(),"new game overwrite requires confirmation and defaults to Cancel")
		m.show_home();m.open_load();check("СЛОТ 01" in m.page_body.text,"real load slot details")
		m.continue_game()
	else:m.new_game_request()
	var deadlines:=Time.get_ticks_msec()+75000
	var stages:={}
	while is_instance_valid(m) and current_scene==m and Time.get_ticks_msec()<deadlines:
		stages[m.page_body.text]=true;await process_frame
	var g:Node=current_scene
	check(g!=m and g!=null,"scene ownership transfers to gameplay")
	if g!=null and g!=m:
		check(is_instance_valid(g.player) and is_instance_valid(g.rescue) and is_instance_valid(g.cabin.sled),"actual day, rescue and sled initialized")
		check(not g.paused and not is_instance_valid(g.main_menu) and g.player.camera.current,"no duplicated title; first-person gameplay active")
		check(g.visible and g.can_process(),"world revealed and simulation enabled")
		check(stages.size()>=6,"loading display advances through real assembly milestones")
		check((g.state.bed==4 and g.state.lamp_on and g.player.position.distance_to(Vector3(-1.6,0.,.7))<.25) if resume else g.state.bed==0,"restored actual save" if resume else "new game at wake-up")
		check(not g.has_meta(&"boot_request"),"entry intent consumed once")
		print("BOOT_MILESTONES ",stages.keys())
	for p in [SLOT,SLOT+".tmp",SLOT+".bak"]:
		if FileAccess.file_exists(p):DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("STAGE28_TITLE ",count-failed,"/",count," continue=",resume)
	if g!=null and g!=m:await g.shutdown(1 if failed>0 else 0)
	else:quit(1)
