extends SceneTree
# Confirm actual viewport rectangles and normal settings/resume behavior.
var pass_n:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if ok:pass_n+=1;print("PASS ",label)
	else:push_error("FAIL "+label)
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await process_frame
	g.set_process(false);g.set_physics_process(false)
	var dot:ColorRect=g.cross.get_node("CrosshairRim/CenterDot")
	check(dot.get_global_rect().get_center().distance_to(root.get_visible_rect().get_center())<1.,"reticle is on optical center")
	g.interaction_profile.crosshair=false;g.interaction_profile.apply_hud(g.hint,g.cross,"E   Открыть")
	check(not dot.is_visible_in_tree(),"hide reticle preference includes drawn dot")
	g.interaction_profile.crosshair=true;g.interaction_profile.hint_size=32;g.interaction_profile.apply_hud(g.hint,g.cross,"E   Открыть входную дверь","entry","Дверь")
	g.subtitle.text="Мэй: Седьмой, ответьте. Прорыв льда у озера Лун. Один человек в воде."
	await process_frame;await process_frame
	check(dot.is_visible_in_tree(),"reticle returns with preference")
	check(g.hint.get_theme_font_size("font_size")==32,"font size respects largest configured prompt")
	check(not g.hint.get_global_rect().intersects(g.subtitle.get_global_rect()),"large prompt and subtitle do not overlap")
	g.hint.hide();g.vehicle_help.show();g.vehicle_help.text=("Показания приборов  ·  ".repeat(18)).strip_edges()
	await process_frame;await process_frame
	check(not g.vehicle_help.get_global_rect().intersects(g.subtitle.get_global_rect()),"wrapped vehicle help and dialogue do not overlap")
	check(root.get_visible_rect().encloses(g.vehicle_help.get_global_rect()) and root.get_visible_rect().encloses(g.subtitle.get_global_rect()),"both strips on-screen")
	g.set_pause(true);await process_frame;await process_frame
	check(g.pause_panel.visible and root.gui_get_focus_owner()!=null and root.gui_get_focus_owner().text=="Продолжить","pause focuses resume")
	check(not dot.is_visible_in_tree() and not g.subtitle.is_visible_in_tree() and not g.objective.is_visible_in_tree(),"modal pause suppresses gameplay and subtitle layers")
	var panel:VBoxContainer=g.pause_panel.get_child(0)
	check(panel.get_child(0).text=="Пауза" and "0.15" not in panel.get_child(0).text,"no development version in pause")
	(panel.get_child(2) as Button).pressed.emit()
	check(not g.paused and not g.pause_panel.visible,"resume retains existing callback")
	check(dot.is_visible_in_tree() and g.subtitle.is_visible_in_tree(),"resume restores field layer without changing preferences")
	print("STAGE27_HUD ",pass_n,"/",checks)
	await g.shutdown(0 if pass_n==checks else 1)
