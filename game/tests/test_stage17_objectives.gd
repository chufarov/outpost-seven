extends SceneTree
# Integrated Main scene and actual free-order actions, dispatch timer, gear/mount.
# Mission transition edge cases then seed the controller's authoritative state;
# full rescue/return execution remains covered by the existing full-day tests.
func _initialize()->void:call_deferred("run")
var photo_dir:=""
func photo(name:String)->void:
	if photo_dir=="" or DisplayServer.get_name()=="headless":return
	await process_frame;RenderingServer.force_draw(false,0.);await process_frame
	root.get_texture().get_image().save_png(photo_dir.path_join(name+".png"))
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--objective-photos="):photo_dir=a.trim_prefix("--objective-photos=")
	if photo_dir!="":DirAccess.make_dir_recursive_absolute(photo_dir);RenderingServer.render_loop_enabled=false
	var g=load("res://scenes/Main.tscn").instantiate();root.add_child(g);await physics_frame
	g.save_path="user://stage17_objectives_qa.json"
	g.check(g.objective_text().contains("будильник"),"initial wake context")
	await g.qa_direct("stand","")
	g.check(g.state.bed==4 and not g.state.house_light_on and g.state.sips==0,"real stand with optional lights and coffee skipped")
	g.update_objectives_hud()
	g.check(g.objective.text.contains("Дежурство") and not g.objective.text.contains("ламп") and g.optional_routine.visible and g.optional_routine.text.begins_with("По желанию"),"coffee optional separate from duty objective");await photo("01_optional_inside")
	await g.qa_at("entry","interact","toggle_entry")
	g.player.position=Vector3(5.3,.03,.77);await physics_frame
	g.update_objectives_hud()
	g.check(not g.optional_routine.visible and g.objective.text.contains("Дежурство"),"outdoors no stale household task")
	for id in OutpostEquipment.WEAR:
		await g.qa_at(id,"interact","gear_pick")
		if g.departure.gear.held!=id:continue
		await g.qa_direct("primary","");await g.qa_direct("interact","")
	g.check(g.departure.gear.dressed(),"gear prepared independently of optional tasks")
	await g.qa_at("dash_snow","primary","clear_dash_snow")
	await g.qa_at("mount","place","gear_mount")
	g.update_objectives_hud()
	g.check(g.departure.riding and g.objective.text.contains("Свободная поездка") and g.vehicle_help.visible and not g.optional_routine.visible,"actual free ride shows its own goal and controls");await photo("02_free_ride")
	g.check(g.vehicle_help.text.contains("км/ч") and g.vehicle_help.text.contains("Двигатель"),"vehicle status separate from mission")
	# A real deadline crossing during a free ride. The coffee flag and lamp
	# remain untouched: dispatcher must preempt both household and ride prompts.
	g.state.duty_elapsed=g.DUTY_CALL_DELAY-.1
	await create_timer(1.25).timeout
	g.update_objectives_hud()
	g.check(g.state.call_emitted and g.objective.text.contains("Ответьте диспетчеру") and g.subtitle.text.contains("Мэй") and not g.optional_routine.visible and g.vehicle_help.visible,"emergency dispatch replaces free ride main objective");await photo("03_urgent_dispatch")
	# Respect user's hint preference without suppressing essential mission/info.
	g.interaction_profile.show_hints=false;g.update_objectives_hud()
	g.check(g.vehicle_help.text.contains("км/ч") and not g.vehicle_help.text.contains("\n") and g.objective.text.contains("Вызов"),"hide supplementary input hints only")
	g.interaction_profile.show_hints=true
	g.send_action("vehicle_radio")
	g.update_objectives_hud()
	g.check(g.state.call_ack and g.departure.riding and g.objective.text.contains("Остановитесь") and g.objective.text.contains("старый спуск"),"mounted Q acknowledges emergency and prompts map stop")
	g.send_action("place");await g.wait_idle()
	g.check(not g.departure.riding,"park and safely dismount")
	g.update_objectives_hud()
	g.check(g.state.call_ack and g.objective.text.contains("старый спуск") and not g.vehicle_help.visible,"acknowledgment advances goal and removes vehicle HUD")
	g.mark_map();g.set_map(false)
	g.check(g.objective_text().contains("Запросите"),"real map action accepted")
	await g.qa_direct("radio","")
	g.check(g.state.support_requested and g.objective_text().contains("Выезд"),"request support supersedes morning")
	# Authoritative state-edge fixtures: gear already packed earlier and all
	# seat/route/rescue flags are queried, not remembered in the HUD.
	var gear:OutpostEquipment=g.departure.gear
	for id in OutpostEquipment.PACK:gear.slots[id]="bag"
	gear.slots.bag="rack_vehicle";gear.bag_open=false;gear.strap_left=true;gear.strap_right=true
	g.check(gear.ready_to_ride() and g.objective_text().contains("Сядьте"),"already-completed packing credited immediately")
	gear.dash_cleared=false;g.check(g.objective_text().contains("Очистите"),"actual uncleared dashboard only when required")
	gear.dash_cleared=true
	g.departure.riding=true;g.departure.nav_progress=100.
	g.check(g.objective_text().contains("Доберитесь"),"outbound mission objective while riding")
	g.departure.nav_progress=g.cabin.surface.length-40.
	g.check(g.objective_text().contains("слезьте"),"arrival stopping goal")
	g.departure.riding=false;gear.arrived=true
	g.check(g.objective_text().contains("Найдите Ли"),"rescue replaces driving after dismount")
	g.departure.riding=true
	g.check(g.objective_text().contains("продолжите спасение"),"premature remount cannot advance to return")
	g.rescue.stage=g.rescue.COMPLETE
	g.check(g.objective_text().contains("Возвращайтесь домой"),"finished rescue: return journey")
	g.departure.riding=false;gear.returned=true
	g.check(g.objective_text().contains("Зайдите в дом"),"return exposes evening goal")
	g.evening.complete=true
	g.check(g.objective_text().contains("Первый день завершён"),"completed chapter does not resurrect morning objective")
	# Validate state-aware layout at real viewport size via Label anchors.
	g.update_objectives_hud();await process_frame
	g.check(g.objective.size.x>600. and g.objective.size.x<g.get_viewport().get_visible_rect().size.x and not g.vehicle_help.visible,"objective fits viewport and completed day hides ride controls")
	print("STAGE17_OBJECTIVES ",g.qa_checks-g.qa_fails,"/",g.qa_checks)
	await g.shutdown(g.qa_fails)
