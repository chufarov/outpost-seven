extends SceneTree
const Profile=preload("res://interactions/interaction_profile.gd")
const Menu=preload("res://ui/interaction_settings.gd")
var passed:=0
var failed:=0
func check(ok:bool,what:String)->void:
	if ok:passed+=1
	else:failed+=1
	print(("PASS " if ok else "FAIL ")+what)
func _initialize()->void:
	call_deferred("run")
func key(code:Key)->InputEventKey:
	var e:=InputEventKey.new();e.physical_keycode=code;return e
func run()->void:
	for spec in [["interact",KEY_E],["place",KEY_F],["pause",KEY_ESCAPE],["forward",KEY_W]]:
		if not InputMap.has_action(spec[0]):InputMap.add_action(spec[0])
		InputMap.action_add_event(spec[0],key(spec[1]))
	var profile:=Profile.new()
	check(profile.preset==2 and profile.cone_degrees==30. and profile.detection_distance==4.,"default Free")
	profile.apply_preset(0);check(profile.cone_degrees==12. and profile.aim_assist==.1,"realistic tuning")
	profile.apply_preset(1);check(profile.interaction_radius_scale==1.35 and profile.stabilization_seconds==.35,"comfort tuning")
	profile.apply_preset(2);check(profile.interaction_radius_scale==1.8,"free tuning")
	check(not profile.bind("interact",key(KEY_W)),"reject collision")
	check(not profile.bind("interact",key(KEY_ESCAPE)),"reject Escape")
	check(profile.bind("interact",key(KEY_Y)),"allow spare key")
	profile.hint_size=28;profile.crosshair=false;profile.show_item_name=true;profile.preset=3
	var path:="user://qa_interaction_settings_stage08.cfg"
	check(profile.save_to(path)==OK,"save settings")
	var restored:=Profile.new();check(restored.load_from(path)==OK and restored.hint_size==28 and not restored.crosshair and restored.preset==3,"load preferences")
	restored.apply_input_bindings()
	check(Profile.action_text("interact")=="Y","apply mapping")
	check(restored.format_hint("E / F   Открыть","entry","Дверь")=="Дверь  ·  Y / F   Открыть","mapped hint and name")
	restored.show_item_name=false;check(restored.format_hint("E   Открыть","entry","Дверь")=="Y   Открыть","hide optional item name")
	var label:=Label.new();var cross:=Label.new();root.add_child(label);root.add_child(cross)
	restored.apply_hud(label,cross,"E   Открыть","entry","Дверь")
	check(label.visible and label.get_theme_font_size("font_size")==28 and not cross.visible,"HUD sizing and crosshair")
	restored.show_hints=false;restored.apply_hud(label,cross,"E   Открыть")
	check(not label.visible and label.text=="","hide hints")
	restored.show_hints=true
	var menu:=Menu.new();root.add_child(menu);menu.setup(restored,path);menu.open()
	menu.select_preset(0);check(restored.preset==3 and menu.draft.preset==0,"draft settings only")
	menu.close();check(restored.preset==3,"cancel retains profile")
	menu.open();menu.select_preset(1);menu.apply();check(restored.preset==1 and not menu.visible,"apply profile and close")
	DirAccess.remove_absolute(path)
	menu.queue_free();label.queue_free();cross.queue_free()
	await process_frame
	print("INTERACTION_SETTINGS_QA %d/%d"%[passed,passed+failed])
	quit(0 if failed==0 else 1)
